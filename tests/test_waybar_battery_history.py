"""Integration tests using private real D-Bus and X11 sessions."""
import os
import signal
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "stow/waybar/.config/waybar/scripts/battery-history.py"
DEVICE = "/org/freedesktop/UPower/devices/battery_test"


def serve_history():
    """Expose controlled history at the real UPower protocol boundary."""
    from gi.repository import Gio, GLib

    bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
    bus.call_sync(
        "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
        "RequestName", GLib.Variant("(su)", ("org.freedesktop.UPower", 0)),
        None, Gio.DBusCallFlags.NONE, -1, None,
    )
    root = Gio.DBusNodeInfo.new_for_xml("""<node><interface name="org.freedesktop.UPower">
        <method name="EnumerateDevices"><arg type="ao" direction="out"/></method>
    </interface></node>""")
    device = Gio.DBusNodeInfo.new_for_xml("""<node><interface name="org.freedesktop.UPower.Device">
        <method name="GetHistory"><arg type="s" direction="in"/><arg type="u" direction="in"/>
        <arg type="u" direction="in"/><arg type="a(udu)" direction="out"/></method>
    </interface></node>""")

    def reply(_conn, _sender, _path, _interface, method, params, invocation):
        if method == "EnumerateDevices":
            invocation.return_value(GLib.Variant("(ao)", ([DEVICE],)))
        else:
            kind, timespan, _resolution = params.unpack()
            assert kind == "charge"
            start = 1765000000 - timespan
            samples = [(start + timespan * i // 19, 90.0 - i, 2) for i in range(20)]
            invocation.return_value(GLib.Variant("(a(udu))", (samples,)))

    bus.register_object("/org/freedesktop/UPower", root.interfaces[0], reply, None, None)
    bus.register_object(DEVICE, device.interfaces[0], reply, None, None)
    print("ready", flush=True)
    GLib.MainLoop().run()


class BatteryHistoryTest(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory(prefix="battery-history-test-")
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        self.home = self.root / "home"
        self.home.mkdir()

    def start(self, command, env=None):
        process = subprocess.Popen(
            command, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            text=True, start_new_session=True,
        )
        self.addCleanup(self.stop, process)
        return process

    @staticmethod
    def stop(process):
        try:
            os.killpg(process.pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
        try:
            process.communicate(timeout=5)
        except subprocess.TimeoutExpired:
            os.killpg(process.pid, signal.SIGKILL)
            process.communicate()

    def session(self, name):
        runtime = self.root / name
        runtime.mkdir(mode=0o700)
        bus = self.start(["dbus-daemon", "--session", "--nofork", "--print-address=1"])
        address = bus.stdout.readline().strip()
        self.assertTrue(address)
        server = self.start(["Xvfb", "-displayfd", "1", "-screen", "0", "1280x800x24"])
        display = server.stdout.readline().strip()
        self.assertTrue(display)
        env = {
            **os.environ, "HOME": str(self.home), "XDG_RUNTIME_DIR": str(runtime),
            "TMPDIR": str(runtime), "DISPLAY": ":" + display, "GDK_BACKEND": "x11",
            "DBUS_SESSION_BUS_ADDRESS": address, "DBUS_SYSTEM_BUS_ADDRESS": address,
            "NO_AT_BRIDGE": "1", "TZ": "UTC",
        }
        fixture = self.start([sys.executable, __file__, "--serve-history"], env)
        self.assertEqual(fixture.stdout.readline().strip(), "ready")
        self.assertIn(DEVICE, subprocess.check_output(["upower", "-e"], env=env, text=True))
        return env

    def wait_for(self, condition, description, seconds=15):
        deadline = time.monotonic() + seconds
        while time.monotonic() < deadline:
            result = condition()
            if result:
                return result
            time.sleep(0.05)
        self.fail(description)

    def window(self, process, env):
        def visible():
            if process.poll() is not None:
                _, error = process.communicate()
                self.fail(f"Popup exited {process.returncode}: {error}")
            output = subprocess.run(
                ["xdotool", "search", "--onlyvisible", "--pid", str(process.pid)],
                env=env, capture_output=True, text=True, check=False,
            )
            return output.stdout.splitlines()
        return self.wait_for(visible, "Popup never opened a visible window")

    def toggle(self, env, primary):
        subprocess.run([sys.executable, SCRIPT], env=env, check=True, timeout=10)
        self.assertEqual(primary.wait(timeout=10), 0)

    def test_popup_restarts_in_new_session_without_disturbing_old_session(self):
        old = self.session("old")
        primary = self.start([sys.executable, SCRIPT], old)
        self.assertEqual(len(self.window(primary, old)), 1)
        self.toggle(old, primary)

        primary = self.start([sys.executable, SCRIPT], old)
        self.assertEqual(len(self.window(primary, old)), 1)
        new = self.session("new")
        other = self.start([sys.executable, SCRIPT], new)
        self.assertEqual(len(self.window(other, new)), 1)
        self.assertIsNone(primary.poll(), "New session closed the old session's popup")
        self.toggle(new, other)
        self.toggle(old, primary)

        reopened = self.start([sys.executable, SCRIPT], new)
        self.assertEqual(len(self.window(reopened, new)), 1)
        self.toggle(new, reopened)

    def test_render_only_and_popup_use_same_history(self):
        env = self.session("render")
        popup = self.start([sys.executable, SCRIPT], env)
        self.window(popup, env)
        output = self.root / "render.png"
        subprocess.run(
            [sys.executable, SCRIPT, "--render", "3600", output],
            env=env, check=True, timeout=45,
        )
        rendered = self.wait_for(
            lambda: next(iter(Path(env["TMPDIR"]).glob("waybar-battery-*/history-*.png")), None),
            "Popup did not render a graph",
            seconds=45,
        )
        self.wait_for(lambda: rendered.stat().st_size == output.stat().st_size, "Render sizes differ")
        self.assertEqual(output.read_bytes()[:8], b"\x89PNG\r\n\x1a\n")
        self.assertEqual(output.read_bytes(), rendered.read_bytes())
        self.assertEqual(len(self.window(popup, env)), 1)
        self.toggle(env, popup)


if __name__ == "__main__":
    if sys.argv[1:] == ["--serve-history"]:
        serve_history()
    else:
        unittest.main()
