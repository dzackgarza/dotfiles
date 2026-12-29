# Phone media

Quickshell opens one authenticated WebSocket to Coordinator's existing
`nw-rack.dzackgarza.com` tunnel. The NW relay routes a viewer's
`{"id":"sample"}` request to the Oma device in the same private room.
The device publishes `media` with the Android values and a Unix timestamp.
For controls, the viewer sends a media command on the same socket. Oma
checks the timestamp, samples the current session and compares the player
package and title. It passes play, pause, previous, next and supported seeks
to the panel via `owl-send` and samples the result. Android players may
ignore unsupported commands. The room operates independently of the
phone's home layout, Pip and the laptop widget board.

OmaLauncher suspends `android.media` on hidden pages. The [Oma service](oma.mjs)
uses the launcher's `owl-check` request file to activate a blank, unassigned
[panel](caelestia-media.owl) off screen. The source samples Android's media
session and atomically replaces `/run/user/0/caelestia-media.json`. The media metadata goes through the tunnel. The offscreen preview stays on the device.
Sampling stops when the shell closes.

## Installed files

- On rack, [rack.mjs](rack.mjs) and [history.py](history.py) live in
  `~/coordinator/apps/nw/caelestia-media/`. Coordinator's `nw-relay.service`
  loads the backend. Every minute while a viewer is present, the history
  reader opens the local `live_plays.db` replica and `ytmusic.db` read-only.
  No remote command runs for either feed.
- On Oma, install the panel with
  `~/coordinator/scripts/oma-install --stdin caelestia-media.owl < caelestia-media.owl`.
  Leave it unassigned. Put [run](run) (mode 0700) and [oma.mjs](oma.mjs) in
  `~/.config/omalauncher/services/caelestia-media/`. Run
  `s6-svscanctl -a ~/.config/omalauncher/services` to discover a new service.
  Check it with `s6-svstat ~/.config/omalauncher/services/caelestia-media`.
- Quickshell loads the viewer on startup. Use
  `qs ipc call mpris getActive trackTitle` and
  `qs ipc call mpris getActive status` with Phone selected.

## Relay credentials

The dedicated NW room uses three independently generated 32-byte random
values encoded in lowercase hexadecimal. Keep these private. On rack the
standard NW key file `~/.local/share/coordinator-nw/keys/<room>` (mode 0600)
holds JSON fields `app` (`caelestia-media`), `view` and `device`.
The laptop's private `~/.envrc` exports `CAELESTIA_MEDIA_VIEW=<room>.<view>`.
Oma's exports `CAELESTIA_MEDIA_DEVICE=<room>.<device>`. Use one unquoted
`export NAME=value` line per host. The clients read just their own entry.
Restart the Oma service and reload Quickshell after rotating keys.
