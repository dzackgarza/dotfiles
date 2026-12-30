"""Exercise the bar's real QuickShell model with a dropped Hyprland event stream."""

import json
import os
from pathlib import Path
import select
import socket
import subprocess
import tempfile
import time


def test_workspace_changes_after_event_disconnect():
    source = Path(__file__).resolve().parents[1] / "stow/quickshell/.config/quickshell"
    with tempfile.TemporaryDirectory(dir="/tmp") as directory:
        runtime = Path(directory)
        ipc = runtime / "hypr/test"
        ipc.mkdir(parents=True)
        (runtime / "services").mkdir()
        (runtime / "services/Hyprland.qml").symlink_to(source / "services/Hyprland.qml")
        shell = runtime / "shell.qml"
        shell.write_text("""
import Quickshell
import "services"
ShellRoot {
    readonly property int selected: Hyprland.focusedWorkspace ? Hyprland.activeWsId : -1
    onSelectedChanged: console.log("selected=" + selected)
}
""")
        with socket.socket(socket.AF_UNIX) as events, socket.socket(socket.AF_UNIX) as commands:
            events.bind(str(ipc / ".socket2.sock"))
            commands.bind(str(ipc / ".socket.sock"))
            events.listen()
            commands.listen()
            events.settimeout(8)
            commands.settimeout(8)
            env = dict(os.environ, XDG_RUNTIME_DIR=directory, HYPRLAND_INSTANCE_SIGNATURE="test",
                       QT_QPA_PLATFORM="offscreen")
            with subprocess.Popen(["qs", "-p", str(shell)], env=env, start_new_session=True,
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as qs:
                try:
                    with commands.accept()[0] as client:
                        assert client.recv(1024) == b"j/status"
                        client.sendall(b'{"configProvider":"lua"}')
                    with events.accept()[0]:
                        wait_for_selection(qs, commands, 1)
                    wait_for_selection(qs, commands, 2)
                    wait_for_selection(qs, commands, 1)
                finally:
                    qs.terminate()


def wait_for_selection(qs, commands, active):
    workspaces = [dict(id=i, name=str(i), monitor="eDP-1", monitorID=0) for i in (1, 2)]
    monitor = dict(id=0, name="eDP-1", focused=True, activeWorkspace=workspaces[active - 1])
    replies = {"monitors": [monitor], "workspaces": workspaces, "clients": [],
               "activeworkspace": workspaces[active - 1], "activewindow": {}}
    deadline = time.monotonic() + 5
    output = b""
    while time.monotonic() < deadline:
        for ready in select.select([qs.stdout, commands], [], [], 0.2)[0]:
            if ready is commands:
                with commands.accept()[0] as client:
                    request = client.recv(1024).decode().split("/")[-1].strip()
                    client.sendall(json.dumps(replies[request]).encode())
            else:
                chunk = os.read(qs.stdout.fileno(), 4096)
                assert chunk, output.decode()
                output += chunk
                if f"selected={active}".encode() in output:
                    return
    raise AssertionError(f"Expected workspace {active}. QuickShell output {output.decode()}")
