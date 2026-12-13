#!/bin/bash
set -euo pipefail

name=org.studentravel.StudenTravel
tar -xzf /input/patchelf.tar.gz -C /tmp ./bin/patchelf
for arch in "$@"; do
    case "$arch" in
        aarch64) abi=arm64; machine=AArch64 ;;
        armv7hl) abi=arm32; machine=ARM ;;
        *) exit 2 ;;
    esac
    target=/srv/mer/targets/AuroraOS-5.2.1.200-$arch
    top=/tmp/$arch
    stage=$top/stage
    exe=/usr/bin/$name
    data=/usr/share/$name
    install -Dm755 "/input/auroraos_release.$abi" "$stage$exe"
    install -Dm644 "/input/$arch.pck" "$stage$data/$name.pck"
    install -Dm644 "/input/$name.desktop" "$stage/usr/share/applications/$name.desktop"
    for n in 86 108 128 172; do
        install -Dm644 "/input/$n.png" "$stage/usr/share/icons/hicolor/${n}x$n/apps/$name.png"
    done
    # Aurora's regular profile requires a private copy of Wayland's xkbcommon dependency.
    lib=$data/lib/libxkbcommon.so.0
    install -Dm644 "$target/usr/lib/libxkbcommon.so.0" "$stage$lib"
    install -m644 "$target"/usr/share/licenses/libxkbcommon-*/LICENSE "$stage$data/LICENSE.libxkbcommon"
    install -m644 /input/LICENSE /input/*.txt "$stage$data/"
    /tmp/bin/patchelf --force-rpath --set-rpath "$data/lib" "$stage$exe"
    for file in "$stage$exe" "$stage$lib"; do
        readelf -h "$file" | grep -E "Machine: +$machine$"
    done
    rpmbuild -bb --target "$arch-meego-linux-gnu" --define "_topdir $top" "/input/$name.spec"
    rpmfile=("$top/RPMS/$arch/$name"-*."$arch".rpm)
    test "$(rpm -qp --qf '%{ARCH}' "$rpmfile")" = "$arch"
    rpmsign-external sign -k /sign/regular_key.pem -c /sign/regular_cert.pem "$rpmfile"
    rpmsign-external verify "$rpmfile"
    rpm-validator -p regular --color never "$rpmfile"
    # Check deps in the matching target, without installing or running mobile code.
    rpm --root "$target" --ignorearch --test -ivh "$rpmfile"
    mkdir "$top/check"
    (cd "$top/check" && rpm2cpio "$rpmfile" | cpio --quiet -id)
    diff -r "$stage" "$top/check"
    install -m644 "$rpmfile" /out/
done
