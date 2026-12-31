#!/usr/bin/env bash
# Run in a disposable source export in the matching distribution container.
set -euo pipefail
source packaging/native-target.sh
[[ ! -e .git && ! -e .jj && ! -e debian && ! -e "$output/$filename" ]] || {
    echo 'Use a clean exported tree and a fresh output directory' >&2
    exit 1
}
[[ $(<CMakeLists.txt) == *"project(layercake VERSION $version LANGUAGES NONE)"* ]] || {
    echo 'Layercake release tag and CMake version disagree' >&2
    exit 1
}
mkdir -p "$output"
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(stat -c %Y CMakeLists.txt)}"
# Fetch the locked sources in the dependency setup step. Both distribution
# builders then run offline, including the cross-platform license inventory.
prepare_dependencies() {
    export LAYERCAKE_FFMPEG
    LAYERCAKE_FFMPEG=$(mktemp -d)
    bash packaging/build-ffmpeg.sh "$LAYERCAKE_FFMPEG"
    export PKG_CONFIG_PATH="$LAYERCAKE_FFMPEG/lib/pkgconfig"
    export LD_LIBRARY_PATH="$LAYERCAKE_FFMPEG/lib"

    cargo fetch --locked
    export CARGO_NET_OFFLINE=true
    export CARGO_BUILD_JOBS=3
}
work=$(mktemp -d)
export CARGO_HOME="$work/cargo"
if [[ $format == deb ]]; then
    cp -r packaging/debian debian
    sed -e "s/@VERSION@/$version-$revision/" -e "s/@DATE@/$(date -u -R -d "@$SOURCE_DATE_EPOCH")/" \
        packaging/debian/changelog.in > debian/changelog
    apt-get update
    apt-get install -y --no-install-recommends build-essential dpkg-dev
    apt-get build-dep -y --no-install-recommends ./
    # Debian 13's rustc is older than the workspace minimum. Use the
    # same verified toolchain for both DEB targets before going offline.
    rust_version=1.97.1
    export RUSTUP_HOME="$work/rustup" RUSTUP_TOOLCHAIN="$rust_version"
    curl -fsSL --retry 3 https://static.rust-lang.org/rustup/archive/1.29.3/x86_64-unknown-linux-gnu/rustup-init \
        -o "$work/rustup-init"
    echo "b1c8cb14e30889e7e2999e6b69e62d9e9b9ffc0f4df8180564d306d9680e6c55  $work/rustup-init" | sha256sum -c -
    chmod +x "$work/rustup-init"
    "$work/rustup-init" -y --no-modify-path --profile minimal --default-toolchain "$rust_version"
    export PATH="$RUSTUP_HOME/toolchains/$rust_version-x86_64-unknown-linux-gnu/bin:$PATH"
    prepare_dependencies
    DEB_BUILD_OPTIONS="noautodbgsym parallel=3" dpkg-buildpackage -b -us -uc -J3
    package="../$filename"
else
    dnf install -y dnf5-plugins rpm-build redhat-rpm-config tar gzip
    dnf builddep -y --define="upstream_version $version" packaging/layercake.spec
    prepare_dependencies
    mkdir -p "$work/SOURCES"
    tar --sort=name --mtime="@$SOURCE_DATE_EPOCH" --owner=0 --group=0 \
        --transform="flags=r;s,^\\.,layercake-$version," -czf "$work/SOURCES/layercake-$version.tar.gz" .
    rpmbuild -bb --define "_topdir $work" --define "upstream_version $version" \
        --define "dist .fc$VERSION_ID" --define "_smp_build_ncpus 3" packaging/layercake.spec
    package="$work/RPMS/x86_64/$filename"
fi
install -m644 "$package" "$output/$filename"
