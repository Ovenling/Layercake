#!/usr/bin/env bash
# Install the exact release artifact in a second image with no build tools.
set -euo pipefail
source packaging/native-target.sh
package="$output/$filename"
test -s "$package"
if [[ $format == deb ]]; then
    apt-get update
    apt-get install -y --no-install-recommends "$package"
    [[ $(dpkg-query -W -f='${Version} ${Architecture}' layercake) == "$version-$revision amd64" ]]
    files=$(dpkg-query -L layercake)
else
    dnf install -y --setopt=install_weak_deps=False "$package"
    [[ $(rpm -q --qf '%{VERSION}-%{RELEASE} %{ARCH}' layercake) == "$version-$revision x86_64" ]]
    files=$(rpm -ql layercake)
fi

if grep -Ei '/ffmpeg[^/]*\.tar(\.[^/]*)?$' <<< "$files"; then
    echo "FFmpeg source belongs in the separate release asset" >&2
    exit 1
fi
bash packaging/check-runtime.sh /usr
test -s /usr/share/layercake/luals/config.json
[[ $(layercake-preview --version) == "layercake-preview $version" ]]
test -s /usr/share/applications/ing.ovenl.layercake.desktop
test -s /usr/share/icons/hicolor/64x64/apps/ing.ovenl.layercake.png
work=$(mktemp -d)
cp tests/fixtures/lua/{auto_layout,shadertoy_uniforms,shared_resources}.lua "$work/"
cp tests/fixtures/images/green-alpha.avif "$work/"
(
    cd "$work"
    layercake-lua-host shared_resources.lua --audio-output resources.wav --audio-start 0 --audio-end 29
    test -s resources.wav
    printf '%s\n' '{"type":"shutdown"}' | layercake-lua-host shadertoy_uniforms.lua --no-watch > shader.json
    grep -Fq 'fragment.frag' shader.json
    layercake-render --lua auto_layout.lua --backend software \
        --width 1280 --height 720 --fps 60 --frame 0 --output frame.png
    # PNG signature and big-endian IHDR dimensions, without any media utilities.
    [[ $(od -An -tx1 -N24 frame.png | tr -d '[:space:]') == 89504e470d0a1a0a0000000d4948445200000500000002d0 ]]
    # The uniform AVIF has an auxiliary alpha image at 40% opacity.
    # The worker returns a JSON header and raw premultiplied RGBA.
    for codec in h264 h265; do
        layercake-render --lua auto_layout.lua --backend software --workers 1 \
            --width 640 --height 354 --fps 30 --frames 0:5 --hardware-encoder none \
            --codec "$codec" --video-output "$codec.mp4"
        test -s "$codec.mp4"
    done
    layercake-render-worker --decode-image green-alpha.avif > image.rgba
    IFS= read -r header < image.rgba
    [[ $header == *'"originalWidth":64'* && $header == *'"originalHeight":32'* ]]
    alpha=$(od -An -tu1 -j "$(( ${#header} + 4 ))" -N1 image.rgba)
    (( alpha >= 99 && alpha <= 105 ))
    layercake-analyze-audio resources.wav --output analysis.json
    grep -q '"sourceHash"' analysis.json
)

if [[ $format == deb ]]; then
    apt-get install -y --no-install-recommends xvfb x11-utils xkb-data libgl1-mesa-dri libegl-mesa0 libglx-mesa0
else
    dnf install -y --setopt=install_weak_deps=False xorg-x11-server-Xvfb xwininfo xkeyboard-config mesa-dri-drivers mesa-libEGL mesa-libGL
fi
bash packaging/check-x11.sh /usr/bin/layercake-preview "$work/auto_layout.lua"

if [[ $format == deb ]]; then
    apt-get purge -y layercake
else
    dnf remove -y layercake
fi
for exe in render preview render-worker lua-host analyze-audio; do
    test ! -e "/usr/bin/layercake-$exe"
done
