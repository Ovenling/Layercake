"""Generate a candidate DLL lock from reviewed MSYS2 binary and source packages.

Use a directory containing one verified version per package. This is a
maintainer operation, never part of automatic release builds.
"""
import hashlib
import io
import json
from pathlib import Path
import subprocess
import sys
import tarfile

# Licenses apply to the specific DLLs, excluding unrelated tools/docs.
GCC = "GPL-3.0-or-later WITH GCC-exception-3.1"
POLICY = {
    "bzip2": ("bzip2-1.0.6", "libbz2-1.dll"),
    "dav1d": ("BSD-2-Clause", "libdav1d-7.dll"),
    "gettext-runtime": ("LGPL-2.1-or-later", "libintl-8.dll"),
    "lame": ("LGPL-2.0-or-later", "libmp3lame-0.dll"),
    "lcms2": ("MIT", "liblcms2-2.dll"),
    "libdovi": ("MIT", "libdovi.dll"),
    "libgcc": (GCC, "libgcc_s_seh-1.dll"),
    "libiconv": ("LGPL-2.1-or-later", "libiconv-2.dll"),
    "libplacebo": ("LGPL-2.1-or-later", "libplacebo-387.dll"),
    "libstdc++": (GCC, "libstdc++-6.dll"),
    "libvpl": ("MIT", "libvpl-2.dll"),
    "libvpx": ("BSD-3-Clause", "libvpx-1.dll"),
    "libwinpthread": ("MIT AND BSD-3-Clause", "libwinpthread-1.dll"),
    "mpg123": ("LGPL-2.1-or-later", "libmpg123-0.dll"),
    "opus": ("BSD-3-Clause", "libopus-0.dll"),
    "shaderc": ("Apache-2.0", "libshaderc_shared.dll"),
    "spirv-cross": ("Apache-2.0", "libspirv-cross-c-shared.dll"),
    "vulkan-loader": ("Apache-2.0", "vulkan-1.dll"),
    "xz": ("0BSD", "liblzma-5.dll"),
    "zlib": ("Zlib", "libz-1.dll"),
    "zstd": ("BSD-3-Clause", "libzstd.dll"),
}


# These libraries or headers are incorporated into the DLL itself, so
# following the Windows loader's import table cannot discover their notices.
SUPPLEMENTAL = {
    "shaderc": ("glslang/LICENSE.txt", "spirv-tools/LICENSE", "spirv-headers/LICENSE"),
    "libplacebo": ("fast_float/LICENSE-MIT", "xxhash/LICENSE"),
}


def sha(data):
    return hashlib.sha256(data).hexdigest()


def review(directory):
    result = {}
    for key, (license_id, dll) in POLICY.items():
        package = "mingw-w64-ucrt-x86_64-" + key
        path, = directory.glob(package + "-[0-9]*.pkg.tar.zst")
        data = subprocess.check_output(["zstd", "-dc", path])
        with tarfile.open(fileobj=io.BytesIO(data)) as t:
            meta = dict(line.split(" = ", 1) for line in
                        t.extractfile(".PKGINFO").read().decode().splitlines() if " = " in line)
            if meta["pkgname"] != package:
                raise ValueError(path)
            build = t.extractfile(".BUILDINFO").read().decode().splitlines()
            prefix = "ucrt64/share/licenses/"
            notices = {m.name[len(prefix):]: sha(t.extractfile(m).read())
                       for m in t if m.isfile() and m.name.startswith(prefix)}
            row = dict(package=package, version=meta["pkgver"], license=license_id,
                       sha256=sha(t.extractfile("ucrt64/bin/" + dll).read()), notices=notices)
        for notice in SUPPLEMENTAL.get(key, ()):
            owner = notice.split("/")[0]
            extra, = directory.glob(f"mingw-w64-ucrt-x86_64-{owner}-[0-9]*.pkg.tar.zst")
            data = subprocess.check_output(["zstd", "-dc", extra])
            with tarfile.open(fileobj=io.BytesIO(data)) as t:
                notices[notice] = sha(t.extractfile(prefix + notice).read())
        if "GPL" in license_id or key == "libvpx":
            base = meta["pkgbase"]
            version = meta["pkgver"].split(":")[-1]
            source = directory / f"{base}-{version}.src.tar.zst"
            payload = subprocess.check_output(["zstd", "-dc", source])
            with tarfile.open(fileobj=io.BytesIO(payload)) as t:
                recipe = t.extractfile(base + "/PKGBUILD").read()
                upstream = [m for m in t if m.isfile() and ".tar." in m.name
                            and not m.name.endswith(".sig") and m.size > 10000]
                if f"pkgbuild_sha256sum = {sha(recipe)}" not in build or not upstream:
                    raise ValueError(f"Missing upstream sources or mismatched PKGBUILD for {path}")
                if key in ("lame", "libvpx"):
                    member, = upstream
                    row["upstream"] = member.name
                    with tarfile.open(fileobj=t.extractfile(member), mode="r:gz") as inner:
                        for m in inner:
                            if m.isfile() and Path(m.name).name in {
                                "COPYING", "LICENSE", "PATENTS", "LICENSE.TXT", "PATENTS.TXT"
                            }:
                                notices[m.name] = sha(inner.extractfile(m).read())
            row["source"] = {"name": source.name, "sha256": sha(source.read_bytes())}
        if not notices:
            raise ValueError(f"Missing notices for {package}")
        result[dll] = row
    return result


if __name__ == "__main__":
    print(json.dumps(review(Path(sys.argv[1])), indent=2, sort_keys=True))
