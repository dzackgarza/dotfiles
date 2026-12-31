"""Share the live board feed, partial rack recovery and local provider snapshots."""
import json
import os
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urljoin, urlsplit

USAGE_LIMITS = ("uvx", "--from", "git+https://github.com/dzackgarza/usage-limits", "usage-limits")
USAGE_BOARD = Path.home() / ".local/share/widget-board/data/nw-releases/usage/package.json"
CLAUDE_FEEDS = ("claude", "claude-console", "claude-duet")


def _active_snapshots(slug: str, providers: list[dict]) -> list[dict]:
    snapshots = [
        snapshot
        for snapshot in providers
        if snapshot["provider"] == slug and snapshot["status"] == "ok" and snapshot["rows"]
    ]
    return sorted(snapshots, key=lambda snapshot: snapshot.get("account") or snapshot["display_name"])



def rack_usage():
    """Read rack's hourly snapshot over SFTP even when the board socket is down."""
    with os.fdopen(os.memfd_create("rack-usage"), "w+b") as stream:
        subprocess.run(
            ["scp", "-q", "-oBatchMode=yes", "-oClearAllForwardings=yes",
             "-oConnectTimeout=5", "rack:.local/share/coordinator-nw/usage.json", "/dev/stdout"],
            stdout=stream, stderr=subprocess.PIPE, timeout=15, check=True, text=True,
        )
        stream.seek(0)
        return json.load(stream)


def claude_reading(live, cached):
    """Keep successful live readings and identify every value supplied by rack."""
    providers = list(live["providers"]) if live else []
    reused = []
    for slug in CLAUDE_FEEDS:
        if _active_snapshots(slug, providers):
            continue
        saved = _active_snapshots(slug, cached["providers"])
        if saved:
            providers = [p for p in providers if p["provider"] != slug] + saved
            reused.append(slug)
    data = {"providers": providers, "captured_at": (live or cached)["captured_at"]}
    if reused:
        when = datetime.fromisoformat(cached["captured_at"]).astimezone()
        data["cached_providers"] = reused
        data["cache_note"] = f"Rack cache ({when:%Y-%m-%d %H:%M %Z}): {', '.join(reused)}"
    return data


def board_usage():
    """Share the board's subscription and redraw reset countdowns every minute."""
    from websockets.sync.client import connect

    page = urlsplit(json.loads(USAGE_BOARD.read_text())["main"])
    wire = urljoin(page._replace(scheme="wss").geturl(), "wire")
    with connect(wire, subprotocols=[page.fragment], open_timeout=5, close_timeout=1) as ws:
        data = None
        while True:
            try:
                event = json.loads(ws.recv(timeout=60 if data else 8))
            except TimeoutError:
                if not data:
                    raise
            else:
                if event.get("error"):
                    raise ConnectionError("Usage feed unavailable")
                live = event["data"].get("live")
                if not live:
                    continue
                if not live["ok"]:
                    raise ConnectionError("Usage collection failed")
                data = live["out"]
            # One five-minute collection interval plus its 60-second timeout.
            age = datetime.now(timezone.utc) - datetime.fromisoformat(data["captured_at"])
            if age.total_seconds() > 360:
                raise TimeoutError("Stale usage feed")
            yield data


def usage_updates(slug: str):
    if slug != "claude":
        out = subprocess.run(
            [*USAGE_LIMITS, "--json", "-p", slug],
            capture_output=True, text=True, timeout=90, check=True,
        )
        yield json.loads(out.stdout)
        return

    try:
        from websockets.exceptions import WebSocketException
    except ImportError:
        pass
    else:
        try:
            for live in board_usage():
                if all(_active_snapshots(name, live["providers"]) for name in CLAUDE_FEEDS):
                    yield live
                    continue
                try:
                    yield claude_reading(live, rack_usage())
                except (OSError, subprocess.SubprocessError, ValueError, KeyError):
                    yield live
        except (OSError, WebSocketException, ValueError, KeyError, ImportError) as exc:
            print(f"Usage board unavailable ({type(exc).__name__})", file=sys.stderr)
    # The shell reconnects after displaying the saved reading.
    yield claude_reading(None, rack_usage())


def start_window(slug, data):
    """Only run on an explicit opt-in, against a fresh main account reading."""
    commands = {
        "claude": ["claude", "-p", "Reply with exactly: Ok"],
        "codex": ["codex", "exec", "--skip-git-repo-check", "-s", "read-only", "Reply with exactly: Ok"],
    }
    if slug not in commands or data.get("cache_note"):
        return
    if not any(not row["is_exhausted"] and row["pct_used"] == 0
               and "spark" not in row["identifier"].lower()
               and not row["identifier"].startswith("Claude (API Spend")
               for account in _active_snapshots(slug, data["providers"]) for row in account["rows"]):
        return
    state = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "quickshell/usage"
    state.mkdir(parents=True, exist_ok=True)
    marker = state / f"{slug}.touched"
    if marker.exists() and time.time() - marker.stat().st_mtime < 4.5 * 3600:
        return
    marker.touch()
    subprocess.Popen(["notify-send", "LLM window reset", f"Starting the {slug} usage window"])
    subprocess.Popen(["timeout", "45", *commands[slug]], cwd=Path.home(),
                     stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def emit(data):
    # Never expose provider credentials or the board subscription token to QML.
    fields = ("display_name", "account", "provider", "status", "availability", "errors", "saved_resets", "rows")
    providers = []
    for item in data["providers"]:
        row = {key: item.get(key) for key in fields}
        row["cached"] = row["provider"] in data.get("cached_providers", [])
        metadata = item.get("metadata") or {}
        row["balance"] = metadata.get("balance", metadata.get("total_balance"))
        providers.append(row)
    print(json.dumps(dict(providers=providers, captured=data.get("captured_at"),
                          cache=data.get("cache_note", ""))), flush=True)


if __name__ == "__main__":
    slug = sys.argv[1]
    if slug == "others":
        collection = subprocess.run([*USAGE_LIMITS, "--json"], capture_output=True,
                                    timeout=90, check=True, text=True)
        emit(json.loads(collection.stdout))
    else:
        for snapshot in usage_updates(slug):
            emit(snapshot)
            if "--start-windows" in sys.argv:
                start_window(slug, snapshot)
