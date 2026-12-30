import json
from pathlib import Path
import subprocess
import unittest

LAUNCHER = (
    Path(__file__).resolve().parents[1]
    / "stow/zsh/.config/zsh/functions/limited-agent.zsh"
)
SYSTEM_INCLUDES = Path("/etc/ssh/ssh_config.d")
READ_FILES = """
import json, pathlib, sys
print(json.dumps({p.name: p.read_text() for p in pathlib.Path(sys.argv[1]).iterdir()}))
"""


def run_in_agent_sandbox(*command):
    return subprocess.run(
        ["zsh", "-c", 'source "$1"; shift; _limited_agent "$@"', "zsh", str(LAUNCHER), *command],
        capture_output=True,
        text=True,
        timeout=30,
    )


class LimitedAgentSshTest(unittest.TestCase):
    def test_ssh_accepts_the_system_configuration(self):
        resolved = run_in_agent_sandbox("ssh", "-G", "github.com")

        self.assertEqual(resolved.returncode, 0, resolved.stderr)
        self.assertIn("\nport 22\n", resolved.stdout)

    def test_ssh_includes_the_same_files_as_the_host(self):
        host_files = {path.name: path.read_text() for path in SYSTEM_INCLUDES.iterdir()}

        listed = run_in_agent_sandbox("python3", "-c", READ_FILES, str(SYSTEM_INCLUDES))

        self.assertEqual(listed.returncode, 0, listed.stderr)
        self.assertEqual(json.loads(listed.stdout), host_files)


if __name__ == "__main__":
    unittest.main()
