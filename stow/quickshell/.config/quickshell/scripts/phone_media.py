"""Watch Coordinator's playback log and Android listening history over SSH."""
import json
import os
from pathlib import Path
import select
import shlex
import sqlite3
import sys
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


def watch(host):
    files = {"live_plays.db": read_events}
    if host == "rack":
        files["ytmusic.db"] = read_history
    seen = {}
    while True:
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
        if select.select([sys.stdin], [], [], 2)[0]:
            return


def tunnel(host):
    target, endpoint = HOSTS[host]
    # Use the laptop's Cloudflare binary and existing host keys for Oma and rack.
    source = Path(__file__).read_text()
    os.execvp("ssh", ["ssh", "-T", "-oBatchMode=yes", "-oClearAllForwardings=yes",
                      "-oConnectTimeout=12", "-oServerAliveInterval=20", "-oServerAliveCountMax=2",
                      "-oProxyCommand=/usr/bin/cloudflared access ssh --hostname " + endpoint,
                      target, "python3 -u -c " + shlex.quote(source) + " --watch " + host])


if __name__ == "__main__":
    if sys.argv[1] == "--watch":
        watch(sys.argv[2])
    else:
        tunnel(sys.argv[1])
