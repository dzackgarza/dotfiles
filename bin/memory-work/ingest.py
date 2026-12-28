"""Normalize durable Work events for the installed memory ingest protocol."""
import json
import os
import re
from collections import Counter
from dataclasses import replace
from datetime import datetime, timezone
from pathlib import Path


from memory_db.config import load_config
from memory_db.formats.codex import parse
from memory_db.ingest import SourceTranscript, run_ingest

ROOT = Path.home() / ".local/share/agent-transcripts/codex-work/data"


def iso(seconds):
    return datetime.fromtimestamp(seconds, timezone.utc).isoformat() if seconds else None


def message(item):
    kind = item["type"]
    if kind == "agentMessage":
        return "assistant", item.get("text")
    if kind == "userMessage":
        return "user", item["content"]
    if kind == "functionCallOutput" and item.get("name") == "send_message":
        match = re.fullmatch(r"<codex_delegation\b[^>]*>.*?<input>(.*)</input>\s*</codex_delegation>", item.get("output", "").strip(), re.S)
        if match:
            return "user", match.group(1)
    return None, None


def prepare(path):
    dest = path.with_suffix(".jsonl")
    if dest.exists() and dest.stat().st_mtime_ns >= path.stat().st_mtime_ns:
        return SourceTranscript(dest, "codex", "transcript")
    tmp = dest.with_suffix(".tmp")
    counts = Counter()
    with path.open() as source, tmp.open("w") as output:
        def write(obj):
            print(json.dumps(obj, ensure_ascii=True, separators=(",", ":")), file=output)

        for n, line in enumerate(source):
            row = json.loads(line)
            if "turn" in row:
                turn = row["turn"]
                if n == 0:
                    write({"type":"session_meta","payload":{"id":path.stem, "hostId":"durable",
                           "source":"codex-work", "timestamp":iso(turn["startedAt"])}})
                write({"type":"work_turn", **row})
                continue
            item = row["item"]
            if row["turnId"] != turn["id"]:
                raise ValueError("wrong turn")
            counts[item["type"]] += 1
            event = {"type":"work_item", "timestamp":iso((row["startedAtMs"] or 0)/1000), **row}
            role, content = message(item)
            if content and (turn["status"] != "inProgress" or row["completedAtMs"] is not None):
                event.update(type="message", role=role, content=content, id=item["id"])
            write(event)
    raw = tmp.read_bytes()
    derived = parse(str(dest), raw)
    if not derived or derived[0].native_id != path.stem or not derived[0].messages:
        raise ValueError("source not recognized")
    if dest.exists() and dest.read_bytes() == raw:
        tmp.unlink()
    else:
        tmp.replace(dest)
    print(path.stem, sum(counts.values()), dict(Counter(m.role for m in derived[0].messages)), len(raw),flush=True)
    return SourceTranscript(dest, "codex", "transcript")


def main():
    os.umask(0o077)
    paths = sorted(ROOT.glob("*.work"))
    if not paths:
        return
    sources = []
    failed = 0
    for path in paths:
        try:
            sources.append(prepare(path))
        except (ValueError, KeyError, TypeError, OSError) as error:
            print(path.stem, "conversion failed", type(error).__name__, flush=True)
            failed += 1
    if not sources:
        raise SystemExit(1)
    config = replace(load_config(), host="durable")
    ok, result = run_ingest(config, sources_override=(sources, ["codex"]))
    print(result, flush=True)
    if failed or not ok or not result.get("ok"):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
