"""Stage the MSYS2 UCRT64 runtime without depending on the developer's PATH."""
import argparse
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile

import runtime

ROOT = Path(__file__).resolve().parents[2]
PROGRAMS = ("layercake-preview", "layercake-render-worker", "layercake-render",
            "layercake-analyze-audio", "layercake-lua-host")


def copy(source, target):
    target.parent.mkdir(exist_ok=True, parents=True)
    shutil.copy2(source, target)


def stage_runtime(build, prefix, media, stage):
    binaries = prefix / "bin"
    for program in PROGRAMS:
        copy(build / (program + ".exe"), stage / (program + ".exe"))

    # Include every imported DLL, including the Vulkan loader when required
    # by libplacebo. The graphics driver comes from the host system.
    pending = [*stage.rglob("*.dll"), *stage.glob("*.exe")]
    while pending:
        batch, pending = pending[:24], pending[24:]
        imports = subprocess.check_output([binaries / "objdump.exe", "-p", *batch],
                                          encoding="utf-8", errors="replace")
        for name in sorted(set(re.findall(r"DLL Name: (\S+)", imports))):
            if Path(name).name != name:
                raise RuntimeError(f"Non-relocatable dependency {name}")
            if re.match(r"(?i)(?:lib)?qt[56]", name):
                raise RuntimeError(f"Unexpected GUI toolkit dependency {name}")
            dll = media / "bin" / name
            if not dll.is_file():
                if re.match(r"^(avcodec|avutil|avformat|avfilter|swresample|swscale)-", name, re.I):
                    raise RuntimeError(f"Missing private FFmpeg DLL: {name}")
                dll = binaries / name
            if (stage / name).exists() or name.lower().startswith(("api-ms-", "ext-ms-")):
                continue
            if dll.is_file():
                copy(dll, stage / dll.name)
                pending.append(stage / dll.name)
            elif not (Path(os.environ["SYSTEMROOT"]) / "System32" / name).is_file():
                raise RuntimeError(f"Unresolved runtime import {name}")
    for exe in PROGRAMS:
        subprocess.run([binaries / "strip.exe", "--strip-unneeded", stage / (exe + ".exe")], check=True)


def main():
    p = argparse.ArgumentParser()
    for name in ("build", "prefix", "media", "out"):
        p.add_argument("--" + name, required=True, type=Path)
    args = p.parse_args()
    version = re.search(r"project\(layercake VERSION ([0-9.]+) ", (ROOT / "CMakeLists.txt").read_text())[1]
    args.out.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(dir=args.out.resolve()) as tmp:
        work = Path(tmp)
        stage = work / "Layercake"
        stage_runtime(args.build, args.prefix, args.media, stage)
        subprocess.run([stage / "layercake-render.exe", "--check-ffmpeg"], check=True)
        copy(ROOT / "LICENSE", stage / "LICENSE")
        licenses = stage / "licenses"
        copy(ROOT / "packaging/FFmpeg-NOTICE.txt", licenses / "FFmpeg-NOTICE.txt")
        # Put attribution before the MIT text so it is visible without scrolling.
        with (work / "installer-license.txt").open("w", encoding="utf-8-sig") as out:
            for path in [licenses / "FFmpeg-NOTICE.txt", runtime.HERE / runtime.NOTICE, stage / "LICENSE"]:
                print(path.read_text(encoding="utf-8"), file=out)
        copy(args.build / "layercake-rust-NOTICES.txt", licenses / "layercake-rust-NOTICES.txt")
        for path in ("icons/lucide/LICENSE", "icons/lucide-full/LICENSE",
                     "sounds/CREDITS.md"):
            copy(ROOT / "assets" / path, licenses / path)
        copy(ROOT / "src/third_party/noctalia/LICENSE", licenses / "noctalia.txt")
        shutil.copytree(args.media / "licenses", licenses / "ffmpeg")
        runtime.build(stage, args.prefix, args.media, work, args.out / runtime.ARCHIVE)
        # Only remove shipped files. Preserve user-created files even in a custom destination.
        paths = sorted(stage.rglob("*"), reverse=True)
        with (work / "remove.nsh").open("w", encoding="utf-8-sig") as out:
            for path in paths:
                action = "RMDir" if path.is_dir() else "Delete"
                rel = "\\".join(path.relative_to(stage).parts).replace("$", "$$")
                print(f'{action} "$INSTDIR\\{rel}"', file=out)
        png = (ROOT / "assets/icons/256x256/ing.ovenl.layercake.png").read_bytes()
        (work / "icon.ico").write_bytes(struct.pack("<HHHBBBBHHII", 0, 1, 1, 0, 0, 0, 0, 1, 32, len(png), 22) + png)
        setup = f"Layercake-{version}-x64-setup.exe"
        for script in ("setup.nsi", "uninstall-data.nsh"):
            shutil.copy2(Path(__file__).with_name(script), work)
        subprocess.run(["makensis", "-WX", "-V2", f"-DVERSION={version}", "setup.nsi"],
                       cwd=work, check=True)
        (work / setup).replace(args.out / setup)
        print(args.out / setup)


if __name__ == "__main__":
    main()
