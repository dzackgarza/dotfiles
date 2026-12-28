import copy
import importlib.util
import re
import sys
import unittest
from datetime import datetime, timezone
from pathlib import Path


SCRIPT_PATH = (
    Path(__file__).resolve().parents[1]
    / "stow" / "waybar" / ".config"
    / "waybar"
    / "scripts"
    / "llm-usage.py"
)


def load_module():
    spec = importlib.util.spec_from_file_location("waybar_llm_usage", SCRIPT_PATH)
    module = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    write_bytecode = sys.dont_write_bytecode
    sys.dont_write_bytecode = True
    try:
        spec.loader.exec_module(module)
    finally:
        sys.dont_write_bytecode = write_bytecode
    return module


CODEX_USAGE_URL = "https://chatgpt.com/settings/usage"

CODEX_TWO_ACCOUNT_RESPONSE = {
    "version": "1",
    "captured_at": "2026-06-29T06:39:43.911385Z",
    "providers": [
        {
            "provider": "codex",
            "display_name": "Codex",
            "status": "ok",
            "rows": [
                {
                    "identifier": "Codex (5h)",
                    "pct_used": 65,
                    "reset_at": "2026-06-29T10:39:56Z",
                    "is_exhausted": False,
                    "time_until_reset": "in 4h 0m", "model": None,
                },
                {
                    "identifier": "Codex (7d)",
                    "pct_used": 34,
                    "reset_at": "2026-07-05T23:52:17Z",
                    "is_exhausted": False,
                    "time_until_reset": "in 6d 17h", "model": None,
                },
                {
                    "identifier": "Codex Spark (5h)",
                    "pct_used": 0,
                    "reset_at": "2026-06-29T11:39:43Z",
                    "is_exhausted": False,
                    "time_until_reset": "in 4h 59m", "model": None,
                },
                {
                    "identifier": "Codex Spark (7d)",
                    "pct_used": 0,
                    "reset_at": "2026-07-06T06:39:43Z",
                    "is_exhausted": False,
                    "time_until_reset": "in 6d 23h", "model": None,
                },
            ],
            "availability": [{"name": "Codex", "available_now": True, "available_when": None}],
            "account": "dzackgarza@gmail.com",
            "metadata": {"last_updated": "2026-06-29T06:39:43.793829+00:00"},
            "errors": [],
        },
        {
            "provider": "codex",
            "display_name": "Codex",
            "status": "ok",
            "rows": [
                {
                    "identifier": "Codex (5h)",
                    "pct_used": 1,
                    "reset_at": "2026-06-29T11:39:43Z",
                    "is_exhausted": False,
                    "time_until_reset": "in 4h 59m", "model": None,
                },
                {
                    "identifier": "Codex (7d)",
                    "pct_used": 0,
                    "reset_at": "2026-07-06T06:39:43Z",
                    "is_exhausted": False,
                    "time_until_reset": "in 6d 23h", "model": None,
                },
            ],
            "availability": [{"name": "Codex", "available_now": True, "available_when": None}],
            "account": "zack@ncts.ntu.edu.tw",
            "metadata": {"last_updated": "2026-06-29T06:39:43.910829+00:00"},
            "errors": [],
        },
    ],
}


