import json
import os
import subprocess
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
CASE = ROOT / "stow/quickshell/.config/quickshell/UsageEntryTest.qml"


def entry(marker):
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
            if marker in line:
                break
        process.terminate()
        remainder, _ = process.communicate(timeout=10)
        output = "".join(lines) + remainder

    print(output)
    assert process.returncode in (0, -15), output
    line = next(line for line in output.splitlines() if marker in line)
    return json.loads(line.split(marker, 1)[1])


def test_agy_99_percent_used_shows_reset_countdown():
    actual = entry("AGY_ENTRY=")
    assert actual["text"] == "30m"
    assert actual["percent"] == 100


def test_long_reset_has_no_decimal_hours():
    actual = entry("LONG_RESET_ENTRY=")
    assert actual["text"] == "101h"
    assert actual["percent"] == 100
