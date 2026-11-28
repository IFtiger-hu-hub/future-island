%{!?pkg_version: %global pkg_version 0.1.0}
%{!?pkg_release: %global pkg_release 1}
%global debug_package %{nil}

Name:           future-island
Version:        %{pkg_version}
Release:        %{pkg_release}%{?dist_tag}
Summary:        Lightweight Dynamic Island floating workbench for KDE Plasma 6 (Wayland)

License:        GPL-3.0-only
URL:            https://github.com/IFtiger-hu-hub/future-island
Source0:        %{name}-%{version}.tar.gz

BuildRequires:  /usr/bin/ninja
BuildRequires:  cmake >= 3.22
BuildRequires:  gcc-c++

%if 0%{?suse_version}
BuildRequires:  layer-shell-qt6-devel
BuildRequires:  qt6-base-devel
BuildRequires:  qt6-declarative-devel
BuildRequires:  qt6-declarative-tools
BuildRequires:  qt6-quick-devel
BuildRequires:  qt6-quickcontrols2-devel
Requires:       layer-shell-qt6
Requires:       qt6-declarative-imports
Requires:       qt6-wayland
Recommends:     libKF6WindowSystem6
%else
BuildRequires:  layer-shell-qt-devel
BuildRequires:  qt6-qtbase-devel
BuildRequires:  qt6-qtdeclarative-devel
Requires:       layer-shell-qt
Requires:       qt6-qtdeclarative
Requires:       qt6-qtwayland
Recommends:     kf6-kwindowsystem
%endif

%description
Future Island is a high-performance, low-memory Dynamic Island floating
workbench built with C++/Qt 6, LayerShellQt, KWin compositor blur, and a
hot-reloadable QML widget plugin architecture for KDE Plasma 6 (Wayland).

%prep
%setup -q -n %{name}-%{version}

%build
cmake -B build -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=%{_prefix} \
    -DCMAKE_INSTALL_LIBDIR=%{_libdir}
cmake --build build -j%{?_smp_build_ncpus:%{_smp_build_ncpus}}%{!?_smp_build_ncpus:4}

%install
DESTDIR=%{buildroot} cmake --install build

%files
%license LICENSE
%doc README.md
%{_bindir}/future-island
%{_bindir}/islandctl
%{_datadir}/future-island/
%{_datadir}/applications/future-island.desktop
%{_datadir}/icons/hicolor/scalable/apps/future-island.svg
%{_prefix}/lib/systemd/user/future-island.service

%changelog
* Sat Nov 28 2026 IFtiger-hu-hub <2212363803@qq.com> - %{pkg_version}-%{pkg_release}
- Release %{pkg_version}
