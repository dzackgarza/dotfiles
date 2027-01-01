"""Run the agent with desktop access but no user-manager scope creation."""

import os
from pathlib import Path
import resource
import socket
import subprocess
import sys
import tempfile


def desktop_rules():
    # Keep running and activatable desktop services visible, without granting
    # a wildcard that also matches the user manager's unique bus name.
    names = subprocess.check_output(
        ["busctl", "--user", "--no-legend", "--no-pager", "list"], text=True
    )
    manager = "org.freedesktop.systemd1"
    for line in names.splitlines():
        name = line.split()[0]
        if not name.startswith(":") and name not in (manager, "org.freedesktop.DBus"):
            yield "--talk=" + name
    for interface in ("Properties.Get", "Properties.GetAll", "Introspectable.Introspect", "Peer.Ping"):
        yield f"--call={manager}=org.freedesktop.DBus.{interface}"
    for method in ("GetUnit", "GetUnitByPID", "ListUnits", "ListUnitsByPatterns", "ListJobs"):
        yield f"--call={manager}={manager}.Manager.{method}"


def launch(directory, monitor, ready):
    # Real-time threads bypass the scope's fair-scheduler CPU quota.
    resource.setrlimit(resource.RLIMIT_RTPRIO, (0, 0))
    resource.setrlimit(resource.RLIMIT_NICE, (0, 0))
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    bus = runtime / "bus"
    endpoint = directory / "bus"
    address = f"unix:path={bus}"
    # systemctl prefers the unfiltered private socket when XDG_RUNTIME_DIR
    # is set. Route user queries through the proxy without changing the
    # desktop environment of the agent or its other children.
    client = directory / "systemctl"
    client.write_text("""#!/bin/sh
for arg do
    if [ "$arg" = --user ]; then
        export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus
        unset XDG_RUNTIME_DIR
        break
    fi
done
exec /usr/bin/systemctl "$@"
""")
    client.chmod(0o700)
    with subprocess.Popen(
        ["xdg-dbus-proxy", f"--fd={ready.fileno()}", address, endpoint,
         "--filter", *desktop_rules()],
        pass_fds=(ready.fileno(),),
    ) as proxy:
        ready.close()
        try:
            if not monitor.recv(1):
                raise RuntimeError("Agent session bus failed to start")
            # Bind over the default socket as well. Codex filters environment
            # variables and some clients discover the bus from the runtime dir.
            return subprocess.call([
                "bwrap", "--dev-bind", "/", "/",
                "--setenv", "DISABLE_RTKIT", "1",
                "--ro-bind", endpoint, bus,
                "--ro-bind", "/dev/null", runtime / "systemd/private",
                "--ro-bind-try", "/dev/null", runtime / "systemd/io.systemd.Manager",
                "--setenv", "PATH", f"{directory}:{os.environ['PATH']}",
                "--setenv", "DBUS_SESSION_BUS_ADDRESS", address,
                *sys.argv[1:],
            ])
        finally:
            monitor.close()
            proxy.terminate()


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(dir=os.environ["XDG_RUNTIME_DIR"]) as directory:
        monitor, ready = socket.socketpair()
        with monitor, ready:
            code = launch(Path(directory), monitor, ready)
            sys.exit(code if code >= 0 else 128 - code)
