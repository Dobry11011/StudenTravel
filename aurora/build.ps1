param(
    [string]$Godot = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Godot_v4.7.2-stable_win64_console.exe'),
    [ValidateSet('aarch64', 'armv7hl', 'both')][string]$Arch = 'both',
    [string]$Image = "aurora-os-build-engine-5.2.1.200-mb2:$env:USERNAME",
    [string]$SigningDir = 'C:\AuroraOS\package-signing'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$out = Join-Path $PSScriptRoot 'out'
$tag = '4.7.2-auroraos1'
$cache = Join-Path $env:LOCALAPPDATA "StudenTravelAurora\$tag"
$work = Join-Path $env:TEMP ("StudenTravel-" + [guid]::NewGuid().ToString('N'))
$project = Join-Path $work 'project'
$payload = Join-Path $work 'input'
$targets = if ($Arch -eq 'both') { 'aarch64','armv7hl' } else { $Arch }
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$SigningDir = (Resolve-Path -LiteralPath $SigningDir).Path
if ((& $Godot --version) -notmatch '^4\.7\.2\.') { throw 'Expected Godot 4.7.2 console' }
docker image inspect $Image --format '{{.Id}}'
if ($LASTEXITCODE) { throw 'Start Docker Desktop and install the Aurora SDK MB2 image.' }

function Copy-VerifiedAsset($url, $name, $sha256) {
    $file = Join-Path $cache $name
    if (!(Test-Path -LiteralPath $file)) {
        curl.exe -fLsS --retry 3 $url -o "$file.part"
        if ($LASTEXITCODE) { throw "Failed to fetch $url" }
        if ((Get-FileHash "$file.part").Hash -ne $sha256) { throw "Invalid download: $name" }
        Move-Item -LiteralPath "$file.part" -Destination $file
    }
    if ((Get-FileHash $file).Hash -ne $sha256) { throw "Invalid cache entry: $file" }
    Copy-Item -LiteralPath $file -Destination $payload
}

function Invoke-GameCheck([string]$step, [string[]]$options) {
    Write-Host "Godot: $step"
    $log = Join-Path $work "$step.log"
    & $Godot --headless @options *> $log
    if ($LASTEXITCODE -or (Select-String -Path $log -Pattern 'ERROR:') -or
        ($step -like 'smoke-*' -and !(Select-String -Path $log -SimpleMatch 'Aurora PCK smoke passed'))) {
        Get-Content $log -Tail 30
        throw "Failed: $log"
    }
}

function Export-LauncherIcons {
    Add-Type -AssemblyName System.Drawing
    $source = [Drawing.Image]::FromFile("$project\textures\studentravel_icon.png")
    try {
        foreach ($size in 86,108,128,172) {
            $bitmap = [Drawing.Bitmap]::new($size,$size)
            $graphics = [Drawing.Graphics]::FromImage($bitmap)
            try {
                $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $scale = $size / [Math]::Max($source.Width, $source.Height)
                $w = [int]($scale * $source.Width)
                $h = [int]($scale * $source.Height)
                $graphics.DrawImage($source, [int](($size-$w)/2), [int](($size-$h)/2), $w, $h)
                $bitmap.Save("$payload\$size.png", [Drawing.Imaging.ImageFormat]::Png)
            } finally { $graphics.Dispose(); $bitmap.Dispose() }
        }
    } finally { $source.Dispose() }
}

New-Item -ItemType Directory -Force $project,$payload,$cache,$out,"$work\rpms" | Out-Null
$release = "https://github.com/savegame/godot/releases/download/$tag"
$src = "https://raw.githubusercontent.com/savegame/godot/$tag"
if ($targets -contains 'aarch64') {
    Copy-VerifiedAsset "$release/auroraos_release.arm64" auroraos_release.arm64 4804de5937fdb33a512e805edb1f5aeb3aa128c6e1dff185e19a8f3b2c45e89e
}
if ($targets -contains 'armv7hl') {
    Copy-VerifiedAsset "$release/auroraos_release.arm32" auroraos_release.arm32 83cbb2615b9f06cb6c720f4d57449159cbcec412952e3e865ea52e289f2f2d30
}
Copy-VerifiedAsset "$src/LICENSE.txt" Godot-LICENSE.txt b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80
Copy-VerifiedAsset "$src/COPYRIGHT.txt" Godot-COPYRIGHT.txt cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d
Copy-VerifiedAsset 'https://raw.githubusercontent.com/google/fonts/main/ofl/pressstart2p/OFL.txt' PressStart2P-OFL.txt 705960c3281a5765ecc0b59bd4ed7ca59eed165748076bc2fc3e8fdbfeb944b0
Copy-VerifiedAsset 'https://github.com/NixOS/patchelf/releases/download/0.19.3/patchelf-0.19.3-x86_64.tar.gz' patchelf.tar.gz 38861b171079e440b25ac86483284f690d0ee7921dba98b0c8fe04a9b0a11667
Copy-Item "$PSScriptRoot\*.spec","$PSScriptRoot\*.desktop","$PSScriptRoot\package.sh","$root\LICENSE" $payload
robocopy $root $project /E /XD .git .github .godot docs aurora android /XF *.tmp /XJ /R:1 /W:1 /NFL /NDL /NJH /NJS
if ($LASTEXITCODE -ge 8) { throw 'Project copy failed' }
Export-LauncherIcons

$originalAppData = $env:APPDATA
try {
    $env:APPDATA = (New-Item -ItemType Directory "$work\editor").FullName
    # The first scan builds the font import and UID cache needed by the theme and autoloads.
    & $Godot --headless --path $project --import *> "$work\initial.log"
    if ($LASTEXITCODE) { throw "See $work\initial.log" }
    Invoke-GameCheck 'import' @('--path', $project, '--import')
    foreach ($cpu in $targets) {
        $pck = "$payload\$cpu.pck"
        $env:APPDATA = "$work\editor"
        Invoke-GameCheck "export-$cpu" @('--path', $project, '--export-pack', "Aurora Phone $cpu (PCK)", $pck)
        $env:APPDATA = (New-Item -ItemType Directory "$work\test-$cpu").FullName
        Invoke-GameCheck "smoke-$cpu" @('--main-pack', $pck, '--script', "$PSScriptRoot\smoke.gd", '--quit-after', '180')
    }
} finally { $env:APPDATA = $originalAppData }

docker run --rm --network none --entrypoint /bin/bash -v "${payload}:/input:ro" -v "${SigningDir}:/sign:ro" `
    -v "$work\rpms:/out" $Image /input/package.sh @targets
if ($LASTEXITCODE) { throw "Aurora packaging failed. Work directory: $work" }
foreach ($package in Get-ChildItem "$work\rpms\*.rpm") {
    Copy-Item $package.FullName $out
    Get-FileHash "$out\$($package.Name)" | Format-List
}
if ((Split-Path $work) -eq $env:TEMP -and (Split-Path $work -Leaf) -match '^StudenTravel-[0-9a-f]{32}$') {
    Remove-Item -LiteralPath $work -Force -Recurse
}
