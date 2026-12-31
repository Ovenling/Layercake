#!/usr/bin/env bash
# Isolate the package's replaceable shared libraries from system FFmpeg.
set -euo pipefail
# The loader expands $ORIGIN relative to each executable or shared object.
origin="\$ORIGIN"
root=${1:?installation root}/usr
media=${LAYERCAKE_FFMPEG:?missing private FFmpeg build}
dest="$root/lib/layercake"
mkdir -p "$dest" "$root/share/licenses/layercake/ffmpeg"
cp -a "$media/licenses/." "$root/share/licenses/layercake/ffmpeg/"
for path in "$media"/lib/*.so.*; do
    [[ -L $path ]] && continue
    name=$(patchelf --print-soname "$path")
    install -s -m755 "$path" "$dest/$name"
    patchelf --set-rpath "$origin" "$dest/$name"
done
for exe in "$root"/bin/layercake-*; do
    patchelf --set-rpath "$origin/../lib/layercake" "$exe"
done
env -u LD_LIBRARY_PATH "$root/bin/layercake-render" --check-ffmpeg
