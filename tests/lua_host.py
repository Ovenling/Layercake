"""Exercise one persistent host over real stdin and stdout pipes."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import time


def main(binary):
    with tempfile.TemporaryDirectory() as root:
        root = Path(root) / "試作 scenes"
        root.mkdir()
        source = root / "試作.lua"
        module = root / "local_color.lua"
        module.write_text('return "#123abc"\n')
        original = """
local color = require('local_color')
return {
  width = 64, height = 32, fps = 24,
  props = {name = 'default'},
  resolve_metadata = function(props)
    return {duration_in_frames = props.duration or 8}
  end,
  render = function(frame, props)
    if frame == 6 then error('bad frame') end
    if props.broken then error('rejected candidate') end
    return {type='Scene', props={fill=color, x=frame, label=props.name}, children={}}
  end
}
"""
        source.write_text(original, encoding="utf8")

        with subprocess.Popen([binary, str(source), "--no-watch"],
                              stdin=subprocess.PIPE, stdout=subprocess.PIPE) as host:
            def expect(kind):
                line = host.stdout.readline()
                assert line, f"Host quit while waiting for {kind}, exit status {host.poll()}"
                msg = json.loads(line)
                assert msg["type"] == kind and msg["protocolVersion"] == 1, msg
                return msg

            def send(kind, **fields):
                data = json.dumps(dict(type=kind, **fields), ensure_ascii=False)
                host.stdin.write((data + "\n").encode("utf8"))
                host.stdin.flush()

            try:
                ready = expect("ready")
                assert ready["reset"] and ready["composition"] == {
                    "width": 64, "height": 32, "fps": 24, "durationInFrames": 8}
                assert ready["inputProps"]["name"] == "default"
                # Split at arbitrary bytes, then coalesce two complete messages.
                host.stdin.write(b'{"type":"fr')
                host.stdin.flush()
                host.stdin.write(b'ame","frame":4}\n{"type":"frame","frame":6}\n')
                host.stdin.flush()
                frame = expect("frame")
                assert frame["frame"] == 4 and not frame["reset"]
                error = expect("load-error")
                assert error["preservingLastValidPreview"] and "bad frame" in error["message"]
                send("frame", frame=2)
                assert expect("frame")["frame"] == 2
                source.write_text("return {", encoding="utf8")
                send("reload")
                assert expect("reload-error")["preservingLastValidPreview"]
                send("frame", frame=3)
                assert not expect("frame")["reset"]
                source.write_text(original, encoding="utf8")
                module.write_text('return "#cba321"\n')
                send("reload")
                changed = expect("reloaded")
                assert changed["frame"] == 3 and changed["reset"]
                assert any(c.get("value") == "#cba321" for c in changed["commands"])
                send("props", props={"broken": True})
                error = expect("reload-error")
                assert "rejected candidate" in error["message"] and error["preservingLastValidPreview"]
                send("frame", frame=5)
                assert expect("frame")["inputProps"]["name"] == "default"
                # A non-ASCII value bigger than a single host pipe read.
                name = "ゆ" * 24000
                send("props", props={"duration": 14, "name": name})
                changed = expect("props")
                assert changed["inputProps"]["name"] == name
                assert changed["composition"]["durationInFrames"] == 14
                send("unknown")
                assert "frame" in expect("error")["message"]
                send("shutdown")
                assert host.wait(timeout=10) == 0
            finally:
                if host.poll() is None:
                    host.kill()


def font_reloads(binary):
    """A failed reload must keep the previous session's font data alive."""
    fixtures = Path(__file__).resolve().parent / "fixtures" / "fonts"
    with tempfile.TemporaryDirectory() as root:
        path = Path(root) / "active.font"
        source = Path(root) / "font.lua"
        path.write_bytes((fixtures / "single-glyph.woff2").read_bytes())
        source.write_text("""
return Layercake.composition {
  assets = {{type='font',src='active.font'}},
  setup = function(scene)
    local function width(family)
      return Layercake.text.measure_text('XX', {width=2000, font_size=100, font_family=family}).width
    end
    if width('Layercake Color Test') == 200 then error('rejected replacement') end
    local shape = scene:rectangle{height=10}
    return function(ctx) shape:set{width=width('Layercake Test') + ctx.frame} end
  end
}
""", encoding="utf8")
        with subprocess.Popen([binary, str(source)], stdin=subprocess.PIPE, stdout=subprocess.PIPE) as host:
            def expect(kind, width=None):
                reply = json.loads(host.stdout.readline())
                assert reply["type"] == kind, reply
                if width is not None:
                    assert any(c.get("key") == "width" and c["value"] == width
                               for c in reply["commands"]), reply
                return reply

            def replace(contents):
                tmp = path.with_suffix(".tmp")
                tmp.write_bytes(contents)
                tmp.replace(path)

            try:
                expect("ready", 160)
                replace(b"wOF2")
                # Playback keeps sending frame requests. The file watcher
                # must run even if the command stream never becomes idle.
                deadline = time.monotonic() + 4
                while True:
                    host.stdin.write(b'{"type":"frame","frame":0}\n')
                    host.stdin.flush()
                    reply = json.loads(host.stdout.readline())
                    if reply["type"] == "reload-error":
                        assert reply["preservingLastValidPreview"]
                        expect("frame")
                        break
                    assert reply["type"] == "frame" and time.monotonic() < deadline, reply
                    time.sleep(.02)
                replace((fixtures / "layercake-color-test.ttf").read_bytes())
                assert "rejected replacement" in expect("reload-error")["message"]
                host.stdin.write(b'{"type":"frame","frame":1}\n')
                host.stdin.flush()
                expect("frame", 161)
                replace((fixtures / "single-glyph.woff").read_bytes())
                expect("reloaded", 161)
                host.stdin.write(b'{"type":"shutdown"}\n')
                host.stdin.flush()
                assert host.wait(timeout=10) == 0
            finally:
                if host.poll() is None:
                    host.kill()


if __name__ == "__main__":
    main(sys.argv[1])
    font_reloads(sys.argv[1])
