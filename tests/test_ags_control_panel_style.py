from __future__ import annotations

import json
import subprocess
import unittest
from pathlib import Path


CONTROL_PANEL = Path("/home/dzack/gitclones/dotfiles/stow/ags/.config/ags/control-panel")


class ControlPanelStyleTests(unittest.TestCase):
    def test_compiled_stylesheet_has_no_gtk_parse_errors(self) -> None:
        sass = subprocess.run(
            ["sass", "--no-source-map", "style.scss"],
            cwd=CONTROL_PANEL,
            capture_output=True,
            text=True,
            check=True,
        )
        script = """
const Gtk = imports.gi.Gtk;
Gtk.init(null);
const provider = new Gtk.CssProvider();
const errors = [];
provider.connect("parsing-error", (_provider, _section, error) => {
    errors.push(error.message);
});
provider.load_from_data(ARGV[0], -1);
print(JSON.stringify(errors));
"""
        parsed = subprocess.run(
            ["gjs", "-c", script, sass.stdout],
            capture_output=True,
            text=True,
            check=True,
        )
        self.assertEqual(json.loads(parsed.stdout), [])


if __name__ == "__main__":
    unittest.main()
