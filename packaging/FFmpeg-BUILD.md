# Rebuilding the FFmpeg shared libraries

Layercake loads FFmpeg dynamically. Keep a backup of the original libraries.
Use a compatible ABI and the same operating system and architecture.
All packages use the unmodified FFmpeg 9.0.1 release archive. The build
recipes pin Vulkan-Headers 1.4.363 for compilation. Your installed Vulkan
loader and graphics driver can be newer.

## Windows, Debian, Ubuntu and Fedora

In Layercake Preview, open About and select **FFmpeg source**. Alternatively,
find your version of Layercake on the [releases page](https://github.com/Ovenling/Layercake/releases)
and download `ffmpeg-source.tar.gz` from that release. Extract it and enter
`ffmpeg-source/ffmpeg`. This directory contains the original FFmpeg archive
and the matching build script.

Use the dependencies in the matching Layercake source release. See
`packaging/debian/control`, `packaging/layercake.spec` or the UCRT64 package
list in `.github/workflows/release.yml`. In the folder with the source archive,
run `bash build-ffmpeg.sh "$HOME/layercake-media" "$PWD"` with a fresh prefix.
The script verifies the archive, fetches the headers and codec dependencies,
and builds shared libraries outside the source directory. The installed
`ffmpeg-config.txt` records the configuration. To change FFmpeg, edit the
script after extraction and before configure. Close Layercake and replace
the matching DLLs next to its executables or the shared objects in
`/usr/lib/layercake`. Keep the installed filenames.

## Nix

The Nix package also includes the original archive in its license directory.
In a writable copy of this directory, run `nix-build rebuild.nix` to build
the libraries using the included archive and the locked nixpkgs recipe.
For a modified build, extract the archive, edit the source and change
`src` in `rebuild.nix` to the extracted directory. To use the replacement, point
`LD_LIBRARY_PATH` at the rebuilt library directory when starting Layercake,
or override the FFmpeg input in Layercake's flake and rebuild Layercake.
Do not edit files in the Nix store.

Run `layercake-render --check-ffmpeg` to inspect the loaded libraries.
