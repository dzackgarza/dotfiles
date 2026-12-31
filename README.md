# Component Catalog

Config sources: GNU Stow packages in `dotfiles/stow/<app>/.config/<app>/`, symlinked to
`~/.config/<app>/` by `stow -d ~/gitclones/dotfiles/stow -t ~ <app>` (all: `cd ~/gitclones/dotfiles/stow && stow -t ~ */`).
Other sources: `dotfiles/bin/`.

## Authoring workstation

Run `just restore-authoring` from this checkout with Zettlr-Pandoc closed.
The [restore script](bin/restore-authoring) clones missing sibling
`pandoc-config` and `zettlr-pandoc` checkouts using GitHub SSH. It reuses
existing checkouts at their current revisions. It refuses to replace a
different `~/.pandoc` or `~/.pathrc`.

| Resource | Owner |
| --- | --- |
| Document search paths | [dotfiles .pathrc](.pathrc), linked at `~/.pathrc` |
| QuickTeX dictionary, snippets, completions, CSL style, templates and Lua filters | `pandoc-config`, linked at `~/.pandoc` |
| Bibliography | Zotero Better BibTeX publishes `~/.pandoc/bib/references.bib` |
| Neovim and the QuickTeX revision | [Neovim Stow package](stow/nvim/.config/nvim/) and its lazy.nvim lockfile |
| Profile references and desktop entry | `zettlr-pandoc` recipes `provision-authoring` and `install-desktop-launcher` |

Start with Git, GNU Stow, jq, just, Neovim, Node, Bun, uv and direnv.
Restore and authorize the private `~/.envrc` separately. The enabled Agent
API needs `ZETTLR_AGENT_API_TOKEN`. Install the shared Pandoc and TeX
launchers through `ai-review-ci/scripts/sage-docker --install-launchers`
with the shared Sage environment available. The desktop session uses
Hyprland and kitty. The restore runs Zettlr's preflight under direnv before
installing its desktop entry. It leaves existing filter choices and access
to Agent API skills under the user's control.

The workstation check uses prepared sibling checkouts and the installed
QuickTeX Git repository as the offline clone source. Run
`just test-file tests/workstation/test_restore_authoring.py`.

## Desktop session

Hyprland loads [hyprland.lua](stow/hypr/.config/hypr/hyprland.lua).
Use [startup.lua](stow/hypr/.config/hypr/confs/startup.lua) for session programs,
[keybinds.lua](stow/hypr/.config/hypr/confs/keybinds.lua) for shortcuts and
[windowrules.lua](stow/hypr/.config/hypr/confs/windowrules.lua) for application placement.
Hyprland special workspaces provide the Kitty terminal (`F12`) and btop in Alacritty
(`Mod+F12`).

Check the running session before classifying a component. A Stow link shows
where the configuration lives. A service can start on demand, and an application
bound to a key can be closed.

| Question | Live check |
| --- | --- |
| Which clients and bindings does Hyprland see? | `hyprctl clients`, `hyprctl binds` |
| Which daemon receives notifications? | `busctl --user status org.freedesktop.Notifications` |
| Which unit starts a service? | `systemctl --user status UNIT` for user units, `systemctl status UNIT` for system units |
| Which shell is running? | `systemctl --user status quickshell`, `qs ipc call desktop status` |
| Which panels can I open? | `qs ipc call drawers list`, `qs ipc show` |

### Open With starts a player without a window

If VLC or mpv works from a desktop terminal but has no window after **Open With**,
check the display that the player inherits from the portal. The chooser can
still appear because its GTK helper runs in a separate process.

