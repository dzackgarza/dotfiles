pragma ComponentBehavior: Bound

import "root:/widgets"
import "root:/services"
import "root:/config"
import Quickshell
import QtQuick

Item {
    id: root

    required property list<Workspace> workspaces
    required property var occupied
    readonly property var pills: {
        const runs = [];
        for (const ws of workspaces) {
            if (!occupied[ws.ws]) continue;
            const last = runs[runs.length - 1];
            if (last && last.end.ws + 1 === ws.ws)
                last.end = ws;
            else
                runs.push({start: ws, end: ws});
        }
        return runs;
    }

    Repeater {
        model: root.pills

        StyledRect {
            id: rect

            required property var modelData

            readonly property Workspace start: modelData.start
            readonly property Workspace end: modelData.end

            color: Colours.alpha(Colours.palette.m3surfaceContainerHigh, true)
            radius: Config.bar.workspaces.rounded ? Appearance.rounding.full : 0

            x: start?.x ?? 0
            y: start?.y ?? 0
            implicitWidth: Config.bar.sizes.innerHeight
            implicitHeight: end?.y + end?.height - start?.y

            anchors.horizontalCenter: parent.horizontalCenter

            scale: 0
            Component.onCompleted: scale = 1

            Behavior on scale {
                Anim {
                    easing.bezierCurve: Appearance.anim.curves.standardDecel
                }
            }

            Behavior on x {
                Anim {}
            }

            Behavior on y {
                Anim {}
            }
        }
    }

    component Anim: NumberAnimation {
        duration: Appearance.anim.durations.normal
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Appearance.anim.curves.standard
    }
}
