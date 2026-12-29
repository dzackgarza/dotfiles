"""Check both routes to notification ownership in the deployed Stow tree."""

import configparser
from pathlib import Path


def test_early_notification_activates_login_shell():
    package = Path(__file__).resolve().parents[1] / "stow/systemd"
    name = "org.freedesktop.Notifications"
    activation = configparser.ConfigParser(interpolation=None)
    activation.read(package / f".local/share/dbus-1/services/{name}.service")
    service = activation["D-BUS Service"]
    assert service["Name"] == name
    assert service["SystemdService"] == "quickshell.service"
    unit = configparser.ConfigParser(interpolation=None)
    unit.read(package / ".config/systemd/user" / service["SystemdService"])
    assert unit["Install"]["WantedBy"] == "hyprland-session.target"
    assert unit["Service"]["Type"] == "dbus"
    assert unit["Service"]["BusName"] == name
    assert unit["Service"]["ExecStart"].endswith("/.config/quickshell/shell.qml")
