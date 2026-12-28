import QtQuick

Flickable {
    id: panel
    required property string viewName
    implicitWidth: 830
    implicitHeight: Math.min(680, Math.max(160, page.implicitHeight))
    contentHeight: page.implicitHeight
    flickableDirection: Flickable.VerticalFlick
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    Loader {
        id: page
        width: panel.width
        source: "root:/" + panel.viewName + ".qml"
    }
}
