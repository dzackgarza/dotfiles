import importlib.util
import json
import sqlite3
import subprocess
import sys
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "stow/quickshell/.config/quickshell/scripts/phone_media.py"
spec = importlib.util.spec_from_file_location("phone_media", SCRIPT)
media = importlib.util.module_from_spec(spec)
spec.loader.exec_module(media)


def test_relay_filters_cached_playing_and_unrelated_widget_state():
    track = dict(available=True, playing=True, title="Example", app="Player",
                 duration=300, position=14, actions=["private"])
    packet = dict(available=True, connected=False, data=dict(m=track, modes="private"))
    assert media.from_relay(packet) is None
    packet["connected"] = True
    live = media.from_relay(packet)
    assert live["title"] == "Example" and live["playing"] and live["position"] == 14
    assert "private" not in json.dumps(live)
    track.update(playing=False)
    assert media.from_relay(packet)["playing"] is False
    track.update(available=False)
    assert media.from_relay(packet) is None


def test_phone_query_only_returns_latest_metadata_without_playback_claim(tmp_path, monkeypatch):
    monkeypatch.setenv("HOME", str(tmp_path))
    path = tmp_path / ".local/share/ytmusic-mirror/live_plays.db"
    path.parent.mkdir(parents=True)
    with sqlite3.connect(path) as db:
        db.execute("create table playback_events (id integer primary key, ts, title, artist, album, app, position, duration, playing)")
        for index, title in enumerate(["Previous", "Last"]):
            db.execute("insert into playback_events values (?,?,?,?,?,?,?,?,?)",
                       (index, 100, title, "Artist", "Album", "Player", 45, 60, 1))
    before = path.read_bytes()
    result = json.loads(subprocess.check_output([sys.executable, "-c", media.LATEST]))
    assert result["title"] == "Last" and "playing" not in result
    assert path.read_bytes() == before
