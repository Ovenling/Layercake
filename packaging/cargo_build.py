"""Stage Cargo's executable artifacts at the paths used for installs and CTest."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

from notices import main as write_notices

ROOT = Path(__file__).resolve().parents[1]
PROGRAMS = ("layercake-preview", "layercake-render", "layercake-render-worker",
            "layercake-analyze-audio", "layercake-lua-host")
TESTS = {"layercake_engine": "layercake-engine-tests",
         "layercake-preview": "layercake-preview-tests",
         "native": "layercake-native-tests"}


def build(args, tests):
    command = [args.cargo, "test" if tests else "build", "--locked", "--workspace",
               "--profile", args.profile, "--target-dir", str(args.build / "cargo"),
               "--message-format=json-render-diagnostics"]
    command.append("--no-run" if tests else "--bins")
    if not os.environ.get("CARGO_BUILD_JOBS"):
        command.extend(["--jobs", str(min(6, int(os.environ.get("NIX_BUILD_CORES") or 4)))])
    result = subprocess.run(command, cwd=ROOT, stdout=subprocess.PIPE, check=True)
    artifacts = {}
    for line in result.stdout.splitlines():
        msg = json.loads(line)
        if msg.get("reason") != "compiler-artifact" or not msg.get("executable"):
            continue
        target = msg["target"]["name"]
        if msg["profile"]["test"] != tests:
            continue
        if tests and target not in TESTS:
            continue
        if not tests and target not in PROGRAMS:
            continue
        if target in artifacts:
            sys.exit(f"Multiple Cargo artifacts for {target}")
        artifacts[target] = Path(msg["executable"])
    # With --target the profile is nested under a target triple. Test binaries
    # have hashes in their names. Never infer either path or pick an old file.
    for target in (TESTS if tests else PROGRAMS):
        if target not in artifacts:
            sys.exit(f"Missing Cargo artifact for {target}")
        src = artifacts[target]
        name = TESTS[target] if tests else target
        dest = args.build / (name + src.suffix)
        if dest.exists() and not dest.is_symlink():
            if (src.stat().st_size, src.stat().st_mtime_ns) == (dest.stat().st_size, dest.stat().st_mtime_ns):
                continue
        staged = dest.with_name(f".{dest.name}.{os.getpid()}")
        try:
            shutil.copy2(src, staged)
            os.replace(staged, dest)
        finally:
            staged.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--cargo", required=True)
    parser.add_argument("--build", type=Path, required=True)
    parser.add_argument("--profile", choices=["dev", "release"], default="release")
    parser.add_argument("--tests", action="store_true")
    args = parser.parse_args()
    args.build = args.build.resolve()
    os.environ["CARGO"] = args.cargo
    if not args.tests:
        write_notices(args.build / "layercake-rust-NOTICES.txt")
    build(args, args.tests)


if __name__ == "__main__":
    main()
