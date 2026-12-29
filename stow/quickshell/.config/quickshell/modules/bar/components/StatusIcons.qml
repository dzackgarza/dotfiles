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

    clip: false
    implicitWidth: Math.max(network.implicitWidth, bluetooth.implicitWidth, devices.implicitWidth, battery.implicitWidth)
    implicitHeight: network.implicitHeight + bluetooth.implicitHeight + bluetooth.anchors.topMargin + (repeater.count > 0 ? devices.implicitHeight + devices.anchors.topMargin : 0) + battery.implicitHeight + battery.anchors.topMargin

    ConnectionIcon {
        id: network

        text: Network.icon
        glowing: !!Network.active
        powered: Network.wifiEnabled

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

    ConnectionIcon {
        id: bluetooth

        anchors.horizontalCenter: network.horizontalCenter
        anchors.top: network.bottom
        anchors.topMargin: Appearance.spacing.smaller / 2

        powered: Bluetooth.powered
        text: powered ? "bluetooth" : "bluetooth_disabled"
        glowing: powered && repeater.count > 0
    }

    Item {
        anchors.top: bluetooth.top
        anchors.bottom: repeater.count > 0 ? devices.bottom : bluetooth.bottom
        width: parent.width

        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Laptop.Desktop.launch(["blueman-manager"]) }
        TapHandler { acceptedButtons: Qt.RightButton; onTapped: Laptop.Desktop.toggle("control") }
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

            ConnectionIcon {
                required property var modelData

                text: Icons.getBluetoothIcon(modelData.icon)
                glowing: text === "headphones"
                idleColor: Colours.palette.green
                fill: 1
            }
        }
    }

    Column {
        id: battery
        readonly property color ink: {
            if (!UPower.displayDevice.isLaptopBattery) return root.colour
            const level = Laptop.Desktop.percent
            if (level <= 15) return Colours.palette.m3error
            if (level <= 30) return Colours.palette.m3tertiary
            if (level <= 60) return Colours.palette.m3primary
            return Colours.palette.green
        }

        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Laptop.Desktop.toggle("battery") }

        anchors.horizontalCenter: devices.horizontalCenter
        anchors.top: repeater.count > 0 ? devices.bottom : bluetooth.bottom
        anchors.topMargin: Appearance.spacing.smaller / 2

        ConnectionIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            idleColor: battery.ink
            glowColor: battery.ink
            glowing: UPower.displayDevice.isLaptopBattery && Laptop.Desktop.charging
            pulse: true
            text: {
                if (!UPower.displayDevice.isLaptopBattery) {
                    if (PowerProfiles.profile === PowerProfile.PowerSaver)
                        return "energy_savings_leaf";
                    if (PowerProfiles.profile === PowerProfile.Performance)
                        return "rocket_launch";
                    return "balance";
                }

                if (Laptop.Desktop.pluggedIn) return "power"
                const level = Math.floor(UPower.displayDevice.percentage * 7)
                return level >= 7 ? "battery_full" : `battery_${level}_bar`
            }
            fill: 1
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: UPower.displayDevice.isLaptopBattery
            text: Laptop.Desktop.percent + "%"
            color: root.colour
            font.pointSize: 8
            font.weight: Font.DemiBold
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: UPower.displayDevice.isLaptopBattery && text.length > 0
            text: Laptop.Desktop.etaShort
            color: root.colour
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
