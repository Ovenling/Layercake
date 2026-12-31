# Shared by the build and installation checks in separate target images.
if (( $# != 4 )) || [[ ! $2 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ || $4 != /* ]]; then
    echo "usage: $0 deb|rpm X.Y.Z TARGET /absolute/output" >&2
    exit 2
fi
format=$1 version=$2 target=$3 output=$4
source /etc/os-release
case "$format:$target:$ID:${VERSION_ID:-}:$(uname -m)" in
    deb:debian-testing:debian:*:x86_64)
        [[ ${VERSION_CODENAME:-} == forky || $(< /etc/debian_version) == forky/* ]] || {
            echo 'Layercake requires Debian Forky' >&2
            exit 2
        }
        export DEBIAN_FRONTEND=noninteractive
        revision="1+forky"
        filename="layercake_$version-${revision}_amd64.deb"
        ;;
    rpm:fedora44:fedora:44:x86_64|rpm:fedora45:fedora:45:x86_64)
        revision="1.fc$VERSION_ID"
        filename="layercake-$version-$revision.x86_64.rpm"
        ;;
    *)
        echo "Unsupported Layercake target $format $target on $PRETTY_NAME $(uname -m)" >&2
        exit 2
        ;;
esac
