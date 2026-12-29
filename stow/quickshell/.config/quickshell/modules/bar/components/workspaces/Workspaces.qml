pragma ComponentBehavior: Bound

import "root:/widgets"
import "root:/services"
import "root:/config"
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    readonly property list<Workspace> workspaces: layout.children.filter(c => c.isWorkspace).sort((w1, w2) => w1.ws - w2.ws)
    readonly property var occupied: Hyprland.workspaces.values.reduce((acc, curr) => {
        acc[curr.id] = curr.lastIpcObject.windows > 0;
        return acc;
    }, {})
    readonly property var numbers: {
        const shown = Config.bar.workspaces.shown;
        const extra = Hyprland.workspaces.values.map(w => w.id).filter(n => n > shown);
        return Array.from({length: shown}, (_, i) => i + 1).concat(extra.sort((a, b) => a - b));
    }

    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight

    function rowAt(y: real): Item {
        return layout.childAt(layout.width / 2, y);
    }

    ColumnLayout {
        id: layout

        spacing: 0
        layer.enabled: true
        layer.smooth: true

        Repeater {
            model: root.numbers

            Workspace {
                occupied: root.occupied
            }
        }
    }

    Loader {
        active: Config.bar.workspaces.occupiedBg
        asynchronous: true

        z: -1
        anchors.fill: parent

        sourceComponent: OccupiedBg {
            workspaces: root.workspaces
            occupied: root.occupied
        }
    }

    Loader {
        active: Config.bar.workspaces.activeIndicator
        asynchronous: true

        sourceComponent: ActiveIndicator {
            workspaces: root.workspaces
            mask: layout
            maskWidth: root.width
            maskHeight: root.height
        }
    }

    MouseArea {
        anchors.fill: parent

        onPressed: event => {
            const ws = root.rowAt(event.y)?.ws;
            if (ws && Hyprland.activeWsId !== ws)
                Hyprland.dispatch(`hl.dsp.focus({workspace="${ws}"})`);
        }
    }
}
