# Component Catalog

Config sources: GNU Stow packages in `dotfiles/stow/<app>/.config/<app>/`, symlinked to
`~/.config/<app>/` by `stow -d ~/gitclones/dotfiles/stow -t ~ <app>` (all: `cd ~/gitclones/dotfiles/stow && stow -t ~ */`).
Other sources: `dotfiles/bin/`.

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
| Which bar layout and stylesheet are selected? | `readlink -f ~/.config/waybar/{config,style.css}` |
| Which AGS instances are running? | `ags list` |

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

- **Waybar** uses [full-top](stow/waybar/.config/waybar/configs/full-top) and
  [full-top.css](stow/waybar/.config/waybar/style/full-top.css). Workspaces and
  media controls sit on the left, the clock in the center, and system indicators,
  notifications, usage controls and the tray on the right.
  The [Claude module](stow/waybar/.config/waybar/scripts/llm-usage.py) uses
  Python `websockets` to subscribe to the same Usage feed as the widget board.
  It shows the main quota or reset countdown, model usage, Console balance
  and Duet balance. If a reading fails or the feed is more than six minutes
  old, Waybar reads rack's hourly `~/.local/share/coordinator-nw/usage.json`
  over SFTP. A tilde marks cached data. Hover for the capture time and the
  affected providers. If neither source is reachable, the bar shows `err`.
- **AGS** runs [control-panel](stow/ags/.config/ags/control-panel/app.tsx) and
  [window-ram](stow/ags/.config/ags/window-ram/app.tsx). Their logs are
  `~/.local/state/ags/control-panel.log` and `~/.local/state/ags/window-ram.log`.
- **Widget board** is the live background, three phone-shaped panels. The user
  unit `widget-board.service` runs a local copy of the [board](https://github.com/dzackgarza/coordinator/blob/main/apps/laptop-board/README.md).
  WebKit opens the pages through rack’s NW tunnel. While the board runs,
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

#### Native Quickshell port

The port can replace Waybar and both AGS instances in one cutover. The bar can
be offline during development. Preserve the interactions in `full-top` and the
panels, including the focused window's process-tree CPU and memory readout.
The bar and control center should share one usage model and one source of
notification state. A native notification center would replace SwayNC and its
client calls together.

[Caelestia's bar](https://github.com/caelestia-dots/shell/blob/d7c301193da93492cb016e5e591cff1c64150c0a/modules/bar/Bar.qml#L13-L187)
uses a column and a fixed set of entry types. A horizontal bar with custom
quota and I/O displays needs QML. [Quickshell](https://quickshell.org/docs/v0.3.2/)
provides the desktop service bindings and [panel positioning](https://quickshell.org/docs/v0.3.2/types/Quickshell/PanelWindow/).
The provider rules, repository actions and battery history still need dedicated
models and views. Resource use needs measurement on the laptop.

### Other session configurations

The [Sway configuration](stow/sway/.config/sway/config) and Sway-specific
utilities apply only to a Sway session.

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

**SwayNC** owns `org.freedesktop.Notifications` through the user unit
`swaync.service`. Its [configuration](stow/swaync/.config/swaync/config.json)
and [stylesheet](stow/swaync/.config/swaync/style.css) control the notification
center. Left-click the Waybar notification indicator to open it. Right-click
to toggle Do Not Disturb. Query the current setting with `swaync-client -D`.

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

- gitwatch@.service, jupyter-sagemath.service, network-monitor.service
- cache-cleanup.timer — weekly `bin/cache-cleanup`: npm, pnpm, yay, and uv caches,
  `cargo clean` on six Rust repos, empties the trash.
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
