import json
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path


def snapshots(directory, days):
    files = sorted(directory.glob("snap_*.json"))
    if not files:
        return None, None
    latest = json.loads(files[-1].read_bytes())
    if len(files) == 1:
        return None, latest
    target = datetime.fromisoformat(latest["taken_at"]).astimezone(timezone.utc) - timedelta(days=days)
    cutoff = target.strftime("snap_%Y%m%d_%H%M%S.json")
    baseline = next((p for p in files[:-1] if p.name >= cutoff), files[-2])
    return json.loads(baseline.read_bytes()), latest


def report(directory, days, largest):
    rows = []
    periods = []
    sources = [snapshots(directory, days), snapshots(directory / "tmp", days)]
    use_tmp = sources[1][1] and (largest or sources[1][0]) and (
        not sources[0][1] or sources[1][1]["taken_at"] >= sources[0][1]["taken_at"]
    )
    for index, (old, new) in enumerate(sources):
        if not new or (index and not use_tmp) or (not largest and not old):
            continue

        def stamp(snapshot):
            return datetime.fromisoformat(snapshot["taken_at"]).astimezone().strftime("%b %d %H:%M")

        period = (stamp(old) + " → " if not largest else "") + stamp(new)
        periods.append(new["root"] + "  " + period)
        for path, size in new["dirs"].items():
            if path in ("/", "/home", str(Path.home())) or size <= 0:
                continue
            if not index and use_tmp and (path == "/tmp" or path.startswith("/tmp/")):
                continue
            amount = size if largest else size - old["dirs"].get(path, 0)
            if amount >= 1048576:
                rows.append(dict(name=path, size=size, amount=amount, period=period))
    rows.sort(key=lambda row: row["amount"], reverse=True)
    return dict(rows=rows[:300], periods=periods)


if __name__ == "__main__":
    data = Path.home() / ".local/state/dwatch"
    print(json.dumps(report(data, int(sys.argv[1]), sys.argv[2] == "largest")))
