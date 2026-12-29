import json
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import unittest


class RestoreAuthoringTest(unittest.TestCase):
    def test_fresh_home(self):
        repo = Path(__file__).resolve().parents[2]
        home = Path(self.enterContext(TemporaryDirectory()))
        plugin = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "nvim/lazy/quicktex"
        env = os.environ | {
            "HOME": str(home),
            "XDG_CONFIG_HOME": str(home / ".config"),
            "XDG_DATA_HOME": str(home / ".local/share"),
            "XDG_STATE_HOME": str(home / ".local/state"),
            "XDG_CACHE_HOME": str(home / ".cache"),
            "GIT_CONFIG_COUNT": "1",
            "GIT_CONFIG_KEY_0": f"url.{plugin.as_uri()}.insteadOf",
            "GIT_CONFIG_VALUE_0": "https://github.com/dzackgarza/quicktex.git",
            "GIT_ALLOW_PROTOCOL": "file",
        }
        env.pop("ZETTLR_AGENT_API_TOKEN", None)
        profile = home / ".config/Zettlr-Pandoc/config.json"
        profile.parent.mkdir(parents=True)
        profile.write_text(json.dumps({"agentApi": {"enabled": False}}))
        (home / ".envrc").write_text('export PATH="$HOME/.local/bin:$PATH"\n')

        def run(*command):
            result = subprocess.run(command, cwd=repo, env=env, text=True,
                                    capture_output=True, timeout=23)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

        run("direnv", "allow", str(home))
        run("just", "restore-authoring")
        run("just", "restore-authoring")
        self.assertTrue((home / ".pandoc").samefile(repo.parent / "pandoc-config"))
        self.assertTrue((home / ".pathrc").samefile(repo / ".pathrc"))
        self.assertTrue((home / ".local/bin/zettlr-pandoc-boot").samefile(
            repo.parent / "zettlr-pandoc/scripts/desktop/zettlr-pandoc-boot"))
        settings = json.loads(profile.read_text())
        self.assertEqual(settings["export"]["filters"], ["convert_amsthm_envs.lua"])
        self.assertFalse(settings["agentApi"]["enabled"])
        self.assertTrue(Path(settings["editor"]["quickTexFile"]).samefile(
            home / ".pandoc/snippets/quicktex_dict.vim"))
        run("nvim", "--headless", "-u", "NONE", "-i", "NONE", "-n",
            "--cmd", "set rtp^=~/.local/share/nvim/lazy/quicktex",
            "-c", "runtime plugin/quicktex.vim", "-c", "filetype plugin on",
            "-c", "set ft=markdown.pandoc",
            "-c", "if empty(maparg('<Space>', 'i')) || empty(get(g:, 'quicktex_prose', {})) || empty(get(g:, 'quicktex_math', {})) | cquit 1 | endif",
            "-c", "qa!")
