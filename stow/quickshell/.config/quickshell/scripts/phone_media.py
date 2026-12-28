"""Read Oma's android.media stream or one timestamped event on the Pixel."""
import json
import subprocess
import sys
from pathlib import Path
from urllib.parse import urljoin, urlsplit

from websockets.exceptions import WebSocketException
from websockets.sync.client import connect

PIP = Path.home() / ".local/share/widget-board/data/nw-releases/pip/package.json"
FIELDS = ("app", "title", "artist", "album", "playing", "position", "duration")

# Coordinator's scripts/oma-ssh, with the Arch laptop's cloudflared path.
OMA = ["ssh", "-T", "-oBatchMode=yes", "-oClearAllForwardings=yes", "-oConnectTimeout=10",
       "-oProxyCommand=/usr/bin/cloudflared access ssh --hostname %h",
       "oma@omalauncher-ssh.dzackgarza.com", "python3 -"]
LATEST = """
import json, pathlib, sqlite3
path = pathlib.Path.home() / ".local/share/ytmusic-mirror/live_plays.db"
db = sqlite3.connect(path.as_uri() + "?mode=ro", uri=True, timeout=2)
db.row_factory = sqlite3.Row
event = db.execute('''
    SELECT ts, title, artist, album, app, position, duration
    FROM playback_events WHERE title != '' ORDER BY id DESC LIMIT 1
''').fetchone()
print(json.dumps(dict(event) if event else {}))
"""


def last_event():
    result = subprocess.run(OMA, input=LATEST, text=True, capture_output=True, timeout=18, check=True)
    return json.loads(result.stdout)


def from_relay(event):
    # The relay retains old data when the widget sleeps, including playing=true.
    if not event.get("connected"):
        return None
    media = event.get("data", {}).get("m") or {}
    if not media.get("available") or not media.get("title"):
        return None
    return {name: media.get(name) for name in FIELDS}


def watch():
    page = urlsplit(json.loads(PIP.read_text())["main"])
    wire = urljoin(page._replace(scheme="wss").geturl(), "wire")
    with connect(wire, subprotocols=[page.fragment], open_timeout=8, close_timeout=1) as ws:
        for message in ws:
            event = json.loads(message)
            if "data" in event:
                print(json.dumps(from_relay(event)), flush=True)


if __name__ == "__main__":
    try:
        if sys.argv[1:] == ["--last"]:
            print(json.dumps(last_event()))
        else:
            watch()
    except (WebSocketException, OSError, ValueError, KeyError, subprocess.SubprocessError) as exc:
        # Websocket exceptions can include private relay URLs.
        sys.exit(f"Oma media unavailable ({type(exc).__name__})")
