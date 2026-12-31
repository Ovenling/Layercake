#!/usr/bin/env bash
# Run from an MSYS2 UCRT64 shell.
set -euo pipefail
cd "$(dirname "$0")/../.."
[[ ${MSYSTEM:-} == UCRT64 ]] || { echo "Use an MSYS2 UCRT64 shell" >&2; exit 2; }
build=$(realpath -m "${1:-build-windows}")
out=$(realpath -m "${2:-$build/installer}")
mkdir -p "$build"

media=$(mktemp -d "$build/media.XXXXXX")
bash packaging/build-ffmpeg.sh "$media"
export PKG_CONFIG_PATH="$media/lib/pkgconfig"
export PATH="$media/bin:$PATH"
export LIBCLANG_PATH
LIBCLANG_PATH="$(cygpath -am "$MINGW_PREFIX/bin")"
export CLANG_PATH="$LIBCLANG_PATH/clang.exe"
cmake -S . -B "$build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF
cmake --build "$build" --target layercake-applications
python packaging/windows/bundle.py --build "$build" --prefix "$(cygpath -am "$MINGW_PREFIX")" \
  --media "$(cygpath -am "$media")" --out "$out"