```sh
unit=xdg-desktop-portal.service
systemctl --user show "$unit" -p MainPID -p DropInPaths -p ConditionResult
printf '%s\n' 'User service manager'
systemctl --user show-environment | grep -E '^(WAYLAND_DISPLAY|DISPLAY|XDG_CURRENT_DESKTOP)='
pid=$(systemctl --user show "$unit" -p MainPID --value)
if [ "$pid" -gt 0 ]; then
    printf '%s\n' 'Running portal'
    tr '\0' '\n' < "/proc/$pid/environ" | grep -E '^(WAYLAND_DISPLAY|DISPLAY|XDG_CURRENT_DESKTOP)='
fi
```

On Hyprland, [startup.lua](stow/hypr/.config/hypr/confs/startup.lua) exports the
display to D-Bus and systemd. An earlier portal keeps its old environment.
In the affected session, the GTK helper logged `cannot open display` and
recovered after login. The main portal still lacked both display variables.
The [startup conditions](stow/systemd/.config/systemd/user/xdg-desktop-portal.service.d/display.conf)
allow activation with either Wayland or X11. The [regression test](tests/test_desktop_portal.py)
covers each display alone, both together and neither.

If the manager lacks a display, check the graphical session export first.
If `MainPID` is zero, reopen the chooser after that export and check again.
If only the portal lacks a display, check `systemctl --user status "$unit"`
for running children and `busctl --user tree org.freedesktop.portal.Desktop`
for active sessions. Once those clients are idle, run
`systemctl --user restart "$unit"`. Reopen the same file through the original
chooser. Check for a visible player in `hyprctl clients` and active speaker
outputs in `wpctl status` during playback. Both players worked with the existing
file associations after a portal restart.

### Bar and widgets

- **Quickshell** runs the [Caelestia fork](stow/quickshell/.config/quickshell/shell.qml)
  under [quickshell.service](stow/systemd/.config/systemd/user/quickshell.service).
  Move to the top edge for the dashboard or the bottom edge for the launcher.
  Click a workspace on the left rail to focus it. Use the wheel to cycle.
  The focused window shows a click-through process-tree memory and CPU badge.
- **Dashboard** has the calendar, player and gauges. The GPU gauge shows Intel
  clock speed and the percentage of time outside RC6 deep idle. Click the
  battery for charge history and the LOESS and ARIMA forecast. Right-click
  the rail clock to switch between month and year. Scroll to change the date.
- **Media** controls laptop players and the phone's Android media session.
  Choose Phone in the Media player selector.
  Use the previous, play/pause and next buttons in Dashboard or Media.
  Drag the Media progress bar to seek when the Android player supports it.
  [PhoneMedia](stow/quickshell/.config/quickshell/services/PhoneMedia.qml)
  reads the Pixel's current Android media session over Coordinator's
  authenticated NW WebSocket tunnel. A playing laptop source has priority
  unless you choose Phone manually.
  [ActivityReader](stow/quickshell/.config/quickshell/services/ActivityReader.qml)
  requests a reading every 12 seconds, at the end of a track and when
  opening Media or Dashboard. If the publisher goes away or its
  reading reaches 28 seconds old, the shell clears the current track.
  Recent phone plays combines tracks heard during this shell session with
  rack's phone sessions and hourly Android history. See the
  [media setup](stow/quickshell/.config/quickshell/scripts/media/README.md).
- **Wi-Fi** has one indicator on the rail. Hover for the network name and
  signal strength. Click for available networks, VPNs and connection settings.
  The rail, lock screen and Controls share Quickshell's NetworkManager state.
  The network applet supplies the connection menu and password prompts.
- **Controls** in the top dropdown includes Wi-Fi, Bluetooth, power, screen
  and keyboard brightness, volume, microphone, lid handling, notifications
  and package status. Repos opens recent projects, plans and graphs.
- **Storage** on the rail shows free GiB and the percentage of usable
  space occupied on `/`. Hover for used, total and reserved space. Click
  the drive to open Performance or right-click for Storage.
- **Memory** on the rail shows free RAM, then free swap, then used swap,
  in GiB. Hover over either free reading for both free amounts and totals.
