#!/usr/bin/env python3
"""Waybar custom module: provider active 5h/7d usage windows.

Usage: llm-usage.py <provider-slug>
       llm-usage.py --watch claude
       llm-usage.py --open <provider-slug>
Consumes the usage-limits `--json` contract and emits a Waybar JSON line per update.
`--open` opens the usage page of each account whose saved reset applies now.
"""
import json
import os
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urljoin, urlsplit

USAGE_LIMITS = "/home/dzack/gitclones/usage-limits/.venv/bin/usage-limits"
USAGE_BOARD = Path.home() / ".local/share/widget-board/data/nw-releases/usage/package.json"
CLAUDE_FEEDS = ("claude", "claude-console", "claude-duet")

GREEN, YELLOW, RED, DIM = "#aad94c", "#ffb454", "#f07178", "#3e4b59"
REGULAR_ICON, SPARK_ICON, RESET_ICON = "", "⚡", "↺"

STATE_DIR = Path(os.environ.get("XDG_CACHE_HOME", os.path.expanduser("~/.cache"))) / "waybar-llm-usage"
TOUCH_COOLDOWN = 4.5 * 3600
TOUCH_TIMEOUT = "45"
TOUCH_CMDS = {
    "claude": ["claude", "-p", "Reply with exactly: Ok"],
    "codex": ["codex", "exec", "--skip-git-repo-check", "-s", "read-only", "Reply with exactly: Ok"],
}


def sev(pct):
    return RED if pct >= 100 else YELLOW if pct >= 80 else GREEN


def countdown(reset_at, now=None):
    """Reset timestamp -> compact remaining time; minutes when <= 1h, else tenths of an hour."""
    dt = datetime.fromisoformat(reset_at.replace("Z", "+00:00"))
    current = now or datetime.now(timezone.utc)
    seconds = max(0, (dt - current).total_seconds())
    if seconds <= 3600:
        return f"{round(seconds / 60)}m"
    return f"{seconds / 3600:.1f}h"


def _window_label(row):
    return row["identifier"].rsplit("(", 1)[-1].rstrip(")")


def _is_spark(row):
    return "spark" in row["identifier"].lower()


def _line_for_row(label: str, row: dict | None) -> str:
    if row is None:
        return f"  {label:>7}:  n/a  resets n/a"
    return f"  {label:>7}: {row['pct_used']:>3}%  resets {row['time_until_reset'] or 'n/a'}"


def _active_snapshots(slug: str, providers: list[dict]) -> list[dict]:
    snapshots = [
        snapshot
        for snapshot in providers
        if snapshot["provider"] == slug and snapshot["status"] == "ok" and snapshot["rows"]
    ]
    return sorted(snapshots, key=lambda snapshot: snapshot.get("account") or snapshot["display_name"])


def _relevant_rows(slug: str, snap: dict) -> list[dict]:
    rows = snap["rows"]
    if slug == "claude":
        return [r for r in rows if not r["identifier"].startswith("Claude (API Spend")]
    return rows


def _compact_item(icon: str, icon_color: str, rows: list[dict]) -> tuple[str, int]:
    prefix = f"<span color='{icon_color}'>{icon}</span>" if icon else ""
    if not rows:
        return f"{prefix}<span color='{DIM}'>n/a</span>", 0

    blocked = [r for r in rows if r["is_exhausted"]]

    if blocked:
        nearest_reset = min(blocked, key=lambda r: r["reset_at"])
        body = f"<span color='{RED}'>{countdown(nearest_reset['reset_at'])}</span>"
        worst = 100
    else:
        parts = []
        worst = 0
        for i, r in enumerate(rows):
            pct = r["pct_used"]
            if i == 0:
                parts.append(f"<span color='{sev(pct)}'>{pct}</span>")
            else:
                parts.append(f"<span color='{sev(pct)}' size='smaller'>{pct}</span>")
            worst = max(worst, pct)
        body = f"<span color='{DIM}'>/</span>".join(parts)

    return f"{prefix}{body}", worst


def _snapshot_payload(slug: str, snap: dict) -> tuple[str, str, int]:
    rows = _relevant_rows(slug, snap)
    main_rows = [r for r in rows if not _is_spark(r) and r["model"] is None]
    spark_rows = [r for r in rows if _is_spark(r)]
    models = sorted({r["model"] for r in rows if r["model"] is not None})

    rendered_items = [_compact_item(REGULAR_ICON, DIM, main_rows)]
    if spark_rows:
        rendered_items.append(_compact_item(SPARK_ICON, YELLOW, spark_rows))
    worst = max(item[1] for item in rendered_items)
    text_items = [item[0] for item in rendered_items]

    resets = snap.get("saved_resets")
    if resets is not None and resets["available_count"] > 0:
        color = GREEN if resets["applicable_now_count"] > 0 else DIM
        text_items.append(f"<span color='{color}'>{RESET_ICON}{resets['available_count']}</span>")
    text = f"<span color='{DIM}'> </span>".join(text_items)
    for model in models:
        model_rows = [r for r in rows if r["model"] == model]
        model_text, _ = _compact_item("", DIM, model_rows)
        text += f"<span color='{DIM}'> | </span>{model_text}"

    lines = [f"{snap['display_name']} - {snap.get('account') or '?'}"]
    for r in rows:
        lines.append(f"  {r['identifier']:>15}: {r['pct_used']:>3}%  resets {r['time_until_reset'] or 'n/a'}")
    if resets is not None:
        lines.append(f"  Saved resets: {resets['available_count']}")
    tip = "\n".join(lines)
    return text, tip, worst


def _dollars(amount: float) -> str:
    return f"<span color='{GREEN if amount > 0 else RED}'>${round(amount)}</span>"


