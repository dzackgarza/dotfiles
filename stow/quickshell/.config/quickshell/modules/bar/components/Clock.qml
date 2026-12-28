import "root:/widgets"
import "root:/services"
import "root:/config"
import QtQuick
import "root:/" as Laptop

Column {
    id: root

    property color colour: Colours.palette.m3tertiary

    spacing: Appearance.spacing.small
    MouseArea {
        anchors.fill: parent
        z: 1
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => {
            if (e.button === Qt.LeftButton) Laptop.Desktop.launch(["gnome-calendar"])
            else { Laptop.Desktop.month=0; Laptop.Desktop.toggle("dashboard") }
        }
        onWheel: e => { Laptop.Desktop.month-=Math.sign(e.angleDelta.y); Laptop.Desktop.open("dashboard") }
    }

    MaterialIcon {
        id: icon

        text: "calendar_month"
        color: root.colour

        anchors.horizontalCenter: parent.horizontalCenter
    }

    StyledText {
        id: text

        anchors.horizontalCenter: parent.horizontalCenter

        horizontalAlignment: StyledText.AlignHCenter
        text: Time.format("hh\nmm")
        font.pointSize: Appearance.font.size.smaller
        font.family: Appearance.font.family.mono
        color: root.colour
    }
}
