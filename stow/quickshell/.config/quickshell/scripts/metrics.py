"""One sample clock for host, root disk and active client process tree."""
import json
import math
import select
import subprocess
import sys
import time
from pathlib import Path

import psutil

SECTOR_BYTES = 512  # Linux block statistics report sectors in 512-byte units.

# Derivative-adaptive low-pass parameters. The displayed quantity is already the
# first derivative of cumulative block counters (MiB/s), so adapting to d(rate)/dt
# makes the filter react to the second derivative of cumulative I/O. Quiet signals
# stay smooth; sharp changes raise the cutoff and propagate quickly.
MIN_CUTOFF_HZ = 0.18
DERIVATIVE_CUTOFF_HZ = 1.0
RATE_BETA = 0.065
BUSY_BETA = 0.025
def root_block_device() -> str:
    source = subprocess.check_output(["findmnt", "-no", "SOURCE", "/"], text=True).strip()
    if not source.startswith("/dev/"):
        raise RuntimeError(f"root filesystem is not backed by a block device: {source}")

    name = Path(source).name
    sys_block = Path("/sys/class/block") / name
    if not sys_block.exists():
        raise RuntimeError(f"block device is missing from sysfs: {name}")

    # Whole-device statistics include all activity on the root partition. For
    # nvme0n1p2, for example, the resolved sysfs parent is nvme0n1.
    if (sys_block / "partition").exists():
        name = sys_block.resolve().parent.name
    return name


def stats(device: str) -> tuple[int, int, int, int, int]:
    fields = (Path("/sys/class/block") / device / "stat").read_text().split()
    if len(fields) < 10:
        raise RuntimeError(f"unexpected /sys/class/block/{device}/stat format")
    return (
        int(fields[0]),  # completed reads
        int(fields[2]),  # sectors read
        int(fields[4]),  # completed writes
        int(fields[6]),  # sectors written
        int(fields[9]),  # milliseconds spent doing I/O
    )



def lowpass_alpha(cutoff_hz: float, elapsed: float) -> float:
    """Low-pass coefficient for a physical cutoff frequency and sample gap."""
    tau = 1.0 / (2.0 * math.pi * cutoff_hz)
    return 1.0 / (1.0 + tau / elapsed)


class OneEuro:
    """Derivative-adaptive low-pass filter with low lag on sharp transitions."""

    def __init__(self, beta: float):
        self.beta = beta
        self.value: float | None = None
        self.raw: float | None = None
        self.derivative = 0.0

    def update(self, sample: float, elapsed: float) -> tuple[float, float]:
        if self.value is None or self.raw is None:
            self.value = sample
            self.raw = sample
            return sample, 0.0

        raw_derivative = (sample - self.raw) / elapsed
        derivative_alpha = lowpass_alpha(DERIVATIVE_CUTOFF_HZ, elapsed)
        self.derivative += derivative_alpha * (raw_derivative - self.derivative)

        cutoff = MIN_CUTOFF_HZ + self.beta * abs(self.derivative)
        value_alpha = lowpass_alpha(cutoff, elapsed)
        self.value += value_alpha * (sample - self.value)
        self.raw = sample
        return self.value, self.derivative



def process_tree(pid):
    if not pid:
        return {}, 0
    root = psutil.Process(pid)
    ticks, rss = {}, 0
    for proc in [root, *root.children(recursive=True)]:
        try:
            with proc.oneshot():
                cpu = proc.cpu_times()
                ticks[(proc.pid, proc.create_time())] = cpu.user + cpu.system
                rss += proc.memory_info().rss
        except (psutil.NoSuchProcess, psutil.AccessDenied):
            continue
    return ticks, rss


def backlight(path):
    device = Path(path) if (Path(path) / "brightness").exists() else next(Path(path).glob("*"))
    return [int((device / key).read_text()) for key in ("brightness", "max_brightness")]


def main():
    device = root_block_device()
    filters = [OneEuro(beta) for beta in (RATE_BETA, RATE_BETA, RATE_BETA, RATE_BETA, BUSY_BETA)]
    previous, last = stats(device), time.monotonic()
    gpu = next(Path('/sys/class/drm').glob('card*/gt_act_freq_mhz'), None)
    last_idle = None
    pid, prior = 0, {}
    psutil.cpu_percent(percpu=True)
    while True:
        if select.select([sys.stdin], [], [], max(0, 1 - (time.monotonic() - last)))[0]:
            line = sys.stdin.readline()
            if not line:
                return
            pid = int(line)
            prior = {}
            continue
        now = time.monotonic()
        elapsed = now - last
        current = stats(device)
        reads, sectors_in, writes, sectors_out, busy = [
            max(0, a - b) / elapsed for a, b in zip(current, previous)
        ]
        rates = [sectors_in * SECTOR_BYTES / 2**20, sectors_out * SECTOR_BYTES / 2**20,
                 reads / 1000, writes / 1000, min(100, busy / 10)]
        previous, last = current, now
        filtered = [round(f.update(rate, elapsed)[0], 3) for f, rate in zip(filters, rates)]
        core = psutil.cpu_percent(percpu=True)
        mem = psutil.virtual_memory()
        disk = psutil.disk_usage("/")
        out = dict(device=device, io=filtered, cores=core, cpu=round(sum(core) / len(core)),
                   memory=[mem.total - mem.available, mem.total], disk=[disk.free, disk.total], pid=pid)
        if gpu:
            try:
                idle = int((gpu.parent / "gt/gt0/rc6_residency_ms").read_text())
                if last_idle is not None and idle >= last_idle:
                    # RC6 measures deep idle residency, not engine utilisation.
                    out["gpu"] = dict(mhz=int(gpu.read_text()),
                                      maximum=int((gpu.parent / "gt_max_freq_mhz").read_text()),
                                      awake=max(0, 1 - (idle - last_idle) / (elapsed * 1000)))
                last_idle = idle
            except (OSError, ValueError):
                last_idle = None
        for name, path in (("light", "/sys/class/backlight"), ("keys", "/sys/class/leds/platform::kbd_backlight")):
            try:
                out[name] = backlight(path)
            except (OSError, StopIteration, ValueError) as exc:
                out[name + "Error"] = str(exc) or "Device missing"
        try:
            ticks, rss = process_tree(pid)
            delta = sum(max(0, t - prior.get(k, t)) for k, t in ticks.items())
            out.update(rss=rss, load=round(100 * delta / elapsed / len(core), 1) if prior else None)
            prior = ticks
        except (psutil.NoSuchProcess, psutil.AccessDenied) as exc:
            out["processError"] = str(exc)
        print(json.dumps(out), flush=True)


if __name__ == "__main__":
    main()
