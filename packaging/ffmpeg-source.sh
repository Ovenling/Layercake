#!/usr/bin/env bash
# Pack the FFmpeg sources for one release, independently of the installers.
set -euo pipefail
licenses=${1:?Nix output}/share/licenses/layercake
archive=${2:?release archive}
recipe=$(dirname "$(realpath "$0")")
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
root=$work/ffmpeg-source
mkdir -p "$root"
cp "$licenses/FFmpeg-NOTICE.txt" "$root/"
cp -r "$licenses/ffmpeg" "$root/"
media=$root/ffmpeg
# The Nix store also marks nested recipe directories read-only.
chmod -R u+w "$media"
cp "$recipe/build-ffmpeg.sh" "$media/"
(cd "$media" && sha256sum -c "$recipe/ffmpeg.sha256")
tar --sort=name --mtime=@1 --owner=0 --group=0 -czf "$archive" -C "$work" ffmpeg-source
