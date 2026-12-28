"""Read Android media sessions on Oma and Coordinator history over SSH."""
import json
import os
from pathlib import Path
import select
import shlex
import sqlite3
import sys
import time
from contextlib import closing

MIRROR = Path.home() / ".local/share/ytmusic-mirror"
HOSTS = {
    "oma": ("oma@omalauncher-ssh.dzackgarza.com", "omalauncher-ssh.dzackgarza.com"),
    "rack": ("rack", "ssh-rack.dzackgarza.com"),
}


def read_events(db):
    event = db.execute("""
        SELECT id, ts, event, playing, title, artist, album, app, position, duration, speed
        FROM playback_events WHERE title != '' ORDER BY id DESC LIMIT 1
    """).fetchone()
    sessions = db.execute("""
        SELECT started_ts AS ts, title, artist, album, duration
        FROM play_sessions WHERE title != '' ORDER BY id DESC LIMIT 16
    """)
    return {"event": dict(event) if event else None, "sessions": list(map(dict, sessions))}


def read_history(db):
    # played_at is local to the server. Use the underlying UTC timestamps instead.
    plays = db.execute("""
        SELECT at_us / 1000000 AS ts, title, artist, album, duration
        FROM plays WHERE instr(',' || replace(devices, ' ', '') || ',', ',Android,') > 0
        ORDER BY at_us DESC LIMIT 16
    """)
    rows = []
    for record in plays:
        row = dict(record)
        parts = (row["duration"] or "").split(":")
        seconds = 0
        if all(part.isdecimal() for part in parts):
            for part in parts:
                seconds = seconds * 60 + int(part)
        row.update(duration=seconds, app="YouTube Music")
        rows.append(row)
    return {"history": rows}


def snapshot(path, reader):
    with closing(sqlite3.connect(path.as_uri() + "?mode=ro", uri=True, timeout=2)) as db:
        db.row_factory = sqlite3.Row
        return reader(db)


# The launcher's owl-check protocol activates android.media off screen.
# Only the listener's private JSON leaves Oma. Never use preview pixels or
# the last play in a database as evidence of a current session.
CHECK = Path.home() / ".config/omalauncher/widgets/.check/caelestia-media.owl.txt"
SESSION = Path("/run/user/0/caelestia-media.json")


def request_session():
    lines = CHECK.read_text().splitlines()
    if not lines or not lines[0].startswith("sha256 ") or "result ok" not in lines:
        raise ValueError("Check the installed Caelestia media panel")
    CHECK.with_suffix(".want").write_text(lines[0].split(" ", 1)[1] + "\n")


def read_session(after):
    with SESSION.open() as stream:
        timestamp = os.fstat(stream.fileno()).st_mtime
        if timestamp <= after:
            return None
        data = json.load(stream)
    if not isinstance(data.get("available"), bool):
        raise ValueError("Incomplete media session")
    return dict(data, ts=timestamp)


def watch(host):
    files = {"live_plays.db": read_events}
    if host == "rack":
        files["ytmusic.db"] = read_history
    seen = {}
    last_sample = time.time()
    requested = 0
    due = 0
    while True:
        if host == "oma":
            now = time.monotonic()
            if now >= due:
                requested = now
                due = now + 12
                try:
                    request_session()
                except (OSError, ValueError) as error:
                    print(json.dumps({"error": "android.media", "reason": str(error)}), flush=True)
            try:
                session = read_session(last_sample)
            except (OSError, ValueError):
                session = None
            if session:
                last_sample = session["ts"]
                print(json.dumps({"media": session}), flush=True)
                # Refresh just after the expected track boundary as well.
                if session.get("playing") and session.get("duration") and session.get("position") is not None:
                    left = (session["duration"] - session["position"]) / (session.get("speed") or 1)
                    if 0 < left < 12:
                        due = min(due, now + left + 0.5)
        for name, reader in files.items():
            path = MIRROR / name
            try:
                # Rack replaces the files atomically, so reopen on changes.
                stat = path.stat()
                version = stat.st_ino, stat.st_mtime_ns, stat.st_size
                if seen.get(name) == version:
                    continue
                data = snapshot(path, reader)
            except (OSError, sqlite3.Error) as error:
                if seen.get(name) != "error":
                    print(json.dumps({"error": name, "reason": type(error).__name__}), flush=True)
                seen[name] = "error"
                continue
            seen[name] = version
            print(json.dumps(data), flush=True)
        # Quickshell holds stdin open for the lifetime of the subscription.
        if select.select([sys.stdin], [], [], 1 if host == "oma" else 2)[0]:
            if not os.read(0, 4096):
                return
            # A dashboard opening requests a new sample over this same tunnel.
            due = requested + 2


def tunnel(host):
    target, endpoint = HOSTS[host]
    # Use the laptop's Cloudflare binary and existing host keys for Oma and rack.
    command = ["ssh", "-T", "-oBatchMode=yes", "-oClearAllForwardings=yes",
                      "-oConnectTimeout=12", "-oServerAliveInterval=20", "-oServerAliveCountMax=2",
                      "-oProxyCommand=/usr/bin/cloudflared access ssh --hostname " + endpoint,
                      target]
    if host == "oma" and sys.argv[1] == "install":
        with Path(__file__).with_name("caelestia-media.owl").open() as panel:
            os.dup2(panel.fileno(), 0)
        command.append("~/coordinator/scripts/oma-install --stdin caelestia-media.owl")
    else:
        source = Path(__file__).read_text()
        command.append("python3 -u -c " + shlex.quote(source) + " --watch " + host)
    os.execvp("ssh", command)


if __name__ == "__main__":
    if sys.argv[1] == "--watch":
        watch(sys.argv[2])
    else:
        tunnel("oma" if sys.argv[1] == "install" else sys.argv[1])
