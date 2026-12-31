# Windows dependency sources

The inventory lists each DLL by filename, SHA-256, package, version, license
and notice paths relative to the installed licenses directory. The archive
includes copies of those notices. Source packages are the original MSYS2
source distributions, including PKGBUILD, upstream sources and patches.
GCC runtime DLLs share one source distribution. Retain the GCC Runtime
Library Exception with their GPL terms.

Verify each source archive using the SHA-256 in inventory.json. In an MSYS2
UCRT64 shell with base-devel and the MinGW toolchain installed, extract the
desired .src.tar.zst with tar -xf, enter its mingw-w64-* directory, review
PKGBUILD and run makepkg-mingw -s --noconfirm to rebuild. Extract the
resulting .pkg.tar.zst and use the compatible DLL from ucrt64/bin.

For FFmpeg, use ffmpeg-source.tar.gz from the same release. Its build script
also pins the OpenH264 and Kvazaar source URLs and checksums. Close Layercake
before replacing a DLL in its installation directory.
