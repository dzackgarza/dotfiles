"""Exercise the installed scope boundary without launching a browser or audio."""

from pathlib import Path
import subprocess
import unittest


LAUNCHER = Path(__file__).resolve().parents[1] / "stow/zsh/.config/zsh/functions/limited-agent.zsh"
PROBE = r"""
set -eu
group=$(cut -d: -f3 /proc/self/cgroup)
unit=${group##*/}
systemctl --user is-active --quiet "$unit"
test "$DISABLE_RTKIT" = 1
if chrt --fifo 1 true 2>/dev/null; then exit 33; fi
python3 -c 'import resource as r
for key in (r.RLIMIT_RTPRIO, r.RLIMIT_NICE):
    assert r.getrlimit(key) == (0, 0)'
# Chromium asks the desktop manager to move its own PID into a new scope.
if busctl --user call org.freedesktop.systemd1 /org/freedesktop/systemd1 \
    org.freedesktop.systemd1.Manager StartTransientUnit 'ssa(sv)a(sa(sv))' \
    "agent-probe-$$.scope" fail 1 PIDs au 1 $$ 0; then exit 31; fi
if systemd-run --user --scope --quiet true; then exit 32; fi
test "$group" = "$(cut -d: -f3 /proc/self/cgroup)"
setsid sleep 15 </dev/null >/dev/null 2>&1 &
child=$!
sleep 0.05
test "$(cut -d: -f3 /proc/$child/cgroup)" = "$group"
echo "$group $child"
exit 17
"""


class AgentScopeTest(unittest.TestCase):
    def test_scope_blocks_migration_and_reaps_detached_workers(self):
        result = subprocess.run(
            ["zsh", "-c", 'source "$1"; _limited_agent sh -c "$2"', "probe", str(LAUNCHER), PROBE],
            capture_output=True, text=True, timeout=12,
        )
        self.assertEqual(result.returncode, 17, result.stderr)
        group, child = result.stdout.split()
        self.assertRegex(group, r"/limited-agent-[0-9a-f-]+\.scope$")
        self.assertFalse(Path(f"/proc/{child}").exists())
