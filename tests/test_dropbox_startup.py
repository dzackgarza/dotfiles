import configparser
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import unittest


class DropboxStartupTest(unittest.TestCase):
    def test_dropbox_waits_for_quickshell_tray_and_starts_via_systemd(self):
        repo = Path(__file__).resolve().parents[1]
        systemd_pkg = repo / "stow/systemd"
        units = systemd_pkg / ".config/systemd/user"

        self.assertEqual(
            (units / "graphical-session.target.wants/dropbox.service").readlink(),
            Path("/usr/lib/systemd/user/dropbox.service"),
        )

        quickshell = configparser.ConfigParser(interpolation=None)
        quickshell.read(units / "quickshell.service")
        self.assertEqual(quickshell["Service"]["Type"], "dbus")
        self.assertEqual(quickshell["Service"]["BusName"], "org.freedesktop.Notifications")
        self.assertEqual(quickshell["Install"]["WantedBy"], "hyprland-session.target")

        dropin = configparser.ConfigParser(interpolation=None, strict=False)
        dropin.read(units / "dropbox.service.d/exec.conf")
        self.assertEqual(
            set(dropin["Unit"]["After"].split()),
            {"graphical-session.target", "quickshell.service"},
        )
        self.assertEqual(dropin["Unit"]["PartOf"], "graphical-session.target")
        self.assertEqual(dropin["Service"]["KillMode"], "control-group")

        env = {k: v for k, v in os.environ.items() if k != "DBUS_SESSION_BUS_ADDRESS"}
        env["XDG_RUNTIME_DIR"] = self.enterContext(TemporaryDirectory())
        env["SYSTEMD_UNIT_PATH"] = f"{units}:/usr/lib/systemd/user"
        verify = subprocess.run(
            [
                "systemd-analyze",
                "--user",
                "verify",
                "hyprland-session.target",
                "graphical-session.target",
                "quickshell.service",
                "dropbox.service",
            ],
            env=env,
            capture_output=True,
            text=True,
            timeout=10,
        )
        self.assertEqual(verify.returncode, 0, verify.stderr)
        self.assertEqual(verify.stderr, "")

        self.assertEqual(
            (units / "app-dropbox@autostart.service").readlink(),
            Path("/dev/null"),
        )

        launcher_path = systemd_pkg / ".local/share/applications/dropbox.desktop"
        launcher = configparser.ConfigParser(interpolation=None)
        launcher.read(launcher_path)
        entry = launcher["Desktop Entry"]
        self.assertEqual(entry["Type"], "Application")
        self.assertEqual(entry["Exec"], "systemctl --user start dropbox.service")

        validate = subprocess.run(
            ["desktop-file-validate", str(launcher_path)],
            capture_output=True,
            text=True,
            timeout=5,
        )
        self.assertEqual(validate.returncode, 0, validate.stderr)
        self.assertEqual(validate.stderr, "")
