import subprocess
import tempfile
import unittest
from pathlib import Path


class MountedPrompt(unittest.TestCase):
    def test_git_stays_local(self):
        startup = Path("zsh/zshrc.symlink").read_text()
        prompt = startup[startup.index('eval "$(starship init'):startup.index('eval "$(direnv')]
        with tempfile.TemporaryDirectory(dir="/dev/shm") as mount:
            subprocess.run(["git", "init", "-q", mount], check=True)
            script = prompt + """
            setopt promptsubst
            cd "$1"
            print -P "$PROMPT"
            print -u2 LOCAL
            cd -
            print -P "$PROMPT"
            """
            result = subprocess.run(
                ["strace", "-f", "-qq", "-e", "execve", "-P", "/usr/bin/git",
                 "zsh", "-fc", "export TERM=xterm-256color\n" + script, "zsh", mount],
                capture_output=True, text=True, check=True,
            )
            mounted, local = result.stderr.split("LOCAL")
            self.assertNotIn("execve(", mounted)
            self.assertIn("execve(", local)
