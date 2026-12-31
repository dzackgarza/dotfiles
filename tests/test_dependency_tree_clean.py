"""Acceptance for bin/dependency-tree-clean on a private synced tree, home and trash."""

import os
from pathlib import Path
import subprocess
import tempfile
import unittest

REPO = Path(__file__).resolve().parents[1]
SCRIPT = REPO / "bin/dependency-tree-clean"
IGNORED = "user.com.dropbox.ignored"


def tree(path: Path) -> Path:
    """Create a dependency tree holding one file."""
    (path / "pkg").mkdir(parents=True)
    (path / "pkg/index.js").write_text("module.exports = 1\n")
    return path


class DependencyTreeCleanTest(unittest.TestCase):
    def setUp(self) -> None:
        # The ignore mark is a user xattr, so the tree lives on the home filesystem.
        base = Path(self.enterContext(tempfile.TemporaryDirectory(dir=Path.home() / ".cache")))
        self.root = base / "synced"
        self.home = base / "home"
        self.trash = base / "data/Trash/files"
        self.env = {**os.environ, "HOME": str(self.home), "XDG_DATA_HOME": str(base / "data")}

        self.live = tree(self.root / "live-app/node_modules")
        self.spaced = tree(self.root / "Guitar Hub (Replit)/source/node_modules")
        self.launched = tree(self.root / "launched-app/node_modules")
        self.timed = tree(self.root / "timed-app/node_modules")
        self.idle = tree(self.root / "idle-app/node_modules")
        (self.idle.parent / "package.json").write_text("{}\n")
        self.idle_venv = self.root / "idle-py/.venv"
        (self.idle_venv / "lib").mkdir(parents=True)
        (self.idle_venv / "pyvenv.cfg").write_text("home = /usr/bin\n")
        (self.idle_venv.parent / "pyproject.toml").write_text("[project]\nname = 'idle'\n")
        self.unbuildable = tree(self.root / "no-manifest/node_modules")
        self.fixture = tree(self.root / "repo/fixtures/project/node_modules")
        (self.fixture.parent / "package.json").write_text("{}\n")
        for command in (["init", "--quiet"], ["add", "--force", "fixtures"]):
            subprocess.run(["git", "-C", str(self.root / "repo"), *command], check=True)
        self.source = self.root / "idle-app/src/main.js"
        self.source.parent.mkdir()
        self.source.write_text("require('pkg')\n")
        self.cache = self.root / "idle-app/src/__pycache__"
        self.cache.mkdir()
        (self.cache / "m.pyc").write_bytes(b"\0")

        for owner in (self.live.parent, self.spaced.parent):
            process = subprocess.Popen(["sleep", "120"], cwd=owner)
            self.addCleanup(process.wait)
            self.addCleanup(process.kill)

        launcher = self.home / ".local/bin/launched-app"
        launcher.parent.mkdir(parents=True)
        launcher.write_text(f"#!/bin/sh\nexec node {self.launched.parent}/server.js\n")

        unit = f"dependency-tree-clean-test-{os.getpid()}"
        subprocess.run(
            ["systemd-run", "--user", "--quiet", f"--unit={unit}", "--on-calendar=2099-01-01",
             "/usr/bin/node", f"{self.timed.parent}/job.js"],
            check=True,
        )
        self.addCleanup(subprocess.run, ["systemctl", "--user", "stop", f"{unit}.timer"], check=True)

    def run_clean(self, *flags: str) -> str:
        done = subprocess.run(
            [str(SCRIPT), *flags, str(self.root)], env=self.env, text=True, capture_output=True
        )
        self.assertEqual(done.returncode, 0, done.stderr)
        return done.stdout

    def test_dry_run_names_only_the_unused_trees_and_changes_nothing(self) -> None:
        out = self.run_clean("--dry-run")

        self.assertEqual(
            {line.removeprefix("would trash ") for line in out.splitlines() if line.startswith("would trash ")},
            {str(self.idle), str(self.idle_venv)},
        )
        for path in (self.idle, self.idle_venv, self.live, self.cache):
            self.assertTrue(path.is_dir(), path)
            self.assertNotIn(IGNORED, os.listxattr(path), path)

    def test_unused_trees_go_to_the_trash_and_the_rest_are_marked_ignored(self) -> None:
        self.run_clean()

        self.assertFalse(self.idle.exists())
        self.assertFalse(self.idle_venv.exists())
        self.assertTrue((self.trash / "node_modules/pkg/index.js").is_file())
        self.assertTrue((self.trash / ".venv/pyvenv.cfg").is_file())
        self.assertEqual(self.source.read_text(), "require('pkg')\n")
        for kept in (
            self.live, self.spaced, self.launched, self.timed, self.unbuildable, self.fixture, self.cache
        ):
            self.assertTrue(kept.is_dir(), kept)
            self.assertEqual(os.getxattr(kept, IGNORED), b"1", kept)


if __name__ == "__main__":
    unittest.main()
