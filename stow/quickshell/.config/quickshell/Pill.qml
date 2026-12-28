import QtQuick
import QtQuick.Controls as Controls

Rectangle {
    id: root
    property alias text: caption.text
    property alias size: caption.font.pixelSize
    property alias ink: caption.color
    property string tip: ""
    property int pad: 9
    property color fill: Theme.surface
    property bool active: false
    property alias hovered: hit.containsMouse
    property alias rich: caption.textFormat
    signal clicked()
    signal rightClick()
    signal middle()
    signal scroll(int steps)
    signal extra(int button)
    implicitHeight: 27
    implicitWidth: caption.implicitWidth + pad * 2
    radius: Math.min(height / 2, 11)
    opacity: enabled ? 1 : 0.45
    color: hit.pressed ? Theme.edge : hit.containsMouse ? Theme.raised : active ? "#35534b" : fill
    Behavior on color { ColorAnimation { duration: 95 } }
    Label {
        id: caption
        anchors.fill: parent
        anchors.leftMargin: root.pad
        anchors.rightMargin: root.pad
        horizontalAlignment: Text.AlignHCenter
    }
    MouseArea {
        id: hit
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton | Qt.BackButton | Qt.ForwardButton
        onClicked: e => {
            if (e.button === Qt.RightButton) root.rightClick()
            else if (e.button === Qt.MiddleButton) root.middle()
            else if (e.button === Qt.LeftButton) root.clicked()
            else root.extra(e.button)
        }
        onWheel: e => {
            if (e.angleDelta.y) root.scroll(Math.sign(e.angleDelta.y))
        }
        Controls.ToolTip.visible: containsMouse && root.tip.length > 0
        Controls.ToolTip.delay: 300
        Controls.ToolTip.text: root.tip
    }
}
