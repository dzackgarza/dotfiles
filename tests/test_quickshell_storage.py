import importlib.util
import json
import subprocess
from pathlib import Path


SHELL = Path(__file__).resolve().parents[1] / "stow/quickshell/.config/quickshell"
spec = importlib.util.spec_from_file_location("storage", SHELL / "scripts/storage.py")
storage = importlib.util.module_from_spec(spec)
spec.loader.exec_module(storage)


def snapshot(directory, day, root, sizes):
    data = dict(root=root, taken_at=f"2026-01-{day:02}T00:00:00+00:00",
                dirs={name: size * 1048576 for name, size in sizes.items()})
    (directory / f"snap_202601{day:02}_000000.json").write_text(json.dumps(data))


def test_positive_growth_and_fresher_tmp_tree(tmp_path):
    snapshot(tmp_path, 1, "/", {"/a": 1, "/b": 50})
    snapshot(tmp_path, 2, "/", {"/a": 3, "/b": 40, "/empty": 0, "/tmp/old": 80})
    tmp = tmp_path / "tmp"
    tmp.mkdir()
    snapshot(tmp, 1, "/tmp", {"/tmp": 50})
    snapshot(tmp, 3, "/tmp", {"/tmp": 10, "/tmp/new": 10})
    growth = storage.report(tmp_path, 7, False)["rows"]
    assert [(r["name"], r["amount"]) for r in growth] == [
        ("/tmp/new", 10 * 1048576), ("/a", 2 * 1048576)
    ]
    largest = storage.report(tmp_path, 7, True)["rows"]
    assert largest[0]["name"] == "/b"
    assert all(r["size"] > 0 for r in largest)


def test_process_average_includes_idle_samples_and_sorts_numerically():
    script = (SHELL / "Storage.js").read_text() + """
    const active = (PID, read) => ({PID, cmd:"app", "kB_rd/s":read, "kB_wr/s":0})
    const {rows} = activity([[active(2, 20), active(10, 4), active(9, -1)], []], 5)
    console.log(JSON.stringify([
        sorted(rows, "read", true, "").map(r => [r.pid, r.left, r.amount]),
        sorted(rows, "pid", true, "").map(r => r.pid)
    ]))
    """
    output = subprocess.check_output(["bun", "-e", script], text=True)
    assert json.loads(output) == [[[2, "10.0 KiB/s", 102400], [10, "2.0 KiB/s", 20480]], [10, 2]]
