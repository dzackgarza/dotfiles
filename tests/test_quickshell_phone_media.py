import importlib.util
import json
import os
import sqlite3
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "stow/quickshell/.config/quickshell/scripts/phone_media.py"
spec = importlib.util.spec_from_file_location("phone_media", SCRIPT)
media = importlib.util.module_from_spec(spec)
spec.loader.exec_module(media)


def make_log(path, ts, event):
    with sqlite3.connect(path) as db:
        db.execute("CREATE TABLE playback_events (id INTEGER PRIMARY KEY, ts, event, playing, title, artist, album, app, position, duration, speed, actions_json)")
        db.execute("CREATE TABLE play_sessions (id INTEGER PRIMARY KEY, started_ts, title, artist, album, duration)")
        db.execute("INSERT INTO playback_events VALUES (1, ?, ?, ?, 'Song', 'Artist', '', 'Player', 30, 80, 1, 'private')",
                   (ts, event, event != "pause"))
        db.execute("INSERT INTO play_sessions VALUES (1, 10, 'Song', 'Artist', '', 80)")


def test_android_plays_keep_repeats_and_exclude_web_only(tmp_path):
    path = tmp_path / "ytmusic.db"
    with sqlite3.connect(path) as db:
        db.execute("CREATE TABLE plays (at_us, title, artist, album, duration, devices)")
        for i, device in enumerate(["Android", "Web, Android", "Web"]):
            db.execute("INSERT INTO plays VALUES (?, 'Track', 'Artist', '', '3:29', ?)",
                       ((i + 1) * 1000000, device))
    before = path.read_bytes()
    rows = media.snapshot(path, media.read_history)["history"]
    assert [(r["ts"], r["duration"]) for r in rows] == [(2, 209), (1, 209)]
    assert all("playing" not in r for r in rows)
    assert path.read_bytes() == before


def test_open_reader_sees_pause_and_atomic_replacement_without_widget(tmp_path, monkeypatch, capsys):
    monkeypatch.setattr(media, "MIRROR", tmp_path)
    path = tmp_path / "live_plays.db"
    make_log(path, 10, "play")
    steps = iter(["pause", "unchanged", "replace", "close"])

    def wait(*args):
        step = next(steps)
        if step == "pause":
            with sqlite3.connect(path) as db:
                db.execute("UPDATE playback_events SET event='pause', playing=0, ts=20, id=2")
            stat = path.stat()
            os.utime(path, ns=(stat.st_atime_ns, stat.st_mtime_ns + 1000000))
        if step == "replace":
            copy = tmp_path / "replacement"
            make_log(copy, 30, "resume")
            copy.replace(path)
        return ([1] if step == "close" else [], [], [])

    monkeypatch.setattr(media.select, "select", wait)
    media.watch("oma")
    output = capsys.readouterr().out
    assert "private" not in output
    rows = [json.loads(line)["event"] for line in output.splitlines()]
    assert [(r["event"], r["playing"]) for r in rows] == [("play", 1), ("pause", 0), ("resume", 1)]
