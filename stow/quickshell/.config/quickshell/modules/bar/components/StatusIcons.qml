import "root:/widgets"
import "root:/services"
import "root:/utils"
import "root:/config"
import Quickshell
import Quickshell.Services.UPower
import QtQuick
import "root:/" as Laptop

Item {
    id: root

    property color colour: Colours.palette.m3secondary

    readonly property Item network: network
    readonly property real bs: bluetooth.y
    readonly property real be: repeater.count > 0 ? devices.y + devices.implicitHeight : bluetooth.y + bluetooth.implicitHeight
    readonly property Item battery: battery

    clip: true
    implicitWidth: Math.max(network.implicitWidth, bluetooth.implicitWidth, devices.implicitWidth, battery.implicitWidth)
    implicitHeight: network.implicitHeight + bluetooth.implicitHeight + bluetooth.anchors.topMargin + (repeater.count > 0 ? devices.implicitHeight + devices.anchors.topMargin : 0) + battery.implicitHeight + battery.anchors.topMargin

    MaterialIcon {
        id: network

        animate: true
        text: Network.icon
        color: root.colour

        anchors.horizontalCenter: parent.horizontalCenter

        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler {
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onTapped: {
                if (TrayEntries.networkApplet?.hasMenu) connections.open()
                else Laptop.Desktop.toggle("control")
            }
        }
        QsMenuAnchor {
            id: connections
            menu: TrayEntries.networkApplet?.menu ?? null
            anchor.item: network
            anchor.edges: Edges.Right
            anchor.gravity: Edges.Right
        }
    }

    MaterialIcon {
        id: bluetooth

        anchors.horizontalCenter: network.horizontalCenter
        anchors.top: network.bottom
        anchors.topMargin: Appearance.spacing.smaller / 2

        animate: true
        text: Bluetooth.powered ? "bluetooth" : "bluetooth_disabled"
        color: root.colour
    }

    Column {
        id: devices

        anchors.horizontalCenter: bluetooth.horizontalCenter
        anchors.top: bluetooth.bottom
        anchors.topMargin: Appearance.spacing.smaller / 2

        spacing: Appearance.spacing.smaller / 2

        Repeater {
            id: repeater

            model: ScriptModel {
                values: Bluetooth.devices.filter(d => d.connected)
            }

            MaterialIcon {
                required property var modelData

                animate: true
                text: Icons.getBluetoothIcon(modelData.icon)
                color: root.colour
                fill: 1
            }
        }
    }

    Column {
        id: battery
        readonly property color ink: Laptop.Desktop.discharging && Laptop.Desktop.percent <= 20
            ? Colours.palette.m3error : root.colour

        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Laptop.Desktop.toggle("battery") }

        anchors.horizontalCenter: devices.horizontalCenter
        anchors.top: repeater.count > 0 ? devices.bottom : bluetooth.bottom
        anchors.topMargin: Appearance.spacing.smaller / 2

        MaterialIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            animate: true
            text: {
                if (!UPower.displayDevice.isLaptopBattery) {
                    if (PowerProfiles.profile === PowerProfile.PowerSaver)
                        return "energy_savings_leaf";
                    if (PowerProfiles.profile === PowerProfile.Performance)
                        return "rocket_launch";
                    return "balance";
                }

                const perc = UPower.displayDevice.percentage;
                const charging = Laptop.Desktop.charging;
                if (perc === 1)
                    return charging ? "battery_charging_full" : "battery_full";
                let level = Math.floor(perc * 7);
                if (charging && (level === 4 || level === 1))
                    level--;
                return charging ? `battery_charging_${(level + 3) * 10}` : `battery_${level}_bar`;
            }
            color: battery.ink
            fill: 1
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: UPower.displayDevice.isLaptopBattery
            text: Laptop.Desktop.percent + "%"
            color: battery.ink
            font.pointSize: 9
            font.weight: Font.DemiBold
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: UPower.displayDevice.isLaptopBattery
            text: Laptop.Desktop.etaShort
            color: battery.ink
            font.pointSize: 8
            font.family: Appearance.font.family.mono
        }
    }

    Behavior on implicitWidth {
        NumberAnimation {
            duration: Appearance.anim.durations.normal
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Appearance.anim.curves.emphasized
        }
    }

    Behavior on implicitHeight {
        NumberAnimation {
            duration: Appearance.anim.durations.normal
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Appearance.anim.curves.emphasized
        }
    }
}
