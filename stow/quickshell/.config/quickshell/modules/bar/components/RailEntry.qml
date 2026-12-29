pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import "root:/widgets"
import "root:/services"
import "root:/config"

Item {
    id: entry
    property string glyph
    property string image
    property string value
    property bool compact
    property bool interactive: true
    property string tip
    property color ink: Colours.palette.m3primary
    default property alias content: interactions.data
    implicitWidth: Config.bar.sizes.innerHeight + Appearance.padding.small * 2
    implicitHeight: (entry.compact ? 21 : 26) + (value ? caption.implicitHeight + 2 : 0)
    MaterialIcon {
        anchors.horizontalCenter: parent.horizontalCenter
        text: entry.glyph
        visible: !!text
        color: entry.ink
        font.pointSize: entry.compact ? 12 : 14
    }
    Image {
        anchors.horizontalCenter: parent.horizontalCenter
        source: entry.image
        visible: !!entry.image
        sourceSize: Qt.size(17,17)
    }
    StyledText {
        id: caption
        width: parent.width - 2
        horizontalAlignment: Text.AlignHCenter
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 9
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        text: entry.value
        color: entry.ink
        font.pointSize: entry.value.endsWith("%") ? 7 : 8
        font.weight: 600
    }
    Item {
        id: interactions
        anchors.fill: parent
        HoverHandler { id: hover; cursorShape: entry.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor }
        Controls.ToolTip.visible: hover.hovered && !!entry.tip
        Controls.ToolTip.text: entry.tip
        Controls.ToolTip.delay: 260
    }
}
