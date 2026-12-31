"""Check the full lockfile and collect notices for desktop distributions."""
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
LICENSES = ROOT / "src" / "third_party" / "rust"
PERMITTED = {"MIT", "Apache-2.0", "BSL-1.0", "Zlib", "CC0-1.0", "Unicode-3.0", "ISC", "BSD-2-Clause", "BSD-3-Clause"}
COMBINED = {
    ("dpi", "Apache-2.0 AND MIT"),
    ("unicode-normalization", "(MIT OR Apache-2.0) AND Unicode-3.0"),
    ("unicode-properties", "(MIT OR Apache-2.0) AND Unicode-3.0"),
    ("unicode-ident", "(MIT OR Apache-2.0) AND Unicode-3.0"),
    ("epaint_default_fonts", "(MIT OR Apache-2.0) AND OFL-1.1 AND Ubuntu-font-1.0"),
}


def metadata(*args):
    data = subprocess.check_output(
        [os.environ.get("CARGO", "cargo"), "metadata", "--locked", "--format-version", "1", *args], cwd=ROOT
    )
    packages = json.loads(data)["packages"]
    for package in packages:
        if package["source"] is None and package["license"] != "MIT":
            sys.exit(f"Review required: local crate {package['name']} ({package['license']})")
    return {p["id"]: p for p in packages if p["source"]}


# The crate archives omit these repository-level MIT notices.
# egui 44cdd653, RustAudio/dasp 97c3bb9b, profiling 82715511.
MIT_NOTICES = {
    **{(name, "0.33.3"): "egui" for name in (
        "ecolor", "eframe", "egui-wgpu", "egui-winit", "egui", "egui_glow",
        "emath", "epaint", "epaint_default_fonts",
    )},
    ("dasp_sample", "0.11.0"): "dasp",
    ("profiling", "1.0.18"): "profiling",
}


def selected_license(package):
    name, expression = package["name"], package["license"] or ""
    # Cargo also accepts the deprecated slash spelling of OR. Do not
    # accept an arbitrary AND just because one operand is permissive.
    if (name, expression) in COMBINED:
        return expression.replace("(MIT OR Apache-2.0)", "MIT")
    choices = {s.strip() for s in expression.replace("/", " OR ").split(" OR ")}
    if " AND " not in expression and PERMITTED.intersection(choices):
        return "MIT" if "MIT" in choices else expression
    sys.exit(f"Review required: {name} {package['version']} ({expression})")


