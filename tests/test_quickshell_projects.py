import importlib.util
from pathlib import Path
from unittest.mock import Mock

import pytest


SCRIPT = Path(__file__).resolve().parents[1] / "stow/quickshell/.config/quickshell/scripts/projects.py"
spec = importlib.util.spec_from_file_location("quickshell_projects", SCRIPT)
projects = importlib.util.module_from_spec(spec)
spec.loader.exec_module(projects)


@pytest.fixture
def sources(monkeypatch, tmp_path):
    clock = Mock(return_value=10000)
    github = Mock(return_value={"owner/repo": 3})
    plans = Mock(return_value={"owner/repo": {"checkout": "/local", "activePlans": []}})
    monkeypatch.setattr(projects, "CACHE", tmp_path)
    monkeypatch.setattr(projects, "time", Mock(time=clock))
    monkeypatch.setattr(projects, "github", github)
    monkeypatch.setattr(projects, "local_plans", plans)
    return clock, github, plans


def test_warm_reopen_and_independent_plan_refresh(sources):
    clock, github, plans = sources
    first, = projects.snapshots()
    github.reset_mock()
    plans.reset_mock()
    assert list(projects.snapshots()) == [first]
    plans.assert_not_called()
    clock.return_value += projects.PLANS_TTL
    plans.return_value["owner/repo"]["activePlans"] = [{"title": "New plan"}]
    cached, current = projects.snapshots()
    assert cached == first
    assert current["rows"][0]["activePlans"] == [{"title": "New plan"}]
    github.assert_not_called()


def test_expired_data_is_delivered_before_network_and_survives_failure(sources):
    clock, github, plans = sources
    first, = projects.snapshots()
    clock.return_value += projects.GITHUB_TTL
    github.reset_mock()
    github.side_effect = OSError("offline")
    stream = projects.snapshots()
    assert next(stream) == first
    github.assert_not_called()
    fallback = next(stream)
    assert fallback["error"] and fallback["rows"] == first["rows"]
    assert fallback["updated"] == first["updated"]
    github.side_effect = None
    github.return_value = {"owner/repo": 4}
    plans.reset_mock()
    cached, recovered = projects.snapshots()
    assert cached["rows"] == first["rows"]
    assert recovered["rows"][0]["issues"] == 4
    assert not recovered["error"]
    plans.assert_not_called()


def test_manual_refresh_replaces_both_fresh_sources(sources):
    clock, github, plans = sources
    first, = projects.snapshots()
    github.return_value = {"owner/new": 1}
    plans.return_value = {"owner/new": {"checkout": "/new", "activePlans": []}}
    cached, updated = projects.snapshots(force=True)
    assert cached == first
    assert updated["rows"] == [dict(name="owner/new", issues=1, checkout="/new", activePlans=[])]
    assert list(projects.snapshots()) == [updated]


def test_cold_failure_and_corrupt_plan_cache(sources):
    clock, github, plans = sources
    github.side_effect = OSError("offline")
    failure, = projects.snapshots()
    assert failure["error"] and not failure["updated"]
    github.side_effect = None
    saved, = projects.snapshots()
    (projects.CACHE / "plans.json").write_text("{")
    github.reset_mock()
    assert list(projects.snapshots()) == [saved]
    github.assert_not_called()


def test_vault_outage_keeps_the_previous_repository_list(sources):
    clock, github, plans = sources
    saved, = projects.snapshots()
    github.return_value = {"owner/different": 7}
    plans.side_effect = OSError("vault unavailable")
    cached, failed = projects.snapshots(force=True)
    assert cached == saved
    assert failed["error"] and failed["rows"] == saved["rows"]
    assert list(projects.snapshots()) == [saved]
