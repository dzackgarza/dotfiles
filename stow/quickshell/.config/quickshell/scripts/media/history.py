"""Read only the Android history and phone sessions on Coordinator's rack."""
import json
from pathlib import Path
import sqlite3
from contextlib import closing

MIRROR = Path.home() / ".local/share/ytmusic-mirror"


def read_sessions(db):
    sessions = db.execute("""
        SELECT started_ts AS ts, title, artist, album, duration
        FROM play_sessions WHERE title != '' ORDER BY id DESC LIMIT 16
    """)
    return list(map(dict, sessions))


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
    return rows


def snapshot(path, reader):
    with closing(sqlite3.connect(path.as_uri() + "?mode=ro", uri=True, timeout=2)) as db:
        db.row_factory = sqlite3.Row
        return reader(db)


if __name__ == "__main__":
    recent = {}
    for name, filename, reader in [("history", "ytmusic.db", read_history),
                                   ("sessions", "live_plays.db", read_sessions)]:
        try:
            recent[name] = snapshot(MIRROR / filename, reader)
        except sqlite3.Error:
            continue
    print(json.dumps(recent))
