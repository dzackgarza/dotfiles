#!/usr/bin/env python3
"""Waybar notification indicator backed by the Quickshell desktop."""

import json
import subprocess
import sys


BELL = "󰂚"
BELL_OFF = "󰂛"
GREEN, YELLOW, RED = "#aad94c", "#ffb454", "#f07178"
ACTIVE_MIN, ACTIVE_MAX = 1, 100


def _count(text: str) -> int:
    return int(text) if text.isdecimal() else 0


def _rgb(color: str) -> tuple[int, int, int]:
    return tuple(int(color[index : index + 2], 16) for index in (1, 3, 5))


def _mix(start: str, end: str, ratio: float) -> str:
    channels = [
        int(start_channel + (end_channel - start_channel) * ratio)
        for start_channel, end_channel in zip(_rgb(start), _rgb(end))
    ]
    return "#" + "".join(f"{channel:02x}" for channel in channels)


def _severity(count: int) -> str:
    if count <= 0:
        return GREEN
    if count >= ACTIVE_MAX:
        return RED

    ratio = (count - ACTIVE_MIN) / (ACTIVE_MAX - ACTIVE_MIN)
    return _mix(YELLOW, RED, ratio)


def render_payload(status: dict) -> dict:
    text = str(status.get("text") or "").strip()
    count_value = _count(text)
    color = _severity(count_value)
    alt = str(status.get("alt") or "")
    css_class = status.get("class") or alt or "none"
    dnd = "dnd" in alt or "dnd" in str(css_class)
    icon = BELL_OFF if dnd else BELL
    count = ""
    if count_value > 0:
        count = f"<span foreground='{color}' size='x-small' rise='4500'>{count_value}</span>"
    return {
        "text": f"<span foreground='{color}'>{icon}</span>{count}",
        "tooltip": status.get("tooltip") or "Notifications",
        "class": css_class,
    }


def main() -> None:
    raw = subprocess.check_output(["qs", "ipc", "call", "desktop", "status"], timeout=3)
    status = json.loads(raw)
    count = status["notifications"]
    alt = ("dnd-" if status["quiet"] else "") + ("notification" if count else "none")
    payload = {"text": str(count), "tooltip": f"{count} Notifications", "alt": alt, "class": alt}
    if "--plain" not in sys.argv:
        payload.update(render_payload(payload))
    print(json.dumps(payload))


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(json.dumps({"text": "󰂚!", "tooltip": str(exc), "class": "critical"}))
        sys.exit(1)
