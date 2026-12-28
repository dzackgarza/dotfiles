"""Return observed samples immediately, followed by the original LOESS / ARIMA fit."""
import json
import subprocess
import sys
from pathlib import Path

import dbus


def history(seconds):
    bus = dbus.SystemBus()
    name = "org.freedesktop.UPower"
    manager = dbus.Interface(bus.get_object(name, "/org/freedesktop/UPower"), name)
    path = next(p for p in manager.EnumerateDevices() if "/battery_" in p)
    device = dbus.Interface(bus.get_object(name, path), name + ".Device")
    return sorted(device.GetHistory("charge", seconds, max(60, seconds // 60)))


if __name__ == "__main__":
    seconds = int(sys.argv[1])
    rows = history(seconds)
    print(json.dumps({"samples": rows}), flush=True)
    observations = [row for row in rows if row[2]]
    if len(observations) < 3:
        sys.exit("Too few UPower samples to fit a forecast")
    program = Path(__file__).with_name("forecast.R").read_text()
    subprocess.run([str(Path.home() / ".local/bin/Rscript"), "-e", program,
                    str(seconds), json.dumps(observations)], check=True, timeout=40)
