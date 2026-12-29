import json
import os
import subprocess
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
CASE = ROOT / "stow/quickshell/.config/quickshell/UsageEntryTest.qml"


def test_agy_99_percent_used_shows_reset_countdown():
    env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QSG_RENDER_LOOP="basic")
    with subprocess.Popen(
        ["qs", "-p", str(CASE)],
        cwd=ROOT,
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    ) as process:
        lines = []
        for line in process.stdout:
            lines.append(line)
            if "AGY_ENTRY=" in line:
                break
        process.terminate()
        remainder, _ = process.communicate(timeout=10)
        output = "".join(lines) + remainder

    print(output)
    assert process.returncode in (0, -15), output
    line = next(line for line in output.splitlines() if "AGY_ENTRY=" in line)
    actual = json.loads(line.split("AGY_ENTRY=", 1)[1])
    assert actual["text"] == "30m"
    assert actual["percent"] == 100