class WaybarLlmUsageTest(unittest.TestCase):
    def test_codex_logo_loads_from_active_stylesheet(self):
        sheet = (SCRIPT_PATH.parents[1] / "style.css").resolve()
        match = re.search(
            r'#custom-llm-codex\s*\{\s*background-image:\s*url\("([^"]+)"\)',
            sheet.read_text(),
        )
        self.assertIsNotNone(match)
        logo = sheet.parent / match[1]
        self.assertTrue(logo.is_file(), str(logo))

    def test_claude_bar_uses_subscription_limits_when_api_spend_is_exhausted(self):
        module = load_module()
        data = {
            "providers": [{
                "provider": "claude",
                "display_name": "Claude Code",
                "status": "ok",
                "account": "default",
                "rows": [
                    {"identifier": "Claude (weekly)", "pct_used": 0,
                     "reset_at": "2026-11-11T05:00:00Z", "is_exhausted": False,
                     "time_until_reset": "in 6d 18h", "model": None},
                    {"identifier": "Claude (Fable)", "pct_used": 0,
                     "reset_at": "2026-11-11T05:00:00Z", "is_exhausted": False,
                     "time_until_reset": "in 6d 18h", "model": None},
                    {"identifier": "Claude (API Spend $250)", "pct_used": 100,
                     "reset_at": "2026-11-05T07:59:00Z", "is_exhausted": True,
                     "time_until_reset": "in 21h 12m", "model": None},
                ],
            }],
        }

        payload = module.render_waybar_payload("claude", data)

        self.assertEqual(
            payload["text"],
            "<span color='#aad94c'>0</span>"
            "<span color='#3e4b59'>/</span>"
            "<span color='#aad94c' size='smaller'>0</span>",
        )
        self.assertEqual(payload["class"], "")
        self.assertNotIn("API Spend", payload["tooltip"])
        self.assertIn("Claude (weekly)", payload["tooltip"])

    def test_countdown_formats_reset_as_decimal_hours(self):
        module = load_module()

        self.assertEqual(
            module.countdown(
                "2026-06-29T10:56:00Z",
                now=datetime(2026, 6, 29, 8, 0, tzinfo=timezone.utc),
            ),
            "2.9h",
        )

    def test_codex_payload_displays_each_account_from_usage_limits_contract(self):
        module = load_module()

        payload = module.render_waybar_payload("codex", CODEX_TWO_ACCOUNT_RESPONSE)

        self.assertEqual(
            payload["text"],
            "<span color='#aad94c'>65</span>"
            "<span color='#3e4b59'>/</span>"
            "<span color='#aad94c' size='smaller'>34</span>"
            "<span color='#3e4b59'> </span>"
            "<span color='#ffb454'>⚡</span>"
            "<span color='#aad94c'>0</span>"
            "<span color='#3e4b59'>/</span>"
            "<span color='#aad94c' size='smaller'>0</span>"
            "<span color='#3e4b59'> | </span>"
            "<span color='#aad94c'>1</span>"
            "<span color='#3e4b59'>/</span>"
            "<span color='#aad94c' size='smaller'>0</span>",
        )
        self.assertEqual(
            payload["tooltip"],
            "Codex - dzackgarza@gmail.com\n"
            "       Codex (5h):  65%  resets in 4h 0m\n"
            "       Codex (7d):  34%  resets in 6d 17h\n"
            "  Codex Spark (5h):   0%  resets in 4h 59m\n"
            "  Codex Spark (7d):   0%  resets in 6d 23h\n"
            "\n"
            "Codex - zack@ncts.ntu.edu.tw\n"
            "       Codex (5h):   1%  resets in 4h 59m\n"
            "       Codex (7d):   0%  resets in 6d 23h",
        )
        self.assertEqual(payload["class"], "")

    def test_codex_payload_renders_regular_countdown_and_spark_item_when_exhausted(self):
        module = load_module()
        module.countdown = lambda reset_at: "2.9h"
        data = copy.deepcopy(CODEX_TWO_ACCOUNT_RESPONSE)
        first_account_rows = data["providers"][0]["rows"]
        first_account_rows[0]["pct_used"] = 100
        first_account_rows[0]["is_exhausted"] = True
        first_account_rows[0]["time_until_reset"] = "in 2h 56m"
        first_account_rows[1]["pct_used"] = 43
        first_account_rows[1]["time_until_reset"] = "in 6d 16h"

        payload = module.render_waybar_payload("codex", data)

        self.assertEqual(
            payload["text"],
            "<span color='#f07178'>2.9h</span>"
            "<span color='#3e4b59'> </span>"
            "<span color='#ffb454'>⚡</span>"
            "<span color='#aad94c'>0</span>"
            "<span color='#3e4b59'>/</span>"
            "<span color='#aad94c' size='smaller'>0</span>"
            "<span color='#3e4b59'> | </span>"
            "<span color='#aad94c'>1</span>"
            "<span color='#3e4b59'>/</span>"
            "<span color='#aad94c' size='smaller'>0</span>",
        )
        self.assertIn("Codex (5h): 100%  resets in 2h 56m", payload["tooltip"])
        self.assertIn("Codex Spark (5h):   0%  resets in 4h 59m", payload["tooltip"])
        self.assertEqual(payload["class"], "critical")

    def test_codex_payload_shows_banked_reset_count_marked_green_when_one_applies(self):
        module = load_module()
        data = copy.deepcopy(CODEX_TWO_ACCOUNT_RESPONSE)
        data["providers"][0]["saved_resets"] = {"available_count": 2, "applicable_now_count": 1, "usage_url": CODEX_USAGE_URL}
        data["providers"][1]["saved_resets"] = {"available_count": 1, "applicable_now_count": 0, "usage_url": CODEX_USAGE_URL}

        payload = module.render_waybar_payload("codex", data)

        first, second = payload["text"].split("<span color='#3e4b59'> | </span>")
        self.assertTrue(first.endswith("<span color='#3e4b59'> </span><span color='#aad94c'>↺2</span>"))
        self.assertTrue(second.endswith("<span color='#3e4b59'> </span><span color='#3e4b59'>↺1</span>"))
        self.assertIn(
            "  Codex Spark (7d):   0%  resets in 6d 23h\n  Saved resets: 2\n\nCodex - zack",
            payload["tooltip"],
        )
        self.assertTrue(payload["tooltip"].endswith("  Saved resets: 1"))

    def test_claude_payload_lists_empty_saved_reset_inventory_only_in_tooltip(self):
        module = load_module()
        data = {
            "providers": [{
                "provider": "claude",
                "display_name": "Claude Code",
                "status": "ok",
                "account": "default",
                "rows": [
                    {"identifier": "Claude (weekly)", "pct_used": 8,
                     "reset_at": "2026-11-11T05:00:00Z", "is_exhausted": False,
                     "time_until_reset": "in 5d 14h", "model": None},
                ],
                "saved_resets": {"available_count": 0, "applicable_now_count": 0, "usage_url": "https://claude.ai/settings/usage"},
            }],
        }

        payload = module.render_waybar_payload("claude", data)

        self.assertEqual(payload["text"], "<span color='#aad94c'>8</span>")
        self.assertTrue(payload["tooltip"].endswith("  Saved resets: 0"))

    def test_claude_payload_text_is_usage_fable_console_duet(self):
        module = load_module()
        data = {
            "providers": [
                {
                    "provider": "claude",
                    "display_name": "Claude Code",
                    "status": "ok",
                    "account": "default",
                    "rows": [
                        {"identifier": "Claude (weekly)", "pct_used": 5,
                         "reset_at": "2026-12-23T04:59:59Z", "is_exhausted": False,
                         "time_until_reset": "in 6d 20h", "model": None},
                        {"identifier": "Claude (Fable)", "pct_used": 6,
                         "reset_at": "2026-12-23T04:59:59Z", "is_exhausted": False,
                         "time_until_reset": "in 6d 20h", "model": "Fable"},
                    ],
                    "saved_resets": {"available_count": 0, "applicable_now_count": 0, "usage_url": "https://claude.ai/settings/usage"},
                },
                {
                    "provider": "claude-console",
                    "display_name": "Claude Console",
                    "status": "ok",
                    "account": "default",
                    "rows": [
                        {"identifier": "Claude Console credits: $200.00 left", "pct_used": 0,
                         "reset_at": None, "is_exhausted": False,
                         "time_until_reset": "", "model": None},
                    ],
                    "metadata": {"currency": "USD", "balance": 200.0},
                },
                {
                    "provider": "claude-duet",
                    "display_name": "Claude Duet",
                    "status": "ok",
                    "account": "default",
                    "rows": [
                        {"identifier": "Claude Duet (Weekly): $431.63 of $500.00 left", "pct_used": 14,
                         "reset_at": "2026-12-23T05:00:00Z", "is_exhausted": False,
                         "time_until_reset": "in 6d 20h", "model": None},
                    ],
                    "metadata": {"currency": "USD", "balance": 431.626904},
                },
            ],
        }

        payload = module.render_waybar_payload("claude", data)

        self.assertEqual(
            payload["text"],
            "<span color='#aad94c'>5</span>"
            "<span color='#3e4b59'> | </span>"
            "<span color='#aad94c'>6</span>"
            "<span color='#3e4b59'> | </span>"
            "<span color='#aad94c'>$200</span>"
            "<span color='#3e4b59'> | </span>"
            "<span color='#aad94c'>$432</span>",
        )

    def test_claude_rate_limit_keeps_duet_and_explains_failures(self):
        module = load_module()
        data = {"providers": [
            {"provider": "claude", "status": "rate_limited", "rows": [],
             "errors": [{"type": "httperror", "message": "429 Too Many Requests"}]},
            {"provider": "claude-console", "status": "error", "rows": [],
             "errors": [{"type": "httperror", "message": "403 Forbidden"}]},
            {"provider": "claude-duet", "status": "ok", "metadata": {"balance": 0},
             "rows": [{"identifier": "Claude Duet (Weekly)", "pct_used": 100,
                       "time_until_reset": "in 1d"}]},
        ]}

        payload = module.render_waybar_payload("claude", data)

        self.assertEqual(re.sub("<[^>]+>", "", payload["text"]), "429 | $0")
        self.assertEqual(payload["class"], "critical")
        self.assertIn("429 Too Many Requests", payload["tooltip"])
        self.assertIn("403 Forbidden", payload["tooltip"])
        self.assertIn("Claude Duet (Weekly)", payload["tooltip"])

    def test_rack_cache_only_supplies_missing_claude_readings(self):
        module = load_module()
        live = {"providers": [
            {"provider": "claude", "status": "ok", "display_name": "Claude Code",
             "rows": [{"identifier": "Claude (Fable)", "pct_used": 90, "model": "Fable",
                       "is_exhausted": False, "time_until_reset": "in 1d"}]},
            {"provider": "claude-console", "status": "error", "rows": []},
            {"provider": "claude-duet", "status": "ok", "display_name": "Claude Duet",
             "metadata": {"balance": 0}, "rows": [{"identifier": "Claude Duet (Weekly)",
             "pct_used": 100, "time_until_reset": "in 1d"}]},
        ]}
        cached = copy.deepcopy(live)
        cached["captured_at"] = "2026-12-28T10:09:31.668484Z"
        cached["providers"][0]["rows"][0]["pct_used"] = 89
        cached["providers"][1] = {
            "provider": "claude-console", "status": "ok", "display_name": "Claude Console",
            "metadata": {"balance": 2.59}, "rows": [{"identifier": "Claude Console credits: $2.59 left"}],
        }

        reading = module.claude_reading(live, cached)
        text = module.render_waybar_payload("claude", reading)["text"]
        self.assertIn(">90</span>", text)
        self.assertIn(">$3</span>", text)
        self.assertIn(">$0</span>", text)
        self.assertTrue(reading["cache_note"].endswith(": claude-console"))
        self.assertEqual(live["providers"][1]["status"], "error")

    def test_claude_payload_marks_failed_console_balance(self):
        module = load_module()
        data = {
            "providers": [
                {
                    "provider": "claude",
                    "display_name": "Claude Code",
                    "status": "ok",
                    "account": "default",
                    "rows": [
                        {"identifier": "Claude (weekly)", "pct_used": 8,
                         "reset_at": "2026-11-11T05:00:00Z", "is_exhausted": False,
                         "time_until_reset": "in 5d 14h", "model": None},
                    ],
                },
                {
                    "provider": "claude-console",
                    "display_name": "Claude Console",
                    "status": "error",
                    "account": "user@example.com",
                    "rows": [],
                    "errors": [{"type": "HTTPError", "message": "403 Forbidden"}],
                },
            ],
        }

        payload = module.render_waybar_payload("claude", data)

        self.assertEqual(payload["text"], "<span color='#aad94c'>8</span>")
        self.assertTrue(payload["tooltip"].endswith("Claude Console: 403 Forbidden"))

    def test_click_opens_usage_page_only_for_accounts_whose_reset_applies(self):
        module = load_module()
        data = copy.deepcopy(CODEX_TWO_ACCOUNT_RESPONSE)
        data["providers"][0]["saved_resets"] = {"available_count": 1, "applicable_now_count": 0, "usage_url": CODEX_USAGE_URL}
        data["providers"][1]["saved_resets"] = {"available_count": 0, "applicable_now_count": 0, "usage_url": CODEX_USAGE_URL}

        self.assertEqual(module.applicable_usage_urls("codex", data), [])

        data["providers"][1]["saved_resets"] = {"available_count": 1, "applicable_now_count": 1, "usage_url": CODEX_USAGE_URL}

        self.assertEqual(module.applicable_usage_urls("codex", data), [CODEX_USAGE_URL])


if __name__ == "__main__":
    unittest.main()
