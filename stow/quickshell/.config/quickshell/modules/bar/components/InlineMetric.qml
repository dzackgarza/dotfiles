pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import "root:/widgets"
import "root:/services"
import "root:/config"

Item {
    id: rate
    required property string glyph
    required property string tip
    required property string value
    property bool interactive: false
    required property int band
    readonly property color ink: {
        switch (band) {
        case 0: return Colours.palette.m3success
        case 1: return Colours.palette.green
        case 2: return Colours.palette.m3primary
        case 3: return Colours.palette.m3tertiary
        case 4: return Colours.palette.m3error
        default: return Colours.palette.m3outline
        }
    }
    implicitWidth: Config.bar.sizes.innerHeight + Appearance.padding.small * 2
    implicitHeight: 15

    MaterialIcon {
        id: icon
        anchors.left: parent.left
        anchors.leftMargin: 1
        anchors.verticalCenter: parent.verticalCenter
        text: rate.glyph
        font.pointSize: 8
        color: rate.ink
    }
    StyledText {
        anchors.left: icon.right
        anchors.leftMargin: 1
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignRight
        font.pointSize: 7
        font.weight: 600
        color: rate.ink
        text: rate.value
    }
    HoverHandler { id: hover; cursorShape: rate.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor }
    Controls.ToolTip.visible: hover.hovered
    Controls.ToolTip.delay: 260
    Controls.ToolTip.text: rate.tip
}
