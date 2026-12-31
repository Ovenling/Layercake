"""Exercise an installed package with only System32 on PATH."""
import argparse
import ctypes
import hashlib
import json
import os
import re
from pathlib import Path
import shutil
import subprocess
import tempfile
import winreg

import runtime

ROOT = Path(__file__).resolve().parents[2]
KEY = r"Software\Microsoft\Windows\CurrentVersion\Uninstall\ing.ovenl.layercake"


def installed():
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, KEY, 0,
                            winreg.KEY_READ | winreg.KEY_WOW64_64KEY) as key:
            return Path(winreg.QueryValueEx(key, "InstallLocation")[0])
    except FileNotFoundError:
        return None


def exercise(setup, work, shortcut, desktop, previous=None):
    dest = work / "Layercake Test"
    env = {k: v for k, v in os.environ.items()
           if not k.startswith(("LAYERCAKE_", "MSYS"))}
    env["PATH"] = os.path.join(os.environ["SYSTEMROOT"], "System32")

    # Resolve independent fixture/probe tools before switching to the isolated
    # application environment. The installed programs only see System32.
    ffmpeg = shutil.which("ffmpeg.exe")
    ffprobe = shutil.which("ffprobe.exe")
    if not ffmpeg or not ffprobe:
        raise RuntimeError("The MSYS2 test environment needs ffmpeg and ffprobe")

    ffmpeg, ffprobe = Path(ffmpeg).resolve(), Path(ffprobe).resolve()

    def run(exe, *args, commands=None, timeout=120):
        print("Testing", exe.name, *args[:2], flush=True)
        command = [exe, *args]
        if args and args[0] == "/S":
            # NSIS consumes the remainder of the command line as an unquoted
            # Windows path. list2cmdline quotes /D= as a whole for paths with spaces.
            flag, path = args[-1].split("=", 1)
            destination = flag + "=" + path.replace("/", "\\")
            command = f'"{exe}" /S {destination}'
        # Only the independent CLI tools need the MSYS2 codec dependencies.
        runtime = None if exe in (ffmpeg, ffprobe) else env
        result = subprocess.run(command, cwd=work, env=runtime, input=commands,
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=timeout)
        if result.returncode:
            raise RuntimeError((exe.name, result.returncode, result.stdout[-500:], result.stderr[-1500:]))
        return result.stdout

    try:
        retired = ("licenses/ffmpeg/ffmpeg-9.0.1.tar.xz",
                   "ffmpeg.exe", "ffprobe.exe", "avdevice-63.dll", "libcaca-0.dll", "libopenal-1.dll",
                   "Qt6Widgets.dll", "Qt6Multimedia.dll", "plugins/multimedia/ffmpegmediaplugin.dll",
                   "plugins/styles/qmodernwindowsstyle.dll")
        extra = dest / "plugins/styles/unrelated.txt"
        if previous:
            # Use an actual old release to test the previous installer's
            # ownership list. A user file below plugins must survive.
            run(previous, "/S", f"/D={dest}", timeout=300)
            assert installed() == dest and (dest / "layercake.rcc").is_file()
            assert (dest / "qsb.exe").is_file() and (dest / "qml").is_dir()
            extra.parent.mkdir(parents=True, exist_ok=True)
            extra.write_bytes(b"keep")
        for upgrade in (False, True):
            if upgrade:
                (dest / "layercake-render-worker.exe").unlink()
                for name in retired:
                    (dest / name).parent.mkdir(parents=True, exist_ok=True)
                    (dest / name).write_bytes(b"old bundle")
                extra.write_bytes(b"keep")
            run(setup, "/S", f"/D={dest}", timeout=300)
            run(dest / "layercake-render.exe", "--check-ffmpeg")
            runtime.verify(setup.parent / runtime.ARCHIVE, dest)
            licenses = dest / "licenses"
            media = licenses / "ffmpeg"
            for path in (licenses / "FFmpeg-NOTICE.txt", media / "FFmpeg-BUILD.md",
                         media / "build-ffmpeg.sh"):
                if path.read_bytes() != (ROOT / "packaging" / path.name).read_bytes():
                    raise RuntimeError(f"Incorrect installed file: {path}")
            for row in (ROOT / "packaging/ffmpeg.sha256").read_text().splitlines():
                digest, name = row.split()
                if name.startswith("ffmpeg-"):
                    continue
                if hashlib.sha256((media / name).read_bytes()).hexdigest() != digest:
                    raise RuntimeError(f"Incorrect FFmpeg license: {name}")
            if any(media.glob("ffmpeg*.tar*")):
                raise RuntimeError("FFmpeg source belongs in the separate release asset")
            config = (media / "ffmpeg-config.txt").read_text()
            if ("--disable-gpl --disable-nonfree" not in config
                    or "--disable-programs" not in config
                    or "--extra-cflags=-I../Vulkan-Headers-1.4.363/include" not in config):
                raise RuntimeError("Unexpected FFmpeg build configuration")
            assert not any(dll for dll in dest.glob("*.dll")
                           if re.search(r"x26[45]", dll.name, re.I))
            assert desktop.is_file(), desktop
            assert not any((dest / name).exists() for name in retired)
            assert (dest / "layercake-render-worker.exe").is_file()
            if upgrade or previous:
                assert extra.read_bytes() == b"keep"
                extra.unlink()
                extra.parent.rmdir()
                # The reused destination held a user file at upgrade. Remove
                # the now-empty test tree after verifying it was preserved.
                extra.parent.parent.rmdir()
            assert installed() == dest and shortcut.is_file(), (installed(), dest, shortcut)
        source = work / "Demo scene.motion.lua"
        source.write_text("""return Layercake.composition {
  width=320, height=180, fps=30, duration_in_frames=12,
  setup=function(scene)
    scene:rectangle {x=0,y=0,width=320,height=180,fill='#153453'}
    local box=scene:rectangle {x=20,y=50,width=80,height=80,fill='#f48944'}
    scene:text {x=110,y=60,width=200,height=60,text='Layercake',color='#ffffff',fontSize=25}
    return function(ctx) box:set{x=20+ctx.frame*5} end
  end
}""", encoding="utf-8")
        host = dest / "layercake-lua-host.exe"
        output = run(host, source, "--no-watch", commands=(
            b'{"type":"frame","frame":3}\n{"type":"reload"}\n{"type":"shutdown"}\n'))
        events = [json.loads(line) for line in output.splitlines()]
        assert len(events) == 3 and events[0]["type"] == "ready" and events[-1]["type"] == "reloaded", output[:500]
        assert not (dest / "layercake.rcc").exists()
        assert not (dest / "qt.conf").exists()
        assert not any(dest.glob("Qt*.dll"))
        assert not (dest / "qsb.exe").exists()
        assert not (dest / "qml").exists()
        notices = (dest / "licenses/layercake-rust-NOTICES.txt").read_text(encoding="utf-8")
        assert "YAML/YAML.sublime-syntax" in notices
        assert not (dest / "plugins/multimedia").exists()
        resources = ROOT / "tests/fixtures/lua/shared_resources.lua"
        run(host, resources, "--audio-output", work / "resources.wav",
            "--audio-start", "0", "--audio-end", "29")
        assert (work / "resources.wav").stat().st_size > 1000
        shader = work / "shader.lua"
        shutil.copyfile(ROOT / "tests/fixtures/lua/shadertoy_uniforms.lua", shader)
        assert b"fragment.frag" in run(host, shader, "--no-watch", commands=b'{"type":"shutdown"}\n')
        render = dest / "layercake-render.exe"
        common = ["--lua", source, "--width", "320", "--height", "180", "--fps", "30",
                  "--duration", "12", "--backend", "software"]
        run(render, *common, "--frame", "2", "--output", "frame.png")
        assert (work / "frame.png").read_bytes()[:8] == b"\x89PNG\r\n\x1a\n"
        run(render, *common, "--frames", "0:5", "--hardware-encoder", "none",
            "--workers", "1", "--video-output", "clip.mp4")
        info = json.loads(run(ffprobe, "-v", "error", "-show_streams", "-of", "json", "clip.mp4"))
        video = next(s for s in info["streams"] if s["codec_type"] == "video")
        assert (video["codec_name"], video["width"], video["height"], int(video["nb_frames"])) == ("h264",320,180,6)
        run(render, *common, "--frames", "0:5", "--hardware-encoder", "none",
            "--workers", "1", "--codec", "h265", "--video-output", "hevc.mp4")
        info = json.loads(run(ffprobe, "-v", "error", "-count_frames", "-show_streams", "-of", "json", "hevc.mp4"))
        hevc = info["streams"][0]
        assert (hevc["codec_name"], hevc["width"], hevc["height"], int(hevc["nb_read_frames"])) == ("hevc",320,180,6)
        run(render, *common, "--frames", "0:5", "--workers", "2", "--frames-dir", "frames")
        assert len(list((work / "frames").glob("*.png"))) == 6
        run(ffmpeg, "-v", "error", "-f", "lavfi", "-i", "sine=duration=1", "tone.wav")
        run(dest / "layercake-analyze-audio.exe", "tone.wav", "--output", "analysis.json")
        assert json.loads((work / "analysis.json").read_bytes())["fps"] == 60
        worker = dest / "layercake-render-worker.exe"
        assert len(run(worker, "--decode-waveform", "tone.wav")) >= 8000 * 4
        assert json.loads(run(worker, "--decode-image", "frame.png").split(b"\n", 1)[0])["originalWidth"] == 320
        image = ROOT / "tests/fixtures/images/green-alpha.avif"
        header, pixels = run(worker, "--decode-image", image).split(b"\n", 1)
        info = json.loads(header)
        assert (info["originalWidth"], info["originalHeight"]) == (64, 32)
        assert len(pixels) == info["bytes"] and 99 <= pixels[3] <= 105
        run(ffmpeg, "-v", "error", "-display_rotation", "90", "-i", "clip.mp4", "-c", "copy", "rotated.mp4")
        imported = work / "Rotated clip.lua"
        imported.write_text("""return Layercake.composition {setup=function(scene)
  local info=Layercake._video_info('rotated.mp4')
  assert(info.width==180 and info.height==320 and not info.audio)
  scene:video {src='rotated.mp4'}
end}""", encoding="utf-8")
        run(render, "--lua", imported, "--width", "180", "--height", "320", "--fps", "30",
            "--duration", "6", "--frames", "0:5", "--backend", "software", "--workers", "2",
            "--codec", "gif", "--transparent", "--video-output", "imported.gif")
        info = json.loads(run(ffprobe, "-v", "error", "-count_frames", "-show_streams", "-of", "json", "imported.gif"))
        gif, = info["streams"]
        assert (gif["codec_name"], gif["width"], gif["height"], int(gif["nb_read_frames"])) == ("gif",180,320,6)
        run(dest / "layercake-preview.exe", source, "--width", "320", "--height", "180",
            "--fps", "30", "--duration", "12", "--screenshot", work / "preview.png")
        assert (work / "preview.png").stat().st_size > 1000
    finally:
        if installed() == dest and (dest / "Uninstall.exe").is_file():
            sentinel = dest / "unrelated.txt"
            sentinel.write_text("keep")
            run(dest / "Uninstall.exe", "/S", f"_?={dest}")
            assert not desktop.exists(), desktop
            assert installed() is None and not shortcut.exists()
            assert sentinel.exists() and not (dest / "layercake-preview.exe").exists()
            assert {p.name for p in dest.iterdir()} <= {"Uninstall.exe", "unrelated.txt"}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("installer", type=Path)
    parser.add_argument("--keep", type=Path)
    parser.add_argument("--upgrade-from", type=Path, help="Installer for the previous runtime")
    options = parser.parse_args()
    shortcut = Path(os.environ["APPDATA"]) / "Microsoft/Windows/Start Menu/Programs/Layercake.lnk"
    # Resolve redirected desktops, including OneDrive, as the installer does.
    folder = ctypes.create_unicode_buffer(260)
    if ctypes.windll.shell32.SHGetFolderPathW(None, 0x10, None, 0, folder):
        raise RuntimeError("Cannot locate the desktop")
    desktop = Path(folder.value) / "Layercake.lnk"
    if installed() is not None or shortcut.exists() or desktop.exists():
        raise RuntimeError("Use an account without an existing Layercake installation")
    with tempfile.TemporaryDirectory() as directory:
        work = options.keep.resolve() if options.keep else Path(directory)
        if options.keep:
            work.mkdir()
        previous = options.upgrade_from.resolve() if options.upgrade_from else None
        exercise(options.installer.resolve(), work, shortcut, desktop, previous)
    print("Windows installer and application checks passed")


if __name__ == "__main__":
    main()
