#!/usr/bin/env bash
# Shared runtime for distro packages and MSYS2. Use a fresh private prefix.
# Usage: bash build-ffmpeg.sh PREFIX [source-cache]
set -euo pipefail
script=$(realpath "$0")
prefix=$(realpath -m "${1:?provide a private installation prefix}")
cache=$(realpath -m "${2:-$prefix/downloads}")
jobs=${CMAKE_BUILD_PARALLEL_LEVEL:-3}
mkdir -p "$cache" "$prefix"/{bin,lib,licenses}
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

source_archive() {
    local file="$cache/$1" sha=$2 url=$3
    if [[ ! -f $file ]]; then
        curl -fLsS --retry 3 "$url" -o "$work/$1"
        mv "$work/$1" "$file"
    fi
    printf '%s  %s\n' "$sha" "$file" | sha256sum -c -
    tar --no-same-owner -xf "$file" -C "$work"
}
source_archive ffmpeg-9.0.1.tar.xz cf38e0e28c7e5605942c4a77755349b0145804a397af37eb1fb4c77cb237f635 \
    https://ffmpeg.org/releases/ffmpeg-9.0.1.tar.xz
# Build against the same headers on every target, independently of the
# installed Vulkan loader and graphics driver.
source_archive Vulkan-Headers-1.4.363.tar.gz cbaf687d3c59b9666fe080e7f8396b6b4f4d344a768ee6b337c59852f4526b68 \
    https://codeload.github.com/KhronosGroup/Vulkan-Headers/tar.gz/refs/tags/v1.4.363
source_archive openh264-2.6.0.tar.gz 558544ad358283a7ab2930d69a9ceddf913f4a51ee9bf1bfb9e377322af81a69 \
    https://codeload.github.com/cisco/openh264/tar.gz/refs/tags/v2.6.0
source_archive kvazaar-2.3.2.tar.gz ddd0038696631ca5368d8e40efee36d2bbb805854b9b1dda8b12ea9b397ea951 \
    https://codeload.github.com/ultravideo/kvazaar/tar.gz/refs/tags/v2.3.2

cd "$work"
# Keep the application package's compiler/linker policy separate from
# upstream configure probes and assembly builds.
unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS
platform=()
features=()
dest=$prefix
if [[ ${MSYSTEM:-} == UCRT64 ]]; then
    platform=(OS=mingw_nt ARCH=x86_64)
    dest=$(cygpath -am "$prefix")
    features+=(--target-os=mingw32 --arch=x86_64 --enable-amf --enable-nvenc --enable-libvpl)
else
    features+=(--enable-vaapi)
    if pkg-config --exists vpl; then features+=(--enable-libvpl); fi
fi

make -C openh264-2.6.0 -j"$jobs" "${platform[@]}" PREFIX="$dest" install-shared
cmake -S kvazaar-2.3.2 -B kv-build -G Ninja -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$dest" -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_SKIP_RPATH=ON \
    -DBUILD_TESTS=OFF -DBUILD_SHARED_LIBS=ON -DBUILD_KVAZAAR_BINARY=OFF
cmake --build kv-build --parallel "$jobs"
cmake --install kv-build
export PKG_CONFIG_PATH="$prefix/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
export PATH="$prefix/bin:$PATH"
export LD_LIBRARY_PATH="$prefix/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
mkdir ff-build
cd ff-build
../ffmpeg-9.0.1/configure --prefix="$dest" --disable-static --enable-shared --disable-doc --disable-debug \
    --extra-cflags=-I../Vulkan-Headers-1.4.363/include \
    --disable-gpl --disable-nonfree --enable-version3 --disable-programs --disable-avdevice \
    --enable-libopenh264 --enable-libkvazaar --enable-libvpx --enable-libdav1d \
    --enable-libmp3lame --enable-libopus --enable-vulkan --enable-libplacebo "${features[@]}"
for program in FFMPEG FFPROBE; do
    grep -Fxq "#define CONFIG_$program 0" config.h
done
make -j"$jobs"
make install
for tool in ffmpeg ffprobe; do
    for file in "$tool"{,_g}{,.exe} "$prefix/bin/$tool"{,.exe}; do
        [[ ! -f $file ]] || { echo "Unexpected FFmpeg executable: $file" >&2; exit 1; }
    done
done
# The release publishes the verified source separately via ffmpeg-source.sh.
cp "$script" ../ffmpeg-9.0.1/{COPYING.LGPLv3,COPYING.GPLv3,LICENSE.md} "$prefix/licenses/"
cp "$(dirname "$script")/FFmpeg-BUILD.md" "$prefix/licenses/"
cp ../openh264-2.6.0/LICENSE "$prefix/licenses/OpenH264-LICENSE"
cp ../kvazaar-2.3.2/LICENSE "$prefix/licenses/Kvazaar-LICENSE"
grep '^#define FFMPEG_CONFIGURATION ' config.h | sed -E 's/--prefix=[^ ]+/--prefix=PREFIX/' > "$prefix/licenses/ffmpeg-config.txt"