def main(output):
    packages = metadata()
    selected = {key: selected_license(package) for key, package in packages.items()}
    desktop = {}
    for target in (
        "x86_64-unknown-linux-gnu",
        "aarch64-unknown-linux-gnu",
        "x86_64-pc-windows-msvc",
        "x86_64-pc-windows-gnu",
    ):
        desktop.update(metadata("--filter-platform", target))
    roots = {p["name"]: Path(p["manifest_path"]).parent for p in desktop.values()}
    texts = {}
    index = ["Layercake • Rust third-party notices", "",
             "Layercake code is MIT licensed. Dependencies retain their own licenses.",
             "The inventory includes build tools and optional desktop dependencies.",
             "Layercake selects MIT whenever it is offered as an alternative.",
             "Additional required licenses and attribution notices still apply.", "",
             "brotli-decompressor src/context.rs: Copyright 2013 Google Inc. All Rights Reserved.",
             "Khronos XML registry: Copyright (c) 2013-2018 The Khronos Group Inc.",
             "Noto Emoji: Copyright 2013 Google Inc. All Rights Reserved.",
             "Ubuntu Light: Copyright 2011 Canonical Ltd.", ""]
    for key, pkg in sorted(desktop.items()):
        root = Path(pkg["manifest_path"]).parent
        # Sort by the exact spelling on every platform. Path ordering folds
        # case on Windows, which would otherwise renumber the font notices.
        files = sorted((f for f in root.iterdir() if f.is_file() and
                        f.name.upper().startswith(("LICENSE", "LICENCE", "COPYING", "NOTICE", "COPYRIGHT"))),
                       key=lambda f: f.name)
        # Some crates omit the standard license text from the archive.
        notice = MIT_NOTICES.get((pkg["name"], pkg["version"]))
        if notice:
            files.append(LICENSES / f"{notice}-MIT.txt")
        if pkg["name"] == "brotli-decompressor":
            # Keep Dropbox's BSD notice alongside the MIT text for the
            # Brotli code identified in src/context.rs (google/brotli v1.1.0).
            files.append(LICENSES / "brotli-MIT.txt")
        if not files:
            choices = pkg["license"].replace("(", "").replace(")", "").split()
            if "Apache-2.0" in choices and "MIT" not in selected[key]:
                files = [roots["ab_glyph"] / "LICENSE"]
            elif (pkg["name"].startswith("ratex-") and choices == ["MIT"]
                  and pkg["repository"] == "https://github.com/erweixin/RaTeX"
                  and pkg["version"] == "0.1.16"):
                # The published archives omit the workspace license (9085bdd6).
                files = [LICENSES / "ratex-MIT.txt", LICENSES / "katex-MIT.txt"]
            elif pkg["name"] in ("qrcodegen", "mlua-sys") and choices == ["MIT"]:
                # mlua-sys 0.14.0 shares mlua 0.12.3's repository license
                # at cbd45a79. qrcodegen 1.8.0 embeds it in src/lib.rs.
                name = {"mlua-sys": "mlua", "qrcodegen": "qrcodegen"}[pkg["name"]]
                files = [LICENSES / f"{name}-MIT.txt"]
            elif pkg["name"] == "wuff" and choices == ["MIT"]:
                # wuff 0.2.10 omits the repository LICENSE (0bb77cb3).
                files = [LICENSES / "wuff-MIT.txt"]
            elif pkg["name"] == "alloc-stdlib" and choices == ["BSD-3-Clause"]:
                # Sibling crate in the same Dropbox repository. The common
                # license ships in the parent alloc-no-stdlib crate.
                assert pkg["repository"] == next(p["repository"] for p in desktop.values()
                                                 if p["name"] == "alloc-no-stdlib")
                files = [roots["alloc-no-stdlib"] / "LICENSE"]
            elif choices == ["BSL-1.0"]:
                files = [roots["error-code"] / "LICENSE"]
            elif choices == ["CC0-1.0"]:
                files = [LICENSES / "CC0-1.0.txt"]
            else:
                sys.exit(f"Missing license text for {key}")
        if pkg["name"] == "lua-src":
            # The Rust build helper and the linked Lua runtime have separate
            # MIT copyright notices. Lua ships the latter in its public header.
            header, = root.glob("lua-5.4.*/lua.h")
            notice = header.read_text(encoding="utf-8").rsplit("/*", 1)[-1].split("*/", 1)[0]
            notice = "\n".join(line.lstrip("* ") for line in notice.splitlines()).strip()
            if "Lua.org, PUC-Rio" not in notice or "Permission is hereby granted" not in notice:
                sys.exit("Review the bundled Lua 5.4 notice")
            refs_runtime = notice
        else:
            refs_runtime = None
        if pkg["name"] == "ratex-katex-fonts":
            if pkg["version"] != "0.1.16":
                sys.exit("Review KaTeX font copyright and reserved names")
            files.extend([LICENSES / "katex-fonts.txt", root / "fonts" / "OFL.txt"])
        if pkg["name"] == "syntect":
            # The packed syntax definitions ship in the executable. Their
            # upstream notices are separate from the parser's MIT license.
            if pkg["version"] != "5.3.0":
                sys.exit("Review the bundled syntect syntax definitions")
            files.append(LICENSES / "syntect-syntaxes.txt")
        if pkg["name"] == "epaint_default_fonts":
            fonts = sorted((root / "fonts").glob("*.txt"), key=lambda f: f.name)
            if len(fonts) != 4:
                sys.exit("Review bundled font notices")
            files.extend(fonts)
        refs = []
        has_mit = False
        for f in files:
            text = f.read_text(encoding="utf-8").strip()
            has_mit |= "permission is hereby granted" in " ".join(text.lower().split())
            refs.append(str(texts.setdefault(text, len(texts) + 1)))
        if "MIT" in selected[key].split() and not has_mit:
            sys.exit(f"Missing MIT notice for {key}")
        if refs_runtime:
            refs.append(str(texts.setdefault(refs_runtime, len(texts) + 1)))
        index.append(f"{pkg['name']} {pkg['version']} — {selected[key]} [{', '.join(refs)}]")
    index.extend(f"\n[{n}]\n{text}\n" for text, n in texts.items())
    output.write_bytes("\n".join(index).encode("utf-8"))
    print(f"Checked {len(packages)} dependencies, included {len(desktop)} desktop packages")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
