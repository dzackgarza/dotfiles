import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: drawer
    required property var bar
    readonly property string page: Desktop.page
    readonly property bool center: page==="calendar"
    readonly property var titles: ({control:"Control center", usage:"Usage limits", projects:"Active repos",
        notifications:"Notifications", battery:"Battery history", calendar:"Calendar"})
    readonly property bool presented: !!titles[page] && Desktop.display === bar.screen
    visible: presented
    WlrLayershell.namespace: "quickshell-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Desktop.pinned ? WlrKeyboardFocus.None : WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; right: !drawer.center }
    margins { top: 44; right: 8 }
    implicitWidth: Math.min(screen.width-16, page==="battery" ? 790 : page==="calendar" ? 390 :
                           page==="projects" ? 710 : page==="notifications" ? 450 : 550)
    implicitHeight: Math.min(screen.height-62, body.implicitHeight + header.height + 41)
    color: "transparent"
    HyprlandFocusGrab {
        windows: [drawer, drawer.bar]
        active: drawer.presented && !Desktop.pinned
        onCleared: if (!Desktop.pinned && drawer.presented) Qt.callLater(Desktop.close)
    }
    Rectangle {
        anchors.fill: parent
        radius: 21
        color: Theme.base
        border.color: Theme.edge
        focus: true
        Keys.onEscapePressed: Desktop.close()
        Keys.onPressed: event => {
            if (drawer.page === "notifications" && event.key === Qt.Key_Delete && Alerts.items.length)
                Alerts.items[0].dismiss()
        }
        RowLayout {
            id: header
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 15 }
            spacing: 6
            Pill {
                visible: drawer.page !== "control"
                text: ""
                tip: "Control center"
                onClicked: Desktop.open("control",drawer.screen)
            }
            Label {
                Layout.fillWidth: true
                font.pixelSize: 18
                font.bold: true
                text: drawer.titles[drawer.page] ?? ""
            }
            Pill { text: "󰓅"; visible: drawer.page!=="usage"; tip: "Usage limits"; onClicked: Desktop.open("usage",drawer.screen) }
            Pill { text: ""; visible: drawer.page!=="projects"; tip: "Projects"; onClicked: Desktop.open("projects",drawer.screen) }
            Pill { text: "󰐃"; active: Desktop.pinned; tip: "Keep open"; onClicked: Desktop.pinned=!Desktop.pinned }
            Pill { text: ""; tip: "Close"; onClicked: Desktop.close() }
        }
        Flickable {
            id: flick
            anchors { top: header.bottom; topMargin: 13; bottom: parent.bottom; bottomMargin: 13; left: parent.left; right: parent.right }
            clip: true
            contentHeight: body.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            Controls.ScrollBar.vertical: Controls.ScrollBar {}
            Loader {
                id: body
                x: 14
                width: parent.width - 28
                active: drawer.presented
                source: ({control:"ControlsView.qml",projects:"Projects.qml",usage:"UsageView.qml",
                         battery:"BatteryView.qml",notifications:"Inbox.qml",calendar:"CalendarView.qml"})[drawer.page] ?? ""
                onLoaded: flick.contentY=0
            }
        }
    }
}