def _console_balance(data: dict) -> tuple[str | None, str] | None:
    consoles = [p for p in data["providers"] if p["provider"] == "claude-console"]
    if not consoles:
        return None
    snap = consoles[0]
    if snap["status"] != "ok":
        return None, f"Claude Console: {snap['errors'][0]['message']}"
    balance = snap["metadata"]["balance"]
    tooltip = (snap["rows"][0]["identifier"] if snap["rows"]
               else f"Claude Console credits: ${balance:.2f} left")
    return _dollars(balance), tooltip



def _duet_summary(data: dict) -> tuple[str | None, str] | None:
    duets = [p for p in data["providers"] if p["provider"] == "claude-duet"]
    if not duets:
        return None
    snap = duets[0]
    if snap["status"] != "ok":
        return None, f"Claude Duet: {snap['errors'][0]['message']}"
    rows = snap["rows"]
    if not rows:
        return None
    lines = ["Claude Duet"]
    for r in rows:
        lines.append(f"  {r['identifier']}: {r['pct_used']:>3}%  resets {r['time_until_reset'] or 'n/a'}")
    return _dollars(snap["metadata"]["balance"]), "\n".join(lines)


def render_waybar_payload(slug: str, data: dict) -> dict:
    snapshots = _active_snapshots(slug, data["providers"])
    if not snapshots and slug != "claude":
        return {"text": "-", "tooltip": f"{slug}: no active account", "class": "critical"}

    rendered = [_snapshot_payload(slug, snapshot) for snapshot in snapshots]
    if not rendered:
        failed = next((p for p in data["providers"] if p["provider"] == slug), {})
        label = "429" if failed.get("status") == "rate_limited" else "err"
        reason = "; ".join(e["message"] for e in failed.get("errors", []))
        rendered.append((label, f"Claude Code: {reason or 'no usage data'}", 100))
    worst = max(row[2] for row in rendered)
    cls = "critical" if worst >= 100 else "warning" if worst >= 80 else ""
    text = f"<span color='{DIM}'> | </span>".join(row[0] for row in rendered)
    tooltip = "\n\n".join(row[1] for row in rendered)
    console = _console_balance(data) if slug == "claude" else None
    if console is not None:
        if console[0] is not None:
            text += f"<span color='{DIM}'> | </span>{console[0]}"
        tooltip += f"\n\n{console[1]}"
    duet = _duet_summary(data) if slug == "claude" else None
    if duet is not None:
        if duet[0] is not None:
            text += f"<span color='{DIM}'> | </span>{duet[0]}"
        tooltip += f"\n\n{duet[1]}"
    return {"text": text, "tooltip": tooltip, "class": cls}


def _fresh_window_ready(slug: str, data: dict) -> bool:
    """A main window is open, not exhausted, and at 0% -- i.e. just reset/untouched."""
    for snap in _active_snapshots(slug, data["providers"]):
        for r in _relevant_rows(slug, snap):
            if not _is_spark(r) and not r["is_exhausted"] and r["pct_used"] == 0:
                return True
    return False


def maybe_touch_fresh_window(slug: str, data: dict, now=None) -> None:
    """On a freshly reset window, notify and fire a trivial model call to start the timer."""
    cmd = TOUCH_CMDS.get(slug)
    if cmd is None or not _fresh_window_ready(slug, data):
        return


    STATE_DIR.mkdir(parents=True, exist_ok=True)
    marker = STATE_DIR / f"{slug}.touched"
    current = now if now is not None else time.time()
    try:
        if current - marker.stat().st_mtime < TOUCH_COOLDOWN:
            return
    except FileNotFoundError:
        pass
    marker.touch()

    subprocess.Popen(["notify-send", "LLM window reset", f"Touching {slug} to start the 5h timer"])
    subprocess.Popen(
        ["timeout", TOUCH_TIMEOUT, *cmd],
        stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


def applicable_usage_urls(slug: str, data: dict) -> list[str]:
    """Usage pages of accounts holding a saved reset that would restore a window now."""
    urls = []
    for snap in _active_snapshots(slug, data["providers"]):
        resets = snap.get("saved_resets")
        if resets is not None and resets["applicable_now_count"] > 0 and resets["usage_url"] not in urls:
            urls.append(resets["usage_url"])
    return urls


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
    data = {"providers": providers}
    if reused:
        when = datetime.fromisoformat(cached["captured_at"]).astimezone()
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
            [USAGE_LIMITS, "--json", "-p", slug],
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
    # Waybar reconnects after displaying the saved reading.
    yield claude_reading(None, rack_usage())


def main():
    slug = sys.argv[-1]
    try:
        for data in usage_updates(slug):
            if sys.argv[1] == "--open":
                for url in applicable_usage_urls(slug, data):
                    subprocess.Popen(["xdg-open", url], start_new_session=True)
                return
            payload = render_waybar_payload(slug, data)
            if "cache_note" in data:
                payload["text"] = "~" + payload["text"]
                payload["tooltip"] = data["cache_note"] + "\n\n" + payload["tooltip"]
            else:
                maybe_touch_fresh_window(slug, data)
            print(json.dumps(payload), flush=True)
            if sys.argv[1] != "--watch":
                return
    except (OSError, subprocess.SubprocessError, ValueError) as exc:
        if sys.argv[1] == "--open":
            raise
        detail = "Rack usage unavailable" if slug == "claude" else str(exc)
        if slug != "claude" and isinstance(exc, subprocess.CalledProcessError):
            detail = exc.stderr.strip()
        print(json.dumps({"text": "err", "tooltip": detail, "class": "critical"}))


if __name__ == "__main__":
    main()
