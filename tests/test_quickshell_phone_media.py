import importlib.util
import os
import shutil
import sqlite3
import subprocess
from pathlib import Path

SHELL = Path(__file__).resolve().parents[1] / "stow/quickshell/.config/quickshell"
SCRIPT = SHELL / "scripts/media/history.py"
spec = importlib.util.spec_from_file_location("phone_media", SCRIPT)
media = importlib.util.module_from_spec(spec)
spec.loader.exec_module(media)


def test_rack_sessions_only_contain_history(tmp_path):
    path = tmp_path / "live_plays.db"
    with sqlite3.connect(path) as db:
        db.execute("CREATE TABLE play_sessions (id INTEGER PRIMARY KEY, started_ts, title, artist, album, duration)")
        db.execute("INSERT INTO play_sessions VALUES (1, 10, 'Song', 'Artist', '', 80)")
    assert media.snapshot(path, media.read_sessions) == [
        dict(ts=10, title="Song", artist="Artist", album="", duration=80)
    ]


def test_android_plays_keep_repeats_and_exclude_web_only(tmp_path):
    path = tmp_path / "ytmusic.db"
    with sqlite3.connect(path) as db:
        db.execute("CREATE TABLE plays (at_us, title, artist, album, duration, devices)")
        for i, device in enumerate(["Android", "Web, Android", "Web"]):
            db.execute("INSERT INTO plays VALUES (?, 'Track', 'Artist', '', '3:29', ?)",
                       ((i + 1) * 1000000, device))
    before = path.read_bytes()
    rows = media.snapshot(path, media.read_history)
    assert [(r["ts"], r["duration"]) for r in rows] == [(2, 209), (1, 209)]
    assert all("playing" not in r for r in rows)
    assert path.read_bytes() == before


def test_media_session_controls_current_track_and_history(tmp_path):
    # The fixture replaces only the transport, never the player's state logic.
    services = tmp_path / "services"
    services.mkdir()
    for name in ("Time.qml", "PhoneMedia.qml"):
        shutil.copy(SHELL / "services" / name, services)
    (services / "ActivityReader.qml").write_text("""
import QtQuick
Item {
    property bool current: true
    signal snapshot(var data)
    function sample() {}
    function control(track, action, seconds) { console.log('CONTROL', track.title, action, seconds) }
}
""")
    shell = tmp_path / "shell.qml"
    shell.write_text("""
import Quickshell
import QtQuick
import "services"
ShellRoot {
    Timer {
        running: true
        interval: 100
        onTriggered: {
            const player = PhoneMedia
            const now = Date.now() / 1000
            function send(title, playing, age, position) {
                player.accept({available: true, playing, ts: now - age, title,
                               artist: "Group", "package": "fixture", canSeek: title === "First", position, duration: 150})
            }
            player.history = [{title: "Old", artist: "Group", ts: now - 300}]
            console.log("HISTORY", !player.trackTitle, player.isPlaying)
            send("Stale", true, 45, 30)
            console.log("EXPIRED", !player.trackTitle)
            send("First", true, 3, 144)
            player.togglePlaying()
            player.seekTo(170)
            player.previous()
            player.next()
            send("First", false, 2, 145)
            player.togglePlaying()
            console.log("PAUSE", player.trackTitle, player.status, player.recent.length)
            send("First", true, 1, 146)
            send("Second", true, 0, 147)
            player.seekTo(50) // Unsupported by the second track.
            send("Out of order", true, 4, 12)
            console.log("SWITCH", player.trackTitle, player.status, player.recorded, player.recent[0].title)
            player.history = [{title: "First", artist: "Group", ts: now - 149, duration: 150}]
            console.log("MERGE", player.recent.length, player.trackTitle)
            send("Shorter", true, -1, 150)
            console.log("CAPPED", player.trackTitle, player.recorded)
            send("", false, -2, 0)
            player.next()
            console.log("IDLE", player.status, player.recent[0].title)
            Qt.quit()
        }
    }
}
""")
    run = subprocess.run(["qs", "-p", shell], capture_output=True, text=True,
                         timeout=10, env={**os.environ, "QT_QPA_PLATFORM": "offscreen"})
    output = run.stdout + run.stderr
    assert run.returncode == 0, output
    assert [line.split("CONTROL ")[-1] for line in output.splitlines() if "CONTROL " in line] == [
        "First pause 0", "First seek 150", "First previous 0", "First next 0", "First play 0"
    ], output
    for expected in ("HISTORY true false", "EXPIRED true", "PAUSE First Paused 1",
                     "SWITCH Second Playing 0 First", "MERGE 1 Second",
                     "CAPPED Shorter 0", "IDLE No active media Shorter"):
        assert expected in output, output
