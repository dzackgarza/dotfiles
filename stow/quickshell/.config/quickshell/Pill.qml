import QtQuick
import "root:/widgets"
import QtQuick.Controls as Controls

StyledRect {
    id: root
    property alias text: caption.text
    property alias size: caption.font.pointSize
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
    color: hit.pressed ? Theme.edge : hit.containsMouse ? Theme.raised : active ? Theme.raised : fill
    Behavior on color { ColorAnimation { duration: 95 } }
    Label {
        id: caption
        anchors.fill: parent
        anchors.leftMargin: root.pad
        anchors.rightMargin: root.pad
        horizontalAlignment: Text.AlignHCenter
    }
    StateLayer {
        id: hit
        radius: root.radius
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton | Qt.BackButton | Qt.ForwardButton
        function onClicked(e): void {
            if (e.button === Qt.RightButton) root.rightClick()
            else if (e.button === Qt.MiddleButton) root.middle()
            else if (e.button === Qt.LeftButton) root.clicked()
            else root.extra(e.button)
        }

        Controls.ToolTip.visible: containsMouse && root.tip.length > 0
        Controls.ToolTip.delay: 300
        Controls.ToolTip.text: root.tip
    }
}
