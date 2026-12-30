import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import test from 'node:test';

const unit = 'control-plane-chatgpt-connector.service';
const read = (command, ...args) => execFileSync(command, ['--user', ...args], {
  encoding: 'utf8', env: { ...process.env, LC_ALL: 'C', TZ: 'UTC' },
}).trim();
const property = key => read('systemctl', 'show', unit, '--value', '-p', key);
assert.equal(property('ActiveState'), 'active');
const started = Date.parse(property('ExecMainStartTimestamp'));
assert.ok(Date.now() - started >= 65000, 'Check after two 30-second browser sweeps');
const lines = read('journalctl', '-u', unit, '--invocation=' + property('InvocationID'),
  '--no-pager', '-o', 'cat', '--grep=^\\[Tunnel\\] |^\\[warn\\] tab reaper failed:|^Tab reaper recovered$').split('\n');

test('the headless connector reports connection changes once', () => {
  const states = lines.flatMap(line => line.match(/^\[Tunnel\] ([^:]+):/)?.slice(1) ?? []);
  assert.ok(states.includes('connected'), 'No successful tunnel connection recorded');
  const repeated = states.filter((state, i) => state === 'connected' && states[i - 1] === state);
  assert.equal(repeated.length, 0, 'Repeated connected messages without a state change');
});

test('a continuing browser outage produces one warning per distinct failure', () => {
  let previous;
  let repeats = 0;
  for (const line of lines) {
    if (line === 'Tab reaper recovered') previous = undefined;
    if (!line.startsWith('[warn] tab reaper failed:')) continue;
    if (line === previous) repeats++;
    previous = line;
  }
  assert.equal(repeats, 0, 'Repeated warnings for the same browser outage');
});
