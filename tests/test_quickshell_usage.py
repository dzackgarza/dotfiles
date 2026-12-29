import importlib.util
import json
from pathlib import Path
from unittest.mock import patch


SCRIPT = Path(__file__).resolve().parents[1] / "stow/quickshell/.config/quickshell/scripts/usage.py"
spec = importlib.util.spec_from_file_location("quickshell_usage", SCRIPT)
usage = importlib.util.module_from_spec(spec)
spec.loader.exec_module(usage)


def reading(provider="claude", identifier="Session", pct=0):
    return dict(provider=provider, status="ok", display_name=provider,
                rows=[dict(identifier=identifier, pct_used=pct, is_exhausted=False)])


def test_partial_recovery_keeps_live_and_marks_only_cached_accounts(capsys):
    live = dict(captured_at="2026-12-28T07:30:00Z", providers=[reading(pct=21)])
    rack = dict(captured_at="2026-12-28T07:00:00Z",
                providers=[reading(pct=12), reading("claude-duet", pct=60)])
    result = usage.claude_reading(live, rack)
    assert result["providers"] == [live["providers"][0], rack["providers"][1]]
    assert result["captured_at"] == live["captured_at"]
    assert result["cache_note"].endswith(": claude-duet")
    usage.emit(result)
    providers = json.loads(capsys.readouterr().out)["providers"]
    assert [(p["provider"], p["cached"]) for p in providers] == [
        ("claude", False), ("claude-duet", True)
    ]


def test_only_whitelisted_display_data_reaches_qml(capsys):
    account = reading()
    account["metadata"] = {"total_balance": 4.2, "token": "private"}
    usage.emit(dict(providers=[account], token="private"))
    payload = capsys.readouterr().out
    assert "private" not in payload
    assert json.loads(payload)["providers"][0]["balance"] == 4.2


def test_start_window_skips_cache_spend_spark_and_repeats(tmp_path, monkeypatch):
    monkeypatch.setenv("XDG_CACHE_HOME", str(tmp_path))
    with patch.object(usage.subprocess, "Popen") as spawn:
        usage.start_window("claude", dict(providers=[reading()], cache_note="rack"))
        usage.start_window("claude", dict(providers=[reading(identifier="Claude (API Spend)")]))
        usage.start_window("codex", dict(providers=[reading("codex", "Spark")]))
        usage.start_window("codex", dict(providers=[reading("codex", pct=1)]))
        spawn.assert_not_called()
        for _ in range(2):
            usage.start_window("claude", dict(providers=[reading()]))
        assert [call.args[0][0] for call in spawn.call_args_list] == ["notify-send", "timeout"]
