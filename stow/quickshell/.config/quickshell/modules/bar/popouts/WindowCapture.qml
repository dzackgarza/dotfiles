pragma ComponentBehavior: Bound

import "root:/widgets"
import "root:/services"
import "root:/config"
import Quickshell.Wayland
import QtQuick

Rectangle {
    id: root
    required property var client
    property bool live: false
    radius: Appearance.rounding.small
    color: Colours.palette.m3surfaceContainerHighest
    clip: true

    MaterialIcon {
        anchors.centerIn: parent
        visible: !view.hasContent
        text: "web_asset"
        color: Colours.palette.m3onSurfaceVariant
    }

    ScreencopyView {
        id: view
        anchors.centerIn: parent
        captureSource: root.visible ? root.client?.wayland ?? null : null
        live: root.live && root.visible
        constraintSize.width: Math.max(1, root.width)
        constraintSize.height: Math.max(1, root.height)
    }
}
