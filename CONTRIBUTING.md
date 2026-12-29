# Contribution lessons

Each policy records a class of mistake. An identifier does not change after it is
assigned. Add a policy when a defect shows a new class.

The other rules of this repository are in [README.md](README.md), the [constitution](.specify/memory/constitution.md).

## SYS: systemd user units

### SYS001: order tray clients after the StatusNotifierWatcher service

- Bad: order a tray client unit only after `graphical-session.target` while `quickshell.service` loads in parallel.
- Good: order the tray client unit after both `graphical-session.target` and `quickshell.service` so `org.kde.StatusNotifierWatcher` is active on D-Bus before the client starts.

A policy has a category, a stable identifier, a bad contribution and its good replacement:

```text
## TEST: tests

### TEST001: assert the observable result of the user action

- Bad: set an internal completion flag and assert that it is set.
- Good: perform the user action and assert the resulting observable output.
```
