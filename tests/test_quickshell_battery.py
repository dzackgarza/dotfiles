import importlib.util
import json
import sqlite3
from pathlib import Path

import pytest


SCRIPT = Path(__file__).resolve().parents[1] / "stow/systemd/.local/libexec/battery-forecast.py"
spec = importlib.util.spec_from_file_location("battery", SCRIPT)
battery = importlib.util.module_from_spec(spec)
spec.loader.exec_module(battery)


class History:
    def GetHistory(self, kind, seconds, resolution):
        if kind == "charge":
            return [(1000, 75, 2), (1060, 74, 2), (1120, 76, 1)]
        return [(1001, 30, 2), (1110, 10, 2)]


def test_history_uses_only_past_readings_in_matching_state():
    assert list(battery.bootstrap(History())) == [
        (1000, 0, 75, 0), (1060, 2, 74, 30), (1120, 0, 76, 0)
    ]


def test_model_resumes_scores_frozen_predictions_and_learns(tmp_path):
    path = tmp_path / "battery.sqlite3"
    for minute in range(31):
        with sqlite3.connect(path) as db:
            result = battery.sample(db, History() if not minute else None,
                                    (2000 + 60 * minute, 2, 80 - minute, 24), 50)
            if minute == 0:
                assert result["minutes"] == 100
            if minute < 10:
                assert "live" not in result
            if minute == 10:
                assert result["live"]["error"] == pytest.approx(-2)
                assert result["timing"]["mae"] == pytest.approx(2.5)
    assert result["live"]["mae"] < result["live"]["baseline"]
    assert result["timing"]["mae"] < result["timing"]["baseline"]
    assert result["minutes"] == pytest.approx(50, abs=2)
    assert db.execute("SELECT predicted,actual,residual FROM readings WHERE stamp=2000").fetchone() == (72, 70, -2)


@pytest.mark.parametrize("gap, mode", [(60, 1), (60, 4), (200, 2)])
def test_interrupted_windows_are_never_scored(gap, mode):
    db = sqlite3.connect(":memory:")
    for minute in range(10):
        battery.sample(db, History(), (2000 + minute * 60, 2, 70 - minute, 30), 50)
    result = battery.sample(db, None, (2540 + gap, mode, 60, 30), 50)
    assert db.execute("SELECT count(actual) FROM readings").fetchone()[0] == 0
    assert db.execute("SELECT count(actual) FROM timing").fetchone()[0] == 0
    if mode != 2:
        assert result["minutes"] == 0
    state = json.loads(db.execute("SELECT state FROM model").fetchone()[0])
    assert not state["2"]["errors"]


def test_charging_near_ceiling_and_zero_draw_have_no_eta():
    db = sqlite3.connect(":memory:")
    for minute, (mode, level, watts) in enumerate([(1, 99, 0.1), (4, 100, 0), (2, 85, 0)]):
        result = battery.sample(db, History(), (2000 + minute * 60, mode, level, watts), 50)
        assert (result["minutes"], result["forecast"]) == (0, [])


def test_service_publishes_completed_samples_without_shell(tmp_path, monkeypatch):
    class Device(History):
        def GetHistory(self, kind, seconds, resolution):
            if seconds == battery.DAY:
                return [(2000, 70, 2)]
            return super().GetHistory(kind, seconds, resolution)

    info = dict(EnergyFull=50, EnergyEmpty=0, Energy=35, EnergyRate=30,
                State=2, Vendor="test", Model="test", Serial="1", NativePath="BAT0")
    monkeypatch.setattr(battery, "battery", lambda: (Device(), info))
    monkeypatch.setattr(Path, "home", lambda: tmp_path)
    monkeypatch.setattr(battery.os, "umask", lambda mask: None)
    directory = tmp_path / ".local/state/quickshell"
    snapshot = directory / "battery-forecast.json"
    for stamp in (2000, 2030):
        monkeypatch.setattr(battery.time, "time", lambda now=stamp: now)
        battery.main()
        data = json.loads(snapshot.read_text())
        assert data["stamp"] == stamp
        assert data["history"] == [[2000, 70, 2]]
        assert data["minutes"] == 70
        assert data["forecast"][-1][0] == stamp + 600
    with sqlite3.connect(next(directory.glob("battery-*.sqlite3"))) as db:
        assert db.execute("SELECT count(*) FROM readings WHERE replay=0").fetchone()[0] == 2
    monkeypatch.setattr(battery, "battery", lambda: (None, None))
    battery.main()
    assert json.loads(snapshot.read_text()) == {}
