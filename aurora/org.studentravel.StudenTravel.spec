Name: org.studentravel.StudenTravel
Version: 1.0.0
Release: 4
Summary: StudenTravel
Group: Amusements/Games
License: Proprietary

# The prebuilt Godot template is stripped. Only this app uses the bundled library.
%define debug_package %{nil}
%define __os_install_post %{nil}
%define __requires_exclude ^libxkbcommon[.]so[.]0.*$
%define __provides_exclude_from ^%{_datadir}/%{name}/lib/.*$

%description
Помоги студенту добраться из 12-го корпуса ОмГТУ до общежития.

%install
cp -a %{_topdir}/stage/. %{buildroot}/

%files
%defattr(644,root,root,755)
%attr(755,root,root) %{_bindir}/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png
