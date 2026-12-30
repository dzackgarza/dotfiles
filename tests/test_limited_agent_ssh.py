import os
from pathlib import Path
import subprocess
import unittest

LAUNCHER = (
    Path(__file__).resolve().parents[1]
    / "stow/zsh/.config/zsh/functions/limited-agent.zsh"
)
SYSTEM_INCLUDES = Path("/etc/ssh/ssh_config.d")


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

    def test_ssh_reads_the_included_files_of_the_host(self):
        host_files = {
            path.name: path.read_text() for path in sorted(SYSTEM_INCLUDES.iterdir())
        }

        listed = run_in_agent_sandbox(
            "sh", "-c", 'cd "$1" && grep -r "" .', "sh", str(SYSTEM_INCLUDES)
        )

        self.assertEqual(listed.returncode, 0, listed.stderr)
        sandbox_files = {}
        for line in listed.stdout.splitlines(keepends=True):
            name, _, text = line.removeprefix("./").partition(":")
            sandbox_files[name] = sandbox_files.get(name, "") + text
        self.assertEqual(sandbox_files, host_files)
        owners = run_in_agent_sandbox(
            "sh", "-c", 'stat -L -c "%u" "$1"/*', "sh", str(SYSTEM_INCLUDES)
        )
        self.assertEqual(set(owners.stdout.split()), {str(os.getuid())}, owners.stderr)


if __name__ == "__main__":
    unittest.main()
