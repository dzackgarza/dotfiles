import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: window
    anchors { top: true; right: true }
    margins { top: 45; right: 10 }
    WlrLayershell.namespace: "quickshell-toasts"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    visible: Alerts.popups.length > 0 && (Hyprland.focusedMonitor?.name === screen.name || !Hyprland.focusedMonitor)
    implicitWidth: 386
    implicitHeight: Math.min(screen.height - 65, stack.implicitHeight)
    color: "transparent"
    ColumnLayout {
        id: stack
        width: parent.width
        spacing: 6
        Repeater {
            model: Alerts.popups
            AlertCard {
                required property var modelData
                note: modelData
                compact: true
                border.width: 1
                border.color: Theme.edge
            }
        }
    }
}