- **CPU and disk activity** show CPU usage, disk busy percentage and
  read (R) and write (W) rates. K, M and G mean KiB/s, MiB/s and GiB/s.
  Hover over the speedometer for exact rates and IOPS. Left-click it
  to see device I/O in Storage or right-click for processes.
- **Usage** shows quota used on [Performance's rings](stow/quickshell/.config/quickshell/widgets/ResourceRing.qml).
  The lower arc tracks the center reading. The upper arc tracks the second
  limit beside it. Hover for balances, exact reset times and account details.
  Click a dial marked ↗ for its usage page. Claude, Console and Duet use
  Coordinator's [laptop widget feed](https://github.com/dzackgarza/coordinator/tree/main/apps/nw/usage).
  A tilde marks readings from rack's hourly snapshot. Other dials can use
  the live widget feed while a local reading is missing.
  Right-click a rail provider for all accounts. Optional Auto-start
  sends one minimal Claude or Codex request on a fresh window with a 4.5-hour
  cooldown. It consumes quota and defaults to off.
- **Widget board** is the live background, three phone-shaped panels. The user
  unit `widget-board.service` runs a local copy of the [board](https://github.com/dzackgarza/coordinator/blob/main/apps/laptop-board/README.md).
  WebKit opens the pages through rack’s NW tunnel. The board reloads the
  current pages two seconds after a network change and retries failed
  loads on the next online manifest check. While the board runs,
  `widget-board-releases.timer` checks the private release manifests every
  minute. If rack is offline, the last manifests remain available locally.
  To install or update the laptop files from rack, run the following in Bash.

  ```bash
  (
    umask 077
    board="$HOME/.local/share/widget-board"
    mkdir -p "$board" &&
    rsync -rtR -e 'ssh -oBatchMode=yes -oClearAllForwardings=yes -oConnectTimeout=6' \
      rack:gitclones/coordinator/./apps/laptop-board/{board.py,layout.json,widget.py,README.md} \
      rack:gitclones/coordinator/./apps/nw/control/{desktop.py,network.sh} \
      'rack:gitclones/coordinator/./data/nw-releases/*/package.json' "$board/" &&
    systemctl --user daemon-reload &&
    systemctl --user restart widget-board
  )
  ```
- **User logs** use the system `logrotate` executable via `user-logrotate.timer`
  (every 15 minutes). AGS, Control Plane and OpenCode append-only logs rotate
  daily or above 25 MiB, with five compressed rotations and a 14-day maximum age
  for rotated logs. Enable with `systemctl --user enable --now user-logrotate.timer`.
  Completed Goose CLI logs use the standard user tmpfiles age policy.
  The configuration lives in the `systemd` Stow package.

#### Quickshell sources and setup

The base is [Caelestia Shell at 0d7804f](https://github.com/caelestia-dots/shell/tree/0d7804f67723107f4e78beca8229d2fbb82ce4a3),
the June 2025 QML implementation of the [demo](https://github.com/user-attachments/assets/0840f496-575c-4ca6-83a8-87bb01a85c5f).
The desktop uses its drawers, border, bar, dashboard, launcher, session
menu, media controls and notification server. The [shell tree](stow/quickshell/.config/quickshell)
contains local modifications dated 2026-12-28 for this laptop, Hyprland Lua
and Quickshell 0.3.2. See [GPLv3](stow/quickshell/.config/quickshell/LICENSE).
BatteryHistoryChart, BatteryHistory, DSparkline and WheelInput adapt
[Dux Shell](https://github.com/duxlabs-dev/dux-shell/tree/76e9e2cadc281058c001078680dc89eb7e633ccb)
and [dux-qml-common](https://github.com/duxlabs-dev/dux-qml-common/tree/1f9fdecad78cf85effc599bfa5c813eea7370dbf)
under their [shell](stow/quickshell/.config/quickshell/LICENSE.dux)
and [common](stow/quickshell/.config/quickshell/LICENSE.dux-common) MIT licenses.

The laptop uses Material Symbols Rounded, IBM Plex Sans and JetBrainsMono Nerd
Font. Local Arch packages for Cava, libqalculate and python-aubio live under
`~/.local/share/quickshell-port/usr`. Use the system Python version that
matches python-aubio. Phone media uses qt6-websockets. The collectors use psutil, websockets, dbus-python,
the usage-limits checkout, GitHub CLI, Pandoc and R with forecast.
The launcher uses the pinned Caelestia CLI palette library and awww.
Its `>calc`, `>scheme` and `>wallpaper` commands use the local tools.

After linking the quickshell and systemd Stow packages, run the following
from this repository in the Hyprland session.

```sh
export UV_PROJECT_ENVIRONMENT="$HOME/.local/share/quickshell-port/palette"
uv sync --frozen --directory stow/quickshell/.config/quickshell/scripts/palette
systemctl --user daemon-reload
busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig
systemctl --user enable --now quickshell.service
qs ipc call desktop status
```

Use `qs ipc call desktop open control` to open Controls directly. The other
page names are `dashboard`, `media`, `performance`, `usage`, `projects`,
`battery` and `notifications`. Use `qs ipc call desktop close` to dismiss it.

### Other session configurations

The [Sway configuration](stow/sway/.config/sway/config) and Sway-specific
utilities apply only to a Sway session.

## Disk history

Right-click the sidebar drive or choose **Storage** in the dashboard.
The ring shows current capacity. Hover over the chart for sampled usage.
Choose **24h** or **7d** for both the chart and directory comparisons.
The dates show actual sample coverage, which can be shorter than the selection.

**Folders** and **/tmp** show changes ranked by magnitude or the largest
directories. The chevron expands nested changes. Each parent already includes
its children. Click an existing directory to open it in the file manager.
**Devices** and **Processes** show live reads and writes from sysstat while
visible. The bars compare combined read and write rates.

For the underlying reports in a shell, use the following commands.

```sh
disk-watch diff --since 1w
disk-watch diff -d ~/.local/state/dwatch/tmp --since 1d
sar -F MOUNT --fs=/
```

[Silverbucket's dwatch](https://github.com/silverbucket/dwatch) runs as
`disk-watch` because Arch's `dwatch` is a different program. User timers scan
readable directories under `/` at 00:30 and 12:30 and `/tmp` every 15 minutes.
The scan records sizes to depth five under `/` and depth one under `/tmp`.
Snapshots expire after 35 days in `~/.local/state/dwatch`. Comparisons use
the oldest available snapshot until the requested interval is covered.

The system `sysstat-collect.timer` samples filesystem totals every ten minutes,
including space outside readable directories. The two drop-ins enable
`XDISK` when sysstat starts a new daily file at boot or during collection.
The laptop keeps seven days in `/var/log/sa`.

### Setup

Install Arch's `sysstat` and build the upstream Go binary. From the dotfiles
checkout, with the `systemd` and `dwatch` packages stowed, run the following.

```sh
src="$HOME/.local/opt/silverbucket/dwatch-1.3.4"
git clone --depth 1 --branch v1.3.4 https://github.com/silverbucket/dwatch.git "$src"
make -C "$src" build VERSION=1.3.4
install -Dm755 "$src/dwatch" ~/.local/bin/disk-watch
systemd-tmpfiles --user --create dwatch.conf
systemctl --user daemon-reload
systemctl --user enable --now dwatch.timer dwatch-tmp.timer
systemctl --user start --no-block dwatch.service dwatch-tmp.service

for unit in sysstat sysstat-collect; do
    sudo systemctl edit --stdin --drop-in=filesystem.conf "$unit.service" < "system/$unit.service.d/filesystem.conf"
done
sudo systemctl enable --now sysstat.service
sudo systemctl start sysstat-collect.service
```

## Laptop connector

The [connector drop-in](stow/systemd/.config/systemd/user/control-plane-chatgpt-connector.service.d/headless.conf)
runs the Node daemon under `control-plane-chatgpt-connector.service`.
It uses the laptop profile's OpenAI tunnel ID, `CONTROL_PLANE_API_KEY`
from `~/.envrc` and the existing Chromium service on port 9223.
The browser bridge listens on 8765 and the private chat UI on 8780.
This installation uses Node and the existing tunnel binary. It needs no
AppImage, unpacked Electron release or Rust build directory. Keep the
checkout's `node_modules` available to the headless snapshot.

The journal records when the tunnel connects and when the connection
changes. While the browser is off, the tab reaper reports the first
failure and any change in the error. A successful check records recovery.
After at least 65 seconds of uptime, check the current invocation with
`just test-file tests/laptop-chat-logging.test.mjs` in dotfiles.

The hourly sync requests 100 entries per page for the live and archived
lists. Interactive reads still request 20. A 429 ends the run and keeps
the last complete list. The next hourly run starts a fresh read.

On a fresh laptop, use the snapshot that reads the saved workstream
claims. The laptop checkout supplies the tunnel code and Node dependencies.
Apply the scheduled sync, page size and logging changes below.
The offline test exercises the installed reader with an in-memory replica.

```bash
set -euo pipefail
dest=~/.local/opt/chat-on-steroids/headless-80a5aad94
cd ~/Dropbox/repos/chat-on-steroids-bahamut
mkdir -p -m 700 "$dest"
git archive 80a5aad94 src package.json tsconfig.json interface scripts extension LICENSE | tar -x -C "$dest"
ln -s "$PWD/node_modules" "$dest/node_modules"
install -m 644 src/main/headless.ts "$dest/src/main/"
git diff --ignore-space-at-eol 253e7822b 52d7022cd -- src/main/browser-chat/{service,sync}.ts | git -C "$dest" apply -
git show 52d7022cd:scripts/chat-sync.ts > "$dest/scripts/chat-sync.ts"
git -C "$dest" apply "$HOME/gitclones/dotfiles/system/laptop-chat-sync.patch"
git -C "$dest" apply "$HOME/gitclones/dotfiles/system/laptop-chat-logging.patch"
(cd ~/gitclones/dotfiles && just test-file tests/laptop-chat-sync.test.mjs)
systemctl --user daemon-reload
systemctl --user restart control-plane-chatgpt-connector.service
```

## Launchers

- **Rofi** — App launcher and menu system.
  Config: `~/.config/rofi/`.
  - `Mod+D` -> rofi drun (GUI apps) via `~/.config/hypr/scripts/menu.sh`
  - `Mod+A` -> rofi PDF browser from Dropbox/Library via
    `dotfiles/bin/dmenu/dmenuAllPDFs.sh`
  - `Mod+F` -> search LibGen and Anna's Archive for PDFs in one rofi list, then
    add the selected PDF as a standalone attachment in the live Zotero library
    via `dotfiles/bin/dmenu/libgen-to-zotero.py`. Each entry is prefixed with
    its source (`[LibGen]`, `[Anna's]`, or both when the MD5 matches). LibGen
    entries download through a LibGen mirror; Anna's-only entries download
    through the free Anna's Archive partner servers via the pinned
    `annas-archive-cli` (`uvx`), which may wait up to 300 s on the countdown.
    When a download cannot be completed automatically (for example Anna's
    Archive demands browser verification, or no LibGen mirror resolves), the
    record page for that file opens in the browser so you can finish by hand.
    Zotero must be open. A progress dialog shows each stage. Success and failure
    appear in a dialog and a notification; details are logged in
    `~/.local/state/libgen-to-zotero.log`.
  - `Mod+Shift+D` -> emoji picker
  - `Mod+Shift+B` -> website launcher
- **Rofi scripts** in `dotfiles/bin/dmenu/` provide PDF browsing, file search and Zotero import.

## Kindle

- **`bin/kindle-send`** — Sends files to the Kindle over Amazon's Send to Kindle
  service (the `stkclient` package). `kindle-send login` runs a one-time Amazon
  sign-in; `kindle-send send FILE.pdf` delivers to every device named "Kindle"
  on the account, `--device NAME` picks another. Credentials:
  `~/.config/kindle-send/client.json`. Each send is logged to
  `~/.local/state/kindle-send/sends.log`.
- **Zotero → Kindle** — `Ctrl+Shift+K` on selected Zotero items, or "Send to
  Kindle" in the item context menu, sends each item's PDF with the item's title
  and first author. This is an [Actions & Tags](https://github.com/windingwind/zotero-actions-tags)
  script action whose source is `zotero/actions/send-to-kindle.js`. Install or
  update it in the running Zotero with
  `bin/zotero-action-install --name "Send to Kindle" --shortcut accel,shift,k zotero/actions/send-to-kindle.js`.

## Notifications

[Quickshell](stow/quickshell/.config/quickshell/services/Notifs.qml) owns
`org.freedesktop.Notifications`. The systemd Stow package also supplies the
[D-Bus activation file](stow/systemd/.local/share/dbus-1/services/org.freedesktop.Notifications.service).
An early notification at login starts the same Quickshell unit as Hyprland.
Check ownership with `busctl --user status org.freedesktop.Notifications`.
Click the bell at the bottom of the rail for Alerts. Right-click
it or run `qs ipc call desktop quiet` to toggle Do Not Disturb.
`qs ipc call desktop status` reports the quiet flag and notification count.

## Terminals

- **kitty** — Primary terminal emulator.
- **alacritty** — Used for btop scratchpad.

## Shell

- **Bash and sh** — `stow/bash/` owns the startup files in the home directory.
- **Git** — `stow/git/` owns `~/.gitconfig`, `~/.gitignore` and `~/.config/git/`.
- **Pylint, Flowmark and rsync** — `stow/pylint/`, `stow/flowmark/` and `stow/rsync/` own their home directory settings.
- **Quality control** — `stow/quality-control/` links to the shared Mypy, ESLint and Prettier settings in `~/ai-review-ci/tool-configs/`.
- **tmux** — `~/ai/dotfiles/tmux.conf` owns bindings and plugins. The stowed `~/.config/tmux/tmux.conf` loads the Tinty theme.

- **Zsh** — Login shell.
  [Interactive startup](zsh/zshrc.symlink) loads [Zsh modules](stow/zsh/.config/zsh/).
  Put interactive search paths in `paths.zsh`, shared document paths in `~/.pathrc`,
  and private variables in the local direnv file `~/.envrc`. Zinit plugins:
  - zsh-autosuggestions — Fish-like inline autosuggestions from history.
  - zsh-history-substring-search — History search by typing a prefix then up/down.
  - zsh-completions — Extra completion definitions.
  - zsh-syntax-highlighting — Command-line syntax coloring as you type.
  - fzf (junegunn/fzf) — `Ctrl+T` searches files.
  - zsh-z (agkozak/zsh-z) — Frecency-based directory jumping (`z` command).
  - fzf-z-jump (custom) — Interactive `z` directory jump with fzf preview.
- **Starship** — Prompt.
  Config: `~/.config/starship.toml`.
- **atuin** — `Ctrl+R` searches shell history with contextual filtering and sync.
- **zoxide** — Smarter `cd` with frecency ranking.
- **direnv** — Per-directory environment variable loading.
- **exa** — Modern `ls` replacement with icons and git status.
- **base16-shell** — Terminal color scheme framework (managed via tinty).
- **fzf** — Fuzzy finder used for history search, file search, directory jumping.
- **ripgrep** / **ag** — Code search tools used in shell and Neovim.
## Editor

- **Vim** — In Markdown, `<leader>p` pastes a Wayland clipboard image through `~/.vim/autoload/mdip.vim`.
- **Neovim** loads [init.lua](stow/nvim/.config/nvim/init.lua). The
  [lazy.nvim setup](stow/nvim/.config/nvim/lua/config/plugins.lua) loads the
  [plugin specifications](stow/nvim/.config/nvim/lua/plugins/).

## File Managers

- **dolphin** — GUI (KDE).
- **yazi** — Terminal (via kitty).
- **ranger** — Terminal.
  Config: `~/.config/ranger/`.

## Documents / PDFs

- **zotero** — Reference manager (workspace 10).
- **zathura**, **okular** — PDF viewers.

## Media

- **mpv** — Media player.

## Screenshots

- **Flameshot** — Print opens the capture interface to select, annotate, copy, or save.
  Binding: `~/.config/hypr/confs/keybinds.lua` (`flameshot gui`).

## Display

- **hyprsunset** — Blue light filter.
- **Hyprland** loads [monitor.lua](stow/hypr/.config/hypr/confs/monitor.lua) for display layout.

## Input

- **evremap** — The system unit `/etc/systemd/system/evremap.service` loads [evremap.toml](stow/hypr/.config/hypr/evremap.toml).

## Systemd User Services

- dropbox.service — [exec.conf](stow/systemd/.config/systemd/user/dropbox.service.d/exec.conf) starts `~/.dropbox-dist/dropboxd` under `graphical-session.target` after `quickshell.service` registers the tray watcher. [dropbox.desktop](stow/systemd/.local/share/applications/dropbox.desktop) starts this unit, [app-dropbox@autostart.service](stow/systemd/.config/systemd/user/app-dropbox@autostart.service) masks XDG autostart, and `dropbox-cli` queries the daemon.
- gitwatch@.service, jupyter-sagemath.service, network-monitor.service
- cache-cleanup.timer — weekly `bin/cache-cleanup`: npm, pnpm, yay, and uv caches,
  `cargo clean` on six Rust repos, `bin/dependency-tree-clean` on `~/Dropbox`, empties the trash.
  `dependency-tree-clean` trashes each `node_modules` directory and virtualenv that nothing
  launches from and marks the kept ones, and Python cache directories, ignored for Dropbox.
- paccache.timer (system) — weekly; `paccache.service.d/keep-one.conf` makes it `paccache -rk1`.

## Scripts (dotfiles/bin/)

### Document finders (`dmenu/`)

- `dmenuAllPDFs.sh` — Browse and open PDFs from Dropbox/Library via rofi.
- `dmenu_locate.sh` — File search via locate with rofi.

### Utility scripts (`launcher/`)

- `clean-history` — Remove duplicate/trivial entries from Zsh history.
- `cursor-clean` — Clear Cursor editor cache files.
- `llm-rofi` — Browse and select LLM prompt templates via rofi.
- `sysinfo` — Display comprehensive system diagnostics.
- `theme-switcher` — Preview and switch base16-shell themes.

### LLM integration (`llm-scripts/`)

- `askterm` — Convert natural language to shell commands via Groq API.
- `amplify-prompt` — Opens a dialog to expand a short prompt into detailed instructions.
- `llm-query` — Send a one-shot query to an LLM from the command line.
- `llm-repl` — REPL chat interface for Gemini/other LLMs with history.
- `bash-code-review.py` — Review shell scripts for errors and style issues.
- `python-code-review.py` — Review Python code for bugs and style via Groq.
- `math-reviewer` — Review mathematical thesis content via LLM.
- `doc-expander.py` — Expand compressed notes into full prose.

### Pandoc / Document conversion (`pandoc/`)

- `pandoc_paper_totex.sh` — Convert Markdown paper to LaTeX.
- `pandoc_totex_orpdf.sh` — Convert Markdown to LaTeX or PDF.
- `pandoc_tohtml.sh` — Convert Markdown to HTML.
- `pandoc_stripmacros.sh` — Strip LaTeX macro definitions from files.
- `pdfpreview.sh` — Open PDF preview in zathura.
- `vimpreview.sh` — Open HTML preview in qutebrowser.
- `tikz_to_svg.sh` — Convert TikZ diagrams to SVG.

### Note-taking (`notes/`)

- `newnote.sh` — Create a new dated note file.
- `newzet.sh` — Create a new Zettelkasten note.
- `inkscape-figures.sh` — Insert Inkscape figure into document.

### Media control (`mpv_scripts/`)

- `mpv_toggle.sh` — Play/pause mpv via socat.
- `mpv_ff.sh` / `mpv_rw.sh` — Seek forward/backward 3 seconds.
- `mpv_speedup.sh` / `mpv_slowdown.sh` — Increase/decrease playback speed.

### Window management (`window-management/`)

- `slurpshot` and `slurpshot2` capture screenshots with grim and slurp on Sway.
- `mic_muted.sh` shows the microphone mute status.

### Misc utilities (`misc_utils/`)

- `compresspdf` — Compress PDFs using Ghostscript.
- `calibre-convert.sh` / `convert-epub-to-pdf` — E-book format conversion.
- `diffwrap` — External diff tool wrapper for Git.
- `fixbluetooth.sh` — Restart Bluetooth service.
- `insblank.sh` — Insert blank pages into a PDF.
- `biblatex_check.py` — Check BibLaTeX entries for missing fields.
- `aurtab.py` — Tab-completion cache generator for `yay`/AUR packages.
- `unicode_strip` — Strip non-ASCII characters from text.
- `tewisay` — Cowsay-style speaking cow (compiled binary).
- `256color` / `colortest` — Display terminal color charts.

### Top-level scripts

- `clip` — Clipboard management utility.
- `combiner` — Merge paragraphs separated by blank lines.
- `cpu-info-print` — Print detailed CPU information.
- `dedup-fuzzy-history` — Deduplicate Zsh history using fuzzy matching.
- `dot-to-cytoscape` / `dot-to-vis` — Convert Graphviz DOT to Cytoscape/Vis.js JSON.
- `extract-singleline-history` — Extract single-line commands from Zsh history.
- `fast-cursor` — Toggle cursor speed settings.
- `fdd` — Fuzzy directory changer (like zoxide/fasd).
- `fetch-pandoc-mcp` — MCP server for URL-to-Markdown conversion via Pandoc.
- `find-all-latex-labels` / `find-project-labels` / `find-project-labels-py` — Extract
  LaTeX `\label`/`\cref` references.
- `fix-details` — Fix file metadata/details.
- `initNotes` — Initialize a Markdown paper directory with Makefile.
- `lock` / `unlock` — Recursively set files read-only / writable.
- `mathpix-convert` / `mathpix-snip` — Math OCR via Mathpix API.
- `md-pandoc` — Compile Markdown to PDF via Pandoc.
- `newpaper` — Scaffold a new academic paper directory.
- `open-with-nvim` — Open file in Neovim from external launcher.
- `qual-update` — Update qualification exam progress tracker.
- `remarkable-put` — Upload file to reMarkable tablet via rmapi.
- `sage-capability-assertions` — Verify SageMath capabilities.
- `script-launcher` — Rofi-based script launcher with descriptions.
- `smart-pandoc-debugger` — Diagnose Pandoc build errors in Markdown+LaTeX.
- `starship-style` — Switch between Starship prompt themes.
- `stt` / `stt-hold` — Real-time speech-to-text via Vosk with grammar correction.
- `sway-random-bg` — Set random wallpaper from a directory.
- `system-info` — Display system information snapshot.
- `toggle-osk` — Toggle on-screen keyboard (wvkbd).
- `unresolved-links` — Scan Obsidian vault for unresolved `[[wikilinks]]`.
- `update-max-upload` — Update max upload size for Waybar display.
- `watch-changes` — Watch directory for changes and run a command.
- `wkill` — Select a Sway window with slurp and close it with swaymsg.
