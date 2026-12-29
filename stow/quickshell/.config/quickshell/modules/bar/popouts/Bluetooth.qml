import "root:/widgets"
import "root:/services"
import "root:/config"
import QtQuick

Column {
    id: root

    spacing: Appearance.spacing.normal

    StyledText {
        text: qsTr("Bluetooth %1").arg(Bluetooth.powered ? "enabled" : "disabled")
    }

    StyledText {
        text: Bluetooth.devices.some(d => d.connected) ? qsTr("Connected to: %1").arg(Bluetooth.devices.filter(d => d.connected).map(d => d.name).join(", ")) : qsTr("No devices connected")
    }

    StyledText {
        text: qsTr("Click to manage devices · Right-click for power controls")
    }
}
