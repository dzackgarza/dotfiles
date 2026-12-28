import QtQuick
import QtQuick.Layouts
import "root:/widgets"

StyledRect {
    default property alias content: layout.data
    Layout.fillWidth: true
    implicitHeight: layout.implicitHeight + 26
    color: Theme.surface
    radius: 17
    ColumnLayout {
        id: layout
        x: 14
        y: 13
        width: parent.width - 28
        spacing: 9
    }
}
