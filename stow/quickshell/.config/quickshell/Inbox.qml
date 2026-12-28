import QtQuick
import QtQuick.Layouts

ColumnLayout {
    spacing: 9
    RowLayout {
        Layout.fillWidth: true
        Pill {
            text: Alerts.quiet ? "󰂛  Do not disturb" : "󰂚  Alerts on"
            active: Alerts.quiet
            onClicked: Alerts.toggleQuiet()
        }
        Item { Layout.fillWidth: true }
        Pill { text: "Dismiss all  "+Alerts.items.length; enabled: Alerts.items.length>0; onClicked: Alerts.clear() }
    }
    Label { visible: Alerts.items.length === 0; text: "No notifications"; color: Theme.subtle; Layout.margins: 12 }
    Repeater {
        model: Alerts.items
        AlertCard { required property var modelData; note: modelData }
    }
}
