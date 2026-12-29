import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: badge
    readonly property var w: Desktop.active
    readonly property var m: Desktop.metrics
    readonly property var mon: Hyprland.monitorFor(screen)
    visible: (Desktop.page !== "storage" || Desktop.display !== screen) && !!w?.pid && !w.fullscreen && w.monitor === mon?.id && w.pid === m.pid && !!m.rss
    anchors { top: true; right: true }
    WlrLayershell.namespace: "quickshell-window-stats"
    exclusionMode: ExclusionMode.Ignore
    margins.top: Math.max(0, (w?.at?.[1] ?? 0) - screen.y + 6)
    margins.right: Math.max(0, screen.width + screen.x - (w?.at?.[0] ?? 0) - (w?.size?.[0] ?? 0) + 6)
    implicitWidth: label.implicitWidth + 14
    implicitHeight: 20
    color: "transparent"
    mask: Region {}
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Theme.base, 0.86)
        radius: 6
        Label {
            id: label
            anchors.centerIn: parent
            text: Theme.bytes(badge.m.rss ?? 0)+" GB   "+(badge.m.load == null ? "…" : Math.round(badge.m.load)+"%")
            color: Theme.subtle
            font.pointSize: 9
        }
    }
}
