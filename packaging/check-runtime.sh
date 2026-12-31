#!/usr/bin/env bash
# Check all five installed Linux executables, including the ones behind
# Nix launchers. Resolve indirect shared libraries with the runtime loader.
set -euo pipefail
prefix=${1:?installation prefix}
"$prefix/bin/layercake-render" --check-ffmpeg
for exe in render preview render-worker lua-host analyze-audio; do
    path="$prefix/bin/layercake-$exe"
    test -x "$path"
    wrapped="$prefix/bin/.layercake-$exe-wrapped"
    if [[ -x "$wrapped" ]]; then
        path=$wrapped
    fi
    libraries=$(ldd "$path")
    if grep -Eq 'libQt[56][[:alnum:]]*[.]so|libx26[45][.]so|=> not found' <<< "$libraries"; then
        printf 'Unexpected dependency for %s\n%s\n' "$path" "$libraries" >&2
        exit 1
    fi
done
licenses="$prefix/share/licenses/layercake"
test -s "$licenses/LICENSE"
recipe=$(dirname "$(realpath "$0")")
check_copy() {
    test -s "$1"
    local expected
    expected=$(sha256sum "$2")
    echo "${expected%% *}  $1" | sha256sum -c -
}
check_copy "$licenses/FFmpeg-NOTICE.txt" "$recipe/FFmpeg-NOTICE.txt"
check_copy "$licenses/ffmpeg/FFmpeg-BUILD.md" "$recipe/FFmpeg-BUILD.md"
(
    cd "$licenses/ffmpeg"
    if [[ -f ffmpeg.nix ]]; then
        sha256sum -c "$recipe/ffmpeg.sha256"
        check_copy ffmpeg.nix "$recipe/../nix/ffmpeg.nix"
        check_copy flake.lock "$recipe/../flake.lock"
        check_copy rebuild.nix "$recipe/rebuild.nix"
        test -s nixpkgs-recipe/generic.nix
    else
        if compgen -G 'ffmpeg*.tar*' >/dev/null; then
            echo "Unexpected FFmpeg source archive in native installation" >&2
            exit 1
        fi
        grep -E '  COPYING\.(L?GPL)v3$' "$recipe/ffmpeg.sha256" | sha256sum -c -
        test -s COPYING.LGPLv3
        test -s COPYING.GPLv3
        check_copy build-ffmpeg.sh "$recipe/build-ffmpeg.sh"
        grep -Fq -- '--disable-programs' ffmpeg-config.txt
        grep -Fq -- '--extra-cflags=-I../Vulkan-Headers-1.4.363/include' ffmpeg-config.txt
        grep -Fq -- '--disable-gpl --disable-nonfree' ffmpeg-config.txt
    fi
)
grep -Fq 'YAML/YAML.sublime-syntax' "$licenses/layercake-rust-NOTICES.txt"
