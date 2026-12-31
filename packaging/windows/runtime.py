"""Bind every redistributed DLL to its reviewed notices and corresponding source."""
import hashlib
import io
import json
from pathlib import Path
import re
import shutil
import subprocess
import tarfile

HERE = Path(__file__).resolve().parent
ARCHIVE = "windows-dependency-sources.tar.gz"
INDEX = "windows/inventory.json"
LOCK = json.loads((HERE / "runtime-lock.json").read_text())
NOTICE = "Windows-NOTICE.txt"
FFMPEG = {"avcodec-63.dll", "avfilter-12.dll", "avformat-63.dll", "avutil-61.dll",
          "swresample-7.dll", "swscale-10.dll"}
FF_LICENSES = {"ffmpeg/" + name: digest for digest, name in
               (line.split() for line in (HERE.parent / "ffmpeg.sha256").read_text().splitlines())
               if name.startswith("COPYING.")}
PRIVATE = {dll: ("FFmpeg", "9.0.1", "LGPL-3.0-or-later", FF_LICENSES) for dll in FFMPEG}
for name in ("libopenh264.dll", "openh264.dll"):
    PRIVATE[name] = ("OpenH264", "2.6.0", "BSD-2-Clause", {
        "ffmpeg/OpenH264-LICENSE": "dd5c1c9668512530fa5a96e4c29ac4033d70a7eeb0eed7a42fddb6dd794ebdbb"})
for name in ("libkvazaar.dll", "libkvazaar-7.dll"):
    PRIVATE[name] = ("Kvazaar", "2.3.2", "BSD-3-Clause", {
        "ffmpeg/Kvazaar-LICENSE": "3c1dc3d7f8a3d08c14f4fbe9942f45764d8a21a3296e8d83446f33fd65f21c38"})


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def inventory(dlls):
    rows = {}
    for name, checksum in sorted(dlls.items()):
        require(re.fullmatch("[0-9a-f]{64}", checksum), f"Invalid DLL hash for {name}")
        if name in PRIVATE:
            package, version, license_id, notices = PRIVATE[name]
            rows[name] = dict(package=package, version=version, license=license_id,
                              notices=notices, sha256=checksum)
            continue
        require(name in LOCK, f"Unreviewed Windows DLL: {name}")
        row = LOCK[name]
        require(checksum == row["sha256"], f"Review updated MSYS2 package for {name}")
        require(row["license"] and row["notices"], f"Missing license for {name}")
        if "GPL" in row["license"]:
            require("source" in row, f"Missing source for {name}")
        rows[name] = {**row, "notices": {"msys2/" + k: v for k, v in row["notices"].items()}}
    require(FFMPEG <= rows.keys(), "Incomplete FFmpeg DLL set")
    for package in ("OpenH264", "Kvazaar", "libplacebo", "lame", "mpg123", "libvpx",
                    "libvpl", "dav1d", "opus"):
        require(any(r["package"] == package or r["package"] == "mingw-w64-ucrt-x86_64-" + package
                    for r in rows.values()), f"Missing Windows dependency: {package}")
    return rows


def installed(root):
    dlls = {}
    for dll in root.rglob("*"):
        if dll.suffix.lower() != ".dll":
            continue
        require(dll.parent == root and dll.name.lower() not in dlls, f"Unexpected DLL: {dll}")
        dlls[dll.name.lower()] = digest(dll)
    return inventory(dlls)


def files(rows):
    result = {NOTICE: digest(HERE / NOTICE)}
    for row in rows.values():
        result.update(row["notices"])
        if "source" in row:
            src = row["source"]
            result[src["name"]] = src["sha256"]
    return result


def build(root, prefix, media, work, output):
    licenses = root / "licenses"
    rows = installed(root)
    for name in rows.keys() & PRIVATE.keys():
        require(digest(media / "bin" / name) == rows[name]["sha256"], f"Wrong provider: {name}")
    shutil.copyfile(HERE / NOTICE, licenses / NOTICE)
    index = licenses / INDEX
    index.parent.mkdir()
    index.write_bytes((json.dumps(rows, indent=2, sort_keys=True) + "\n").encode())
    for name, checksum in files(rows).items():
        if not name.endswith(".src.tar.zst"):
            continue
        path = work / name
        subprocess.run(["curl", "-fsSL", "--retry", "3", "-o", name,
                        "https://repo.msys2.org/mingw/sources/" + name], cwd=work, check=True)
        require(digest(path) == checksum, f"Incorrect MSYS2 source: {name}")
    for row in rows.values():
        if "upstream" in row:
            # LAME and libvpx omit notices from their MSYS2 binary packages.
            data = subprocess.check_output(["zstd", "-dc", row["source"]["name"]], cwd=work)
            with tarfile.open(fileobj=io.BytesIO(data)) as outer:
                with tarfile.open(fileobj=outer.extractfile(row["upstream"]), mode="r:gz") as src:
                    for name in row["notices"]:
                        dest = licenses / name
                        dest.parent.mkdir(parents=True, exist_ok=True)
                        dest.write_bytes(src.extractfile(name.removeprefix("msys2/")).read())
        else:
            for name in row["notices"]:
                if name.startswith("msys2/"):
                    dest = licenses / name
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copyfile(prefix / "share/licenses" / name.removeprefix("msys2/"), dest)
    with tarfile.open(output, "w:gz", compresslevel=1) as archive:
        archive.add(index, INDEX)
        archive.add(HERE / "dependencies.md", "README.md")
        for name, checksum in sorted(files(rows).items()):
            path = (work if name.endswith(".src.tar.zst") else licenses) / name
            require(digest(path) == checksum, f"Wrong source or notice: {name}")
            archive.add(path, name)


def verify(path, root=None):
    with tarfile.open(path, "r:gz") as archive:
        names = archive.getnames()
        require(len(names) == len(set(names)) and all(m.isfile() for m in archive),
                "Duplicate or non-file Windows source member")
        raw = archive.extractfile(INDEX).read()
        rows = json.loads(raw)
        require(inventory({k: v["sha256"] for k, v in rows.items()}) == rows,
                "Unreviewed Windows inventory")
        expected = {**files(rows), "README.md": digest(HERE / "dependencies.md")}
        require(set(names) == set(expected) | {INDEX}, "Incorrect Windows source archive contents")
        for name, checksum in expected.items():
            stream = archive.extractfile(name)
            require(hashlib.file_digest(stream, "sha256").hexdigest() == checksum,
                    f"Bad Windows dependency file: {name}")
        if root is not None:
            licenses = root / "licenses"
            require(not any(p.name == ARCHIVE or p.name.endswith(".src.tar.zst")
                            for p in root.rglob("*")), "Unexpected installed source package")
            require((licenses / INDEX).read_bytes() == raw and installed(root) == rows,
                    "Installed DLLs differ from source inventory")
            for name, checksum in files(rows).items():
                if not name.endswith(".src.tar.zst"):
                    require(digest(licenses / name) == checksum, f"Bad installed notice: {name}")
