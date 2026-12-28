import QtQuick
import QtQuick.Layouts

Rectangle {
    id: meter
    property real value
    property color accent: Theme.aqua
    Layout.fillWidth: true
    implicitHeight: 5
    radius: height / 2
    color: Theme.edge
    Rectangle {
        height: parent.height
        width: parent.width * Math.max(0, Math.min(1, meter.value))
        radius: height / 2
        color: meter.accent
        Behavior on width { NumberAnimation { duration: 160 } }
    }
}
