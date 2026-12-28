import "root:/widgets"
import "root:/services"
import "root:/config"
import QtQuick
import QtQuick.Controls as Controls
import "root:/" as Laptop

Column {
    id: root

    property color colour: Colours.palette.m3tertiary

    spacing: Appearance.spacing.small
    HoverHandler { id: hover }
    Controls.ToolTip.visible: hover.hovered
    Controls.ToolTip.text: Time.format("dddd, MMMM d yyyy  hh:mm t")
    TapHandler {
        onTapped: {
            if (Laptop.Desktop.yearView)
                Laptop.Desktop.yearView = false
            else
                Laptop.Desktop.toggle("dashboard")
        }
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: { Laptop.Desktop.open("dashboard"); Laptop.Desktop.yearView = !Laptop.Desktop.yearView }
    }
    WheelHandler { onWheel: e => { Laptop.Desktop.month-=Math.sign(e.angleDelta.y)*(Laptop.Desktop.yearView ? 12 : 1); Laptop.Desktop.open("dashboard") } }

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
