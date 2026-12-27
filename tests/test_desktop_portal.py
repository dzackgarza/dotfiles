import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import unittest


class DesktopPortalTest(unittest.TestCase):
    def test_portal_starts_only_with_a_display(self):
        units = Path(__file__).resolve().parents[1] / "stow/systemd/.config/systemd/user"
        env = {k: v for k, v in os.environ.items() if k not in {"DISPLAY", "WAYLAND_DISPLAY"}}
        env["XDG_RUNTIME_DIR"] = self.enterContext(TemporaryDirectory())
        env["SYSTEMD_UNIT_PATH"] = f"{units}:/usr/lib/systemd/user"
        for displays, expected in (
            ({}, 1),
            ({"WAYLAND_DISPLAY": "wayland-1"}, 0),
            ({"DISPLAY": ":0"}, 0),
            ({"WAYLAND_DISPLAY": "wayland-1", "DISPLAY": ":0"}, 0),
        ):
            with self.subTest(displays=displays):
                decision = subprocess.run(
                    ["systemd-analyze", "--user", "condition", "--unit=xdg-desktop-portal.service"],
                    env=env | displays,
                    capture_output=True,
                    text=True,
                    timeout=5,
                )
                self.assertEqual(decision.returncode, expected, decision.stderr)
