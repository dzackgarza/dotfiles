import QtQuick
import "root:/widgets"

StyledText {
    color: Theme.ink
    font.family: Theme.face
    font.pointSize: 11
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
    elide: Text.ElideRight
}
