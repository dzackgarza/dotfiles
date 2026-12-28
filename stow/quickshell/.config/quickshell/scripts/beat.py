"""Drive Caelestia's beat animation with the Arch aubio bindings."""
import signal
import subprocess
import sys
from pathlib import Path

import numpy as np

prefix = Path.home() / ".local/share/quickshell-port/usr/lib"
sys.path.insert(0, str(prefix / f"python{sys.version_info.major}.{sys.version_info.minor}/site-packages"))
import aubio

# Only the speaker monitor, using the same tempo parameters as beat_detector.cpp.
hop = 512
tempo = aubio.tempo("default", 1024, hop, 44100)
signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
with subprocess.Popen(
    ["parec", "--device=@DEFAULT_MONITOR@", "--raw", "--format=float32le",
     "--channels=1", "--rate=44100"], stdout=subprocess.PIPE,
) as monitor:
    try:
        while len(buf := monitor.stdout.read(hop * 4)) == hop * 4:
            if tempo(np.frombuffer(buf, dtype="<f4"))[0]:
                print(f"BPM: {tempo.get_bpm():.1f}", flush=True)
    finally:
        monitor.terminate()
