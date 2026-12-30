# Durable Codex Work history

`memory-work.timer` runs every ten minutes on the laptop. While a signed-in
Chromium Work tab is open on the local debugging port (9222), the collector
reads the active and archived cloud thread lists. It uses the Work tab's
existing connection for read-only list requests. It never stores cookies or
opens a new browser. If Chromium or Work is closed, the timer retries later.
The service still tries to deliver any complete snapshots on disk.

`fetch.mjs` follows the thread, turn and item cursors. Large replies stay
in the debugger context until the collector has copied them in chunks.
It releases the reply after copying it. The collector checks for duplicate
items and missing previously completed items before replacing a snapshot.
It refreshes active turns from the last completed item and reconciles them
when they finish. Empty threads have no messages to index. Idle threads
are checked again when updated or after a day.

`ingest.py` feeds these private snapshots to the installed `memory` importer.
The host is `durable`, the harness is `codex` and the native ID is the UUID
in the Work URL. All data files stay under
`~/.local/share/agent-transcripts/codex-work/data/` on the client.
Keep this directory out of the local Codex rollout directories.
The shared database retains each normalized JSONL source. Messages are
searchable. Delegated inputs are indexed in the user role, with the original
delegation envelope preserved on the event. Commands, tool results, item
timestamps and turn status are available in the export. Raw private reasoning
is excluded. Turn counts and message counts do not measure completed tasks.

## Check the last run

```sh
systemctl --user status memory-work.timer
journalctl --user -u memory-work.service -n 12 --no-pager
memory sql "SELECT id, native_id, started FROM session WHERE host='durable' AND harness='codex' ORDER BY started DESC"
```

For a returned numeric record ID, use `memory show ID --count 20` for a
message window or `memory export ID --to -` to stream the stored JSONL.
Use `systemctl --user start memory-work.service` to refresh immediately.
Check the coverage line and the import result separately. A failed or
interrupted fetch can still deliver other threads.
