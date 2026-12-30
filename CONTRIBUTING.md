# Contribution lessons

Each policy records a class of mistake. An identifier does not change after it is
assigned. Add a policy when a defect shows a new class.

The other rules of this repository are in [README.md](README.md), the [constitution](.specify/memory/constitution.md).

## SYS: systemd user units

### SYS001: order tray clients after the StatusNotifierWatcher service

- Bad: order a tray client unit only after `graphical-session.target` while `quickshell.service` loads in parallel.
- Good: order the tray client unit after both `graphical-session.target` and `quickshell.service` so `org.kde.StatusNotifierWatcher` is active on D-Bus before the client starts.

## SBX: agent sandbox

### SBX001: give ownership-checking programs files that the sandbox user owns

- Bad: bind the host root into the launcher's user namespace and leave a root-owned file that a program checks for its owner, such as a file OpenSSH includes from `/etc/ssh/ssh_config.d`. The file belongs to `nobody` there and the program refuses it.
- Good: mount copies that the sandbox user owns over that path, and run the program through the launcher in a test. An agent keeps the SSH access of the login shell to GitHub, rack, the phone and the droplet.

A policy has a category, a stable identifier, a bad contribution and its good replacement:

```text
## TEST: tests

### TEST001: assert the observable result of the user action

- Bad: set an internal completion flag and assert that it is set.
- Good: perform the user action and assert the resulting observable output.
```
