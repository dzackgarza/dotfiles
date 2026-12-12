# Feature Specification: Development feedback loop

**Feature Branch**: `000-feedback-loop`
**Created**: 2026-12-12
**Status**: Draft (records the measured current state; unmet requirements are marked)
**Input**: Global Spec Kit constitution defaults (feedback-loop spec, test tiers,
feedback cadence, timing history) applied to this repository's `justfile`.

This is the one specification of how a change to the dotfiles is exercised
while it is being made, and the only one that states timing.

## Current state (measured from `justfile` at the commit of this spec's parent)

| Recipe | Visibility | What it runs |
| --- | --- | --- |
| `test-file file case=""` | public | AGS control panel: `stow/ags/.config/ags/control-panel/Justfile test-file` (Vitest, 60 s bound per its AGENTS.md) |
| `test-py file case=""` | public | `ai-test-focus --runner pytest --python python3` on one file under `tests/` |
| `test-prepare` | private | prepares locked AGS dependencies |
| `test` | private | fails on an uninitialized submodule, then `python3 -m unittest discover -s tests -v` |
| `test-ci` | private | `test`, then `stow/ags/.config/ags/justfile test-ci` |
| `test-commit`, `test-push` | private | `ai-review-ci local-check --scope staged|push` |

Python acceptance in `tests/` drives real components: the running Hyprland
configuration (`test_hypr_deprecated_config.py`), the real logind lid
inhibitor (`test_waybar_lid_toggle.py`), the real layout picker
(`test_layout_select.py`), the compiled AGS stylesheet
(`test_ags_control_panel_style.py`), and Waybar payload renderers.

## User Scenarios & Testing

### User Story 1 - Exercise one AGS panel behavior (Priority: P1)

**Independent Test**: `just test-file src/lib/__tests__/usage-status.test.ts`
runs that Vitest file with a private runtime directory and reports the
result.

### User Story 2 - Exercise one Python-tested component (Priority: P1)

**Independent Test**: `just test-py tests/test_waybar_llm_usage.py` runs that
file through `ai-test-focus`.

### User Story 3 - Validate a Hyprland edit (Priority: P1)

**Independent Test**: after the edit, the Hyprland validator reports no
errors for the edited files, and
`just test-py tests/test_hypr_deprecated_config.py` passes against the
running configuration.

**Open**: the edit procedure in `stow/hypr/.config/hypr/AGENTS.md` describes
`.conf` rule syntax while the loaded configuration is Lua
(`hyprland.lua`); [dzackgarza/ai#85](https://github.com/dzackgarza/ai/issues/85).

## Requirements

- **FR-001**: A public focused recipe MUST exist for each test runner in the
  repository (Vitest for the AGS panel, pytest for `tests/`). *Current state:
  met (`test-file`, `test-py`).*
- **FR-002**: Focused runs MUST be bounded and retain native output.
  *Current state: met for `test-py` (60 s, `ai-test-focus`); `test-file`
  delegates to the control-panel Justfile, whose AGENTS.md states the 60 s
  bound.*
- **FR-003**: Hooks MUST check staged and outgoing files only. *Current state:
  met.*
- **FR-004**: The two entry points to Python acceptance MUST run the same
  tests. *Current state: not met. `test` discovers with `unittest`, `test-py`
  runs `pytest`. `tests/test_ags_control_panel_plans.py` defines six
  module-level `test_*` functions and no `unittest.TestCase`, so
  `unittest discover` (and therefore `just test` and `just test-ci`) does not
  run them; `just test-py` does. The other seven files define `TestCase`
  classes and run under both.*
- **FR-005**: Timing history MUST be kept where the global default says it
  ships with the repository. *Current state: not met; conflict tracked in
  [dzackgarza/ai#84](https://github.com/dzackgarza/ai/issues/84).*

## Success Criteria

- **SC-001**: Any single test file is exercised with one public command.
- **SC-002**: No hook builds, installs or runs a desktop component.
