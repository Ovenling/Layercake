"""Cancel only a renderer launched by this test, with its workers running."""
from pathlib import Path
import subprocess
import sys
import tempfile
import time


def running(pid):
    try:
        status = Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()
        return status[0] not in ("Z", "X")
    # Linux can report ENOENT on open or ESRCH on read when a worker exits.
    except (FileNotFoundError, ProcessLookupError):
        return False


def test_cancel(program):
    if not Path("/proc/thread-self/comm").is_file():
        return 77
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        source = root / "animation.lua"
        source.write_text("""
return Layercake.composition {setup = function(scene)
  local rect = scene:rectangle {width=80,height=80,fill="#2363aa"}
  return function(ctx) rect:set {x=ctx.frame%400} end
end}
""")
        output = root / "existing.mp4"
        output.write_bytes(b"previous export")
        args = [program, "--lua", str(source), "--width", "640", "--height", "360",
                "--backend", "software", "--workers", "3", "--hardware-encoder", "none",
                "--frames", "0:5999", "--video-output", str(output)]
        with subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL) as job:
            try:
                # The coordinator renders frame 0 itself. Two scoped threads
                # render the other interleaved frames, with a separate output
                # thread responsible for the temporary movie.
                tasks = Path(f"/proc/{job.pid}/task")
                deadline = time.monotonic() + 15
                while True:
                    assert job.poll() is None, "Renderer exited before cancellation"
                    workers = []
                    for task in tasks.iterdir():
                        try:
                            name = (task / "comm").read_text().strip()
                        except (FileNotFoundError, ProcessLookupError):
                            continue
                        if name.startswith("render-"):
                            workers.append(task.name)
                    if len(workers) == 2 and any(root.glob(".layercake-*")):
                        break
                    assert time.monotonic() < deadline, f"Expected two background render threads, got {workers}"
                    time.sleep(0.01)
            finally:
                if job.poll() is None:
                    job.kill()
                job.wait(timeout=10)
        deadline = time.monotonic() + 5
        while any(running(pid) for pid in workers):
            assert time.monotonic() < deadline, "Render worker outlived its coordinator"
            time.sleep(0.02)
        assert output.read_bytes() == b"previous export", "Canceled export replaced its destination"
    return 0


if __name__ == "__main__":
    sys.exit(test_cancel(sys.argv[1]))
