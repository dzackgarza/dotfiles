# dotfiles Constitution

The existing repository governing sources are [CONTRIBUTING.md](../../CONTRIBUTING.md)
and [README.md](../../README.md), together with the component procedures in
[`stow/hypr/.config/hypr/AGENTS.md`](../../stow/hypr/.config/hypr/AGENTS.md) and
[`stow/ags/.config/ags/control-panel/AGENTS.md`](../../stow/ags/.config/ags/control-panel/AGENTS.md).
Preserve their requirements and acceptance criteria.

Every authorized work unit follows the
[shared native Spec Kit workflow](https://github.com/dzackgarza/ai/blob/main/spec-kit/workflows/README.md).
The global policy supplies the common constitution defaults and required
contribution alignment; the repository-specific principles below govern the
substantive work. The owning issue and its feature artifacts retain
requirements, dependencies, proofs, tests and delivery evidence. No local copy
of the global workflow or Frontier extension is required.

## Sources

| ID | Source |
| --- | --- |
| [RM] | `README.md` (component catalog) |
| [HY] | `stow/hypr/.config/hypr/AGENTS.md` (Hyprland edit procedure) |
| [AGS] | `stow/ags/.config/ags/control-panel/AGENTS.md` (AGS control panel) |
| [JF] | `justfile` |
| [IS] | Open issues #7, #8, #9, #10 |

## Core Principles

### D1. Stow packages are the configuration source

Application configuration lives in GNU Stow packages under
`stow/<app>/`, mirrored into `$HOME` by `stow -d ~/gitclones/dotfiles/stow -t ~ <app>`;
other executables live under `bin/` [RM]. A configuration change is made in
the package, never in the stowed target.

### D2. The README catalog matches the tree

`README.md` is the component catalog: each component's name, configuration
path, bindings and logs. An entry that names a path, binding or behavior the
tree does not have is a defect, corrected in the same change that makes it
untrue [RM].

### D3. The tool's own validator is the arbiter

A configuration is valid only when the consuming program says so: for
Hyprland, `hyprctl configerrors` with no output for the edited files and
`hyprctl getoption` before relying on an option; expectations, wikis and
earlier assertions yield to it, and an assertion it contradicts is withdrawn
explicitly [HY]. The Hyprland procedure's syntax section predates the Lua
configuration; the gap is
[dzackgarza/ai#85](https://github.com/dzackgarza/ai/issues/85).

### D4. Panels show real state or a visible error

Desktop panels and bar modules map external data sources (for example
`usage-limits --json`) without hard-coding providers, quotas or layouts, and
show a failed read as a visible error state. Fixture data, invented
percentages and zero counts substituted for failed reads are defects
[AGS §2–§3; IS #9].

### D5. Existing service bindings own service state

Desktop state that a maintained binding already owns (BlueZ, NetworkManager,
UPower through Astal; GTK application-instance ownership) is read through
that binding; subprocess parsing and polling for the same state are removed,
keeping only policy the binding does not expose [IS #7, #8, #10].

### D6. GUI tests own their runtime

Each GUI test file owns a private `XDG_RUNTIME_DIR`, its own AGS instance
name and its child process group; it never quits or writes into the user's
running instance, and renders through the real widget path [AGS §4].

### D7. Minimal, single-purpose edits

A fix changes the smallest set of lines that resolves the reported failure;
unrelated reordering or restyling is a separate change [HY].

## Engineering defaults particular to this repository

- **E1. Integrity gate.** `just test` fails while any submodule is
  uninitialized, then runs the Python acceptance in `tests/` [JF].
- **E2. Feedback loop.** `specs/000-feedback-loop/spec.md` is the one
  specification of the development feedback loop and its timing.

## Governance

Amend in place with a version bump: MAJOR when a principle is removed or
reversed, MINOR when one is added or materially expanded, PATCH for
clarifications.

**Version**: 1.0.0 | **Ratified**: 2026-12-12 | **Last Amended**: 2026-12-12
