"""Exercise the Windows release contract locally without publishing anything."""

import hashlib
import io
import json
import tarfile
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "packaging"))
import release
from windows import runtime


class DLLCoverage(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.archive = self.root / runtime.ARCHIVE
        self.root = self.root / "installed"
        self.root.mkdir()
        self.dlls = {name: row["sha256"] for name, row in runtime.LOCK.items()}
        for name in runtime.FFMPEG | {"libopenh264.dll", "libkvazaar.dll"}:
            self.dlls[name] = hashlib.sha256(name.encode()).hexdigest()

    def test_reviewed_packages(self):
        rows = runtime.inventory(self.dlls)
        for dll, row in rows.items():
            with self.subTest(dll=dll):
                self.assertTrue(row["notices"])
                self.assertTrue(row["version"])
                if "GPL" in row["license"] and dll not in runtime.PRIVATE:
                    self.assertRegex(row["source"]["sha256"], "^[a-f0-9]{64}$")
                    self.assertTrue(row["source"]["name"].endswith(
                        row["version"].split(":")[-1] + ".src.tar.zst"))
        self.assertIn("libmpg123-0.dll", rows)
        self.assertIn("msys2/glslang/LICENSE.txt", rows["libshaderc_shared.dll"]["notices"])
        self.assertIn("msys2/fast_float/LICENSE-MIT", rows["libplacebo-387.dll"]["notices"])
        self.assertEqual(rows["libkvazaar.dll"]["license"], "BSD-3-Clause")
        self.assertEqual(rows["libgcc_s_seh-1.dll"]["source"], rows["libstdc++-6.dll"]["source"])
        self.assertIn("COPYING", str(rows["libmp3lame-0.dll"]["notices"]))
        self.assertIn("PATENTS", str(rows["libvpx-1.dll"]["notices"]))

    def test_unknown_updated_or_missing_dll(self):
        with self.assertRaisesRegex(ValueError, "Unreviewed"):
            runtime.inventory({**self.dlls, "extra.dll": "a" * 64})
        with self.assertRaisesRegex(ValueError, "updated"):
            runtime.inventory({**self.dlls, "libmp3lame-0.dll": "a" * 64})
        del self.dlls["libmpg123-0.dll"]
        with self.assertRaisesRegex(ValueError, "mpg123"):
            runtime.inventory(self.dlls)

    def test_archive_and_installed_tree(self):
        # Exercise real tar validation with small stand-ins for large dependencies.
        lock = json.loads(json.dumps(runtime.LOCK))
        payload = {"README.md": (runtime.HERE / "dependencies.md").read_bytes(),
                   runtime.NOTICE: (runtime.HERE / runtime.NOTICE).read_bytes()}

        def fixture(name):
            payload[name] = name.encode()
            return hashlib.sha256(payload[name]).hexdigest()

        for name, row in lock.items():
            row["sha256"] = hashlib.sha256(name.encode()).hexdigest()
            for notice in row["notices"]:
                row["notices"][notice] = fixture("msys2/" + notice)
            if "source" in row:
                row["source"]["sha256"] = fixture(row["source"]["name"])
        private = {k: (p, v, lic, {n: fixture(n) for n in notices})
                   for k, (p, v, lic, notices) in runtime.PRIVATE.items()}
        for dll in self.dlls:
            (self.root / dll).write_bytes(dll.encode())

        def pack():
            with tarfile.open(self.archive, "w:gz") as tar:
                for name, contents in payload.items():
                    member = tarfile.TarInfo(name)
                    member.size = len(contents)
                    tar.addfile(member, io.BytesIO(contents))

        with patch.object(runtime, "LOCK", lock), patch.object(runtime, "PRIVATE", private):
            payload[runtime.INDEX] = json.dumps(runtime.installed(self.root)).encode()
            for name, data in payload.items():
                if name == "README.md" or name.endswith(".zst"):
                    continue
                path = self.root / "licenses" / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(data)
            pack()
            runtime.verify(self.archive, self.root)
            bundled = self.root / runtime.ARCHIVE
            bundled.touch()
            with self.assertRaisesRegex(ValueError, "installed source package"):
                runtime.verify(self.archive, self.root)
            bundled.unlink()
            (self.root / "licenses/msys2/mpg123/COPYING").write_bytes(b"changed")
            with self.assertRaisesRegex(ValueError, "installed notice"):
                runtime.verify(self.archive, self.root)
            source = lock["libmpg123-0.dll"]["source"]["name"]
            payload[source] = b"bad"
            pack()
            with self.assertRaisesRegex(ValueError, "Bad Windows dependency"):
                runtime.verify(self.archive)
            del payload[source]
            pack()
            with self.assertRaisesRegex(ValueError, "archive contents"):
                runtime.verify(self.archive)


class WindowsRelease(unittest.TestCase):
    def test_windows_reference_tools_are_installed_after_packaging(self):
        root = Path(__file__).resolve().parents[1]
        workflow = (root / ".github/workflows/release.yml").read_text()
        build = workflow.index("bash packaging/windows/build.sh")
        tools = workflow.index("mingw-w64-ucrt-x86_64-ffmpeg")
        check = workflow.index("python packaging/windows/check.py")
        self.assertLess(build, tools)
        self.assertLess(tools, check)
        self.assertNotIn("media-path", workflow)

    def test_same_upstream_sources_across_targets(self):
        root = Path(__file__).resolve().parents[1]
        native = (root / "packaging/build-ffmpeg.sh").read_text()
        nix = (root / "nix/ffmpeg.nix").read_text()
        checksums = dict(line.split()[::-1] for line in
                         (root / "packaging/ffmpeg.sha256").read_text().splitlines())
        archives = dict(re.findall(r"^source_archive (\S+) ([a-f0-9]{64}) ", native, re.M))
        for name in ("ffmpeg-9.0.1.tar.xz", "Vulkan-Headers-1.4.363.tar.gz"):
            self.assertIn(f'sha256 = "{archives[name]}"', nix)
            self.assertIn(name, nix)
        self.assertEqual(archives["ffmpeg-9.0.1.tar.xz"], checksums["ffmpeg-9.0.1.tar.xz"])

    def test_ffmpeg_attribution_and_download_links(self):
        root = Path(__file__).resolve().parents[1]
        notice = (root / "packaging/FFmpeg-NOTICE.txt").read_text(encoding="utf-8")
        for text in ("Layercake uses FFmpeg", "LGPL-3.0-or-later", "unmodified FFmpeg",
                     "COPYING.LGPLv3", "COPYING.GPLv3",
                     "reverse engineer", "https://github.com/Ovenling/Layercake/releases",
                     "no charge", release.FFMPEG_SOURCE):
            self.assertIn(text, notice)
        windows = (runtime.HERE / runtime.NOTICE).read_text(encoding="utf-8")
        for text in ("libplacebo", "https://lame.sourceforge.io/", "mpg123", runtime.ARCHIVE,
                     "no charge", "reverse engineer"):
            self.assertIn(text, windows)
        view = (root / "src/preview/src/view.rs").read_text(encoding="utf-8")
        self.assertIn("/releases/download/v{version}/" + runtime.ARCHIVE, view)
        self.assertIn(runtime.NOTICE, view)
        installer = (root / "packaging/windows/setup.nsi").read_text(encoding="utf-8")
        self.assertIn('!insertmacro MUI_PAGE_LICENSE "installer-license.txt"', installer)
        for page in (root / "README.md", root / "docs/releases.md"):
            text = page.read_text(encoding="utf-8")
            self.assertIn("https://ffmpeg.org/", text)
            self.assertIn("https://www.gnu.org/licenses/lgpl-3.0.html", text)
            for name in (release.FFMPEG_SOURCE, runtime.ARCHIVE):
                self.assertIn(f"https://github.com/Ovenling/Layercake/releases/latest/download/{name}", text)

    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.source = root / "inputs"
        self.output = root / "release"
        # Exercise assembly independently of the local VCS layout. An exported
        # source tree may be inside an unrelated repository or have no Git data.
        revision = patch.object(release, "capture", return_value="a" * 40)
        revision.start()
        self.addCleanup(revision.stop)
        self.settings, self.version, self.commit = release.inputs()
        self.artifact = self.source / "build-windows"
        self.artifact.mkdir(parents=True)
        self.name = f"Layercake-{self.version}-x64-setup.exe"
        self.installer = self.artifact / self.name
        self.installer.write_bytes(b"tested installer")
        self.checksum = release.digest(self.installer)
        self.sources = self.artifact / runtime.ARCHIVE
        self.sources.write_bytes(b"verified Windows sources")
        source_hash = release.digest(self.sources)
        verify = patch.object(runtime, "verify")
        self.verify = verify.start()
        self.addCleanup(verify.stop)
        self.metadata = {
            "sources": {"name": runtime.ARCHIVE, "sha256": source_hash},
            "name": self.name, "system": "x86_64-windows", "version": self.version,
            "commit": self.commit, "sha256": self.checksum,
        }
        release.write_json(self.artifact / "build.json", self.metadata)
        (self.artifact / "SHA256SUMS").write_bytes((f"{self.checksum}  {self.name}\r\n"
            f"{source_hash}  {runtime.ARCHIVE}\r\n").encode())
        env = patch.dict(os.environ, {
            "APP": self.settings["app"], "VERSION": self.version, "COMMIT": self.commit,
            "GITHUB_REPOSITORY": "example/layercake", "GITHUB_RUN_ID": "123",
            "WINDOWS_SHA256": self.checksum, "WINDOWS_SOURCES_SHA256": source_hash,
        })
        env.start()
        self.addCleanup(env.stop)

    def test_reject_incomplete_or_replaced_installer(self):
        for name in (self.name, runtime.ARCHIVE, "SHA256SUMS", "build.json"):
            with self.subTest(missing=name):
                path = self.artifact / name
                data = path.read_bytes()
                path.unlink()
                with self.assertRaisesRegex(SystemExit, "Missing or unexpected files"):
                    release.collect_windows(self.artifact, self.output, self.version, self.commit)
                path.write_bytes(data)
        original = self.sources.read_bytes()
        self.sources.write_bytes(b"replacement")
        with self.assertRaisesRegex(SystemExit, "Windows sources differ"):
            release.collect_windows(self.artifact, self.output, self.version, self.commit)
        self.sources.write_bytes(original)
        self.installer.write_bytes(b"replacement")
        with self.assertRaisesRegex(SystemExit, "differs from the verified build"):
            release.collect_windows(self.artifact, self.output, self.version, self.commit)

    def test_reject_wrong_checksum_or_identity(self):
        for field in self.metadata:
            with self.subTest(field=field):
                release.write_json(self.artifact / "build.json", {**self.metadata, field: "other"})
                with self.assertRaisesRegex(SystemExit, "metadata mismatch"):
                    release.collect_windows(self.artifact, self.output, self.version, self.commit)
        release.write_json(self.artifact / "build.json", self.metadata)
        (self.artifact / "SHA256SUMS").write_text("wrong\n")
        with self.assertRaisesRegex(SystemExit, "checksum mismatch"):
            release.collect_windows(self.artifact, self.output, self.version, self.commit)

    def check_draft(self, assets, missing):
        # A draft cannot go live without both the installer and the source.
        tag = f"v{self.version}"
        notice = release.ffmpeg_notice(os.environ["GITHUB_REPOSITORY"], tag)
        self.assertIn(f"/releases/download/{tag}/ffmpeg-source.tar.gz", notice)
        self.assertIn(f"/releases/download/{tag}/{runtime.ARCHIVE}", notice)
        self.assertIn("LGPL version 3 or later", notice)
        draft = {"id": 42, "draft": True, "prerelease": False, "body": "Changes"}
        os.environ.update(GITHUB_EVENT_NAME="push", GITHUB_REF_NAME=tag, GITHUB_REF=f"refs/tags/{tag}")
        for uploaded in (False, True):
            remote = [{"state": "uploaded", "name": name, "digest": digest}
                      for name, digest in assets.items() if name != missing]

            def api(path, *args):
                if "/assets?" in path:
                    return [remote]
                if args[-1].startswith("body="):
                    self.assertEqual(args[-1], f"body={notice}\n\nChanges")
                    draft["body"] = args[-1][5:]
                    return draft
                self.assertTrue(uploaded, "An incomplete draft must not be published")
                self.assertIn("draft=false", args)
                return {**draft, "draft": False, "tag_name": tag, "immutable": True}

            def gh(command, check, **kwargs):
                self.assertTrue(check)
                if command[2] == "verify":
                    self.assertTrue(uploaded)
                    return subprocess.CompletedProcess(command, 0, stderr="")
                self.assertEqual(command, [
                    "gh", "release", "upload", tag, "--repo", os.environ["GITHUB_REPOSITORY"],
                    str(self.output / missing),
                ])
                if uploaded:
                    remote.append({"state": "uploaded", "name": missing, "digest": assets[missing]})

            with (
                self.subTest(missing=missing, uploaded=uploaded),
                patch.object(release, "check_source", return_value=(self.settings, self.version, self.commit)),
                patch.object(release, "verify_tag"),
                patch.object(release, "find_release", return_value=draft),
                patch.object(release, "api", side_effect=api),
                patch.object(release.subprocess, "run", side_effect=gh),
            ):
                if uploaded:
                    release.publish(self.output)
                else:
                    with self.assertRaisesRegex(SystemExit, "Draft is missing"):
                        release.publish(self.output)

    def test_same_release_as_linux(self):
        nix = self.source / "build-nix"
        nix.mkdir()
        (nix / release.FFMPEG_SOURCE).write_bytes(b"tested FFmpeg source archive")
        release.write_json(nix / "nix-build.json", [
            {"outputs": {"out": f"/nix/store/{'0' * 32}-{package}-{self.version}"}}
            for package in release.NIX_PACKAGES
        ])
        for target in self.settings["native"]:
            directory = self.source / f"build-native-{target}"
            directory.mkdir()
            package = directory / release.package_asset(target, self.version)
            package.write_bytes(target.encode())
            release.write_json(directory / "build.json", {
                "commit": self.commit, "version": self.version, "target": target,
                "image": "fixture@sha256:" + "0" * 64, "imageId": "sha256:" + "1" * 64,
                "sha256": {package.name: release.digest(package)},
            })
        sbom = self.source.parent / "source.spdx.json"
        release.write_json(sbom, {"spdxVersion": "SPDX-2.3"})
        def archive(command, stdout, check):
            self.assertTrue(check)
            self.assertEqual(command[:3], ["git", "archive", "--format=tar.gz"])
            self.assertEqual(command[-1], self.commit)
            stdout.write(b"source archive")

        with (patch.object(release.subprocess, "run", side_effect=archive),
              patch.object(release, "verify_ffmpeg_source") as verify):
            release.assemble(self.source, self.output, sbom)
            verify.assert_called_once_with(nix / release.FFMPEG_SOURCE)
            self.verify.assert_called_once_with(self.sources)
        manifest = json.loads((self.output / "release-manifest.json").read_text())
        self.assertEqual(manifest["windows"], self.metadata)
        os.environ["RELEASE_SHA256"] = release.digest(self.output / "SHA256SUMS")

        def expected():
            return release.release_assets(self.output, self.settings, self.version, self.commit)

        assets = expected()
        self.assertEqual(assets[self.name], f"sha256:{self.checksum}")
        self.assertEqual(set(assets), {
            self.name, runtime.ARCHIVE, release.FFMPEG_SOURCE, "source.spdx.json", "release-manifest.json", "SHA256SUMS",
            f"layercake-{self.version}-source.tar.gz",
            *(release.package_asset(target, self.version) for target in self.settings["native"]),
        })
        self.assertEqual(set(manifest), {
            "repository", "workflowRun", "commit", "version", "source", "sbom",
            "nix", "native", "windows", "ffmpeg",
        })
        extra = self.output / "unexpected-binary"
        extra.write_bytes(b"unverified")
        with self.assertRaisesRegex(SystemExit, "Missing or unexpected files"):
            expected()
        extra.unlink()
        self.check_draft(assets, self.name)
        self.check_draft(assets, release.FFMPEG_SOURCE)
        self.check_draft(assets, runtime.ARCHIVE)
        ffmpeg = self.output / release.FFMPEG_SOURCE
        original = ffmpeg.read_bytes()
        ffmpeg.write_bytes(b"changed")
        with self.assertRaisesRegex(SystemExit, "do not match SHA256SUMS"):
            expected()
        ffmpeg.write_bytes(original)
        (self.output / self.name).write_bytes(b"changed")
        with self.assertRaisesRegex(SystemExit, "do not match SHA256SUMS"):
            expected()
        (self.output / self.name).unlink()
        with self.assertRaisesRegex(SystemExit, "Missing or unexpected files"):
            expected()


if __name__ == "__main__":
    unittest.main()
