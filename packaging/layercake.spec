# Extracting debug info after patchelf can corrupt the ELF program headers.
# Strip before editing RUNPATH, as the release ships no debuginfo RPM.
%global debug_package %{nil}
# Avoid generating full Rust debug data that would be stripped from the RPM.
%global rustflags_debuginfo 0

# Private media libraries must never satisfy another package's dependencies.
%global __provides_exclude_from ^/usr/lib/layercake/.*$
%global __requires_exclude ^lib(avcodec|avutil|avfilter|avformat|swresample|swscale|openh264|kvazaar)[.]so[.].*$

Name:           layercake
Version:        %{upstream_version}
Release:        1%{?dist}
Summary:        Lua motion graphics renderer and preview editor
License:        MIT AND LGPL-3.0-or-later AND ISC AND Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause AND BSL-1.0 AND CC0-1.0 AND Unicode-3.0 AND Zlib AND OFL-1.1 AND Ubuntu-font-1.0
URL:            https://ovenl.ing/layercake/
Source0:        %{name}-%{version}.tar.gz
ExclusiveArch:  x86_64

BuildRequires:  gcc
BuildRequires:  rust >= 1.88
BuildRequires:  cargo >= 1.88
BuildRequires:  ca-certificates
BuildRequires:  python3
BuildRequires:  alsa-lib-devel
BuildRequires:  cmake >= 3.25
BuildRequires:  ninja-build
BuildRequires:  pkgconf-pkg-config
BuildRequires:  clang-devel
BuildRequires:  fontconfig-devel
BuildRequires:  libcurl-devel
BuildRequires:  zlib-devel
BuildRequires:  gcc-c++
BuildRequires:  curl
BuildRequires:  nasm
BuildRequires:  patchelf
BuildRequires:  xz
BuildRequires:  libdav1d-devel
BuildRequires:  lame-devel
BuildRequires:  opus-devel
BuildRequires:  libplacebo-devel
BuildRequires:  libvpx-devel
BuildRequires:  libva-devel
BuildRequires:  libvpl-devel
BuildRequires:  nv-codec-headers
BuildRequires:  vulkan-headers
BuildRequires:  vulkan-loader-devel
Requires:       ca-certificates
Requires:       vulkan-loader
Requires:       dejavu-sans-fonts
Requires:       libglvnd-egl
Requires:       libglvnd-glx
Requires:       libX11
Requires:       libX11-xcb
Requires:       libXcursor
Requires:       libXi
Requires:       libXrandr
Requires:       libxkbcommon-x11
Requires:       libwayland-client
Requires:       libwayland-cursor
Requires:       libwayland-egl
Requires:       xdg-utils
Recommends:     xdg-desktop-portal
Recommends:     zenity

%description
Create and preview Lua compositions in the egui desktop editor. Export still
frames and videos with FFmpeg and analyze soundtracks for animations.

%prep
%autosetup -p1

%build
%cmake -G Ninja
%cmake_build --target layercake-tests

%check
env -u LD_LIBRARY_PATH %{buildroot}/usr/bin/layercake-render --check-ffmpeg
ctest --test-dir %{_vpath_builddir} --output-on-failure --no-tests=error -R '^(engine-native|preview-model|preview-cache|lua-host-protocol|luals-generated)$'

%install
DESTDIR=%{buildroot} cmake --install %{_vpath_builddir}
%{__strip} %{buildroot}%{_bindir}/layercake-*
bash packaging/install-ffmpeg.sh "%{buildroot}"

%files
/usr/lib/layercake
%license %{_licensedir}/%{name}
%{_bindir}/layercake-render
%{_bindir}/layercake-preview
%{_bindir}/layercake-render-worker
%{_bindir}/layercake-lua-host
%{_bindir}/layercake-analyze-audio
%{_datadir}/applications/ing.ovenl.layercake.desktop
%{_datadir}/icons/hicolor/*/apps/ing.ovenl.layercake.png
%{_datadir}/layercake
