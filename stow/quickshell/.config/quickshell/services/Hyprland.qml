pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick

Singleton {
    id: root

    readonly property var toplevels: Hyprland.toplevels
    readonly property var workspaces: Hyprland.workspaces
    readonly property var monitors: Hyprland.monitors
    property bool waitingForFocus: true
    readonly property HyprlandToplevel activeToplevel: Hyprland.activeToplevel ?? (waitingForFocus
        ? toplevels.values.find(t => t.workspace?.id === focusedWorkspace?.id && t.lastIpcObject.focusHistoryID === 0) ?? null
        : null)
    readonly property HyprlandWorkspace focusedWorkspace: Hyprland.focusedWorkspace
    readonly property HyprlandMonitor focusedMonitor: Hyprland.focusedMonitor
    readonly property int activeWsId: focusedWorkspace?.id ?? 1

    function dispatch(request: string): void {
        Hyprland.dispatch(request);
    }

    Timer {
        id: focusRefresh
        interval: 1000
        running: true
        repeat: true
        onTriggered: Hyprland.refreshMonitors()
    }

    Connections {
        target: Hyprland

        function onRawEvent(event: HyprlandEvent): void {
            focusRefresh.restart()
            if (event.name === "activewindowv2") root.waitingForFocus = false
            if (event.name.endsWith("v2"))
                return;

            if (event.name.includes("mon"))
                Hyprland.refreshMonitors();
            else if (event.name.includes("workspace"))
                Hyprland.refreshWorkspaces();
            else
                Hyprland.refreshToplevels();
        }
    }
}
