pragma ComponentBehavior: Bound

import "root:/widgets"
import "root:/services"
import "root:/config"
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls as Controls

Item {
    id: root

    required property Item wrapper
    readonly property int workspaceId: wrapper.workspaceId
    readonly property var workspace: Hyprland.workspaces.values.find(w => w.id === workspaceId)
    readonly property var clients: wrapper.hasCurrent && !wrapper.isDetached ? workspace?.toplevels.values ?? [] : []
    readonly property int gap: Appearance.spacing.normal
    readonly property real previewWidth: Math.min(Config.bar.sizes.windowPreviewSize, wrapper.screen.width * 0.44)
    readonly property real listWidth: 148
    property var hovered
    readonly property var selected: clients.includes(hovered) ? hovered : clients[0] ?? null

    implicitWidth: clients.length ? listWidth + gap + previewWidth : 210
    implicitHeight: clients.length ? Math.min(wrapper.screen.height * 0.65,
        Math.max(330, heading.implicitHeight + gap + list.contentHeight)) : 62

    onWorkspaceIdChanged: {
        hovered = null
        list.positionViewAtBeginning()
    }

    function activate(client, button) {
        if (!client || !clients.includes(client)) return
        if (button === Qt.RightButton) {
            wrapper.inspect(client)
            return
        }
        const address = client.address
        if (!/^[0-9a-f]+$/i.test(address)) return
        wrapper.close()
        Hyprland.dispatch(`hl.dsp.focus({window="address:0x${address}"})`)
    }

    StyledText {
        id: heading
        text: qsTr("Workspace %1").arg(root.workspaceId)
        font.weight: Font.DemiBold
        color: Colours.palette.m3primary
    }

    StyledText {
        anchors.right: parent.right
        anchors.baseline: heading.baseline
        visible: root.clients.length > 0
        text: root.clients.length === 1 ? qsTr("1 window") : qsTr("%1 windows").arg(root.clients.length)
        color: Colours.palette.m3onSurfaceVariant
    }

    StyledText {
        anchors.bottom: parent.bottom
        visible: !root.clients.length
        text: qsTr("No windows")
        color: Colours.palette.m3onSurfaceVariant
    }

    ListView {
        id: list
        anchors.top: heading.bottom
        anchors.topMargin: root.gap
        anchors.bottom: parent.bottom
        width: root.listWidth
        clip: true
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        model: root.clients
        Controls.ScrollBar.vertical: Controls.ScrollBar {}

        delegate: Rectangle {
            id: tile
            required property var modelData
            width: list.width - 6
            height: 104
            radius: Appearance.rounding.small
            color: root.selected === modelData ? Colours.palette.m3primaryContainer : Colours.palette.m3surfaceContainer
            border.color: root.selected === modelData ? Colours.palette.m3primary : "transparent"

            WindowCapture {
                anchors.fill: parent
                anchors.margins: 5
                anchors.bottomMargin: 26
                client: tile.modelData
            }
            StyledText {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 5
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - 12
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: tile.modelData?.title || tile.modelData?.lastIpcObject.class || "—"
                font.pointSize: Appearance.font.size.smaller
                color: root.selected === tile.modelData ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
            }
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
                onHoveredChanged: if (hovered) root.hovered = tile.modelData
            }
            TapHandler {
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onTapped: (point, button) => root.activate(tile.modelData, button)
            }
        }
    }

    Column {
        id: details
        visible: !!root.selected
        anchors.left: list.right
        anchors.leftMargin: root.gap
        anchors.bottom: parent.bottom
        width: root.previewWidth
        spacing: 4

        StyledText {
            width: parent.width
            text: root.selected?.title || qsTr("Untitled")
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        StyledText {
            width: parent.width
            elide: Text.ElideMiddle
            text: (root.selected?.lastIpcObject.class || "—") + "  ·  PID " + (root.selected?.lastIpcObject.pid ?? "—")
            color: Colours.palette.m3onSurfaceVariant
        }
        StyledText {
            text: qsTr("Click to focus · Right-click to manage")
            color: Colours.palette.m3primary
            font.pointSize: Appearance.font.size.smaller
        }
    }

    WindowCapture {
        anchors.left: details.left
        anchors.right: details.right
        anchors.top: list.top
        anchors.bottom: details.top
        anchors.bottomMargin: root.gap
        visible: !!root.selected
        client: root.selected
        live: true
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler {
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onTapped: (point, button) => root.activate(root.selected, button)
        }
    }
}
