import "root:/services"
import "root:/config"
import QtQuick

Item {
    id: res

    required property real value1
    required property real value2
    property bool split: true
    property bool primary
    property real primaryMult: primary ? 1.2 : 1

    readonly property real thickness: Config.dashboard.sizes.resourceProgessThickness * primaryMult

    property color fg1: Colours.palette.m3primary
    property color fg2: Colours.palette.m3secondary
    property color bg1: Colours.palette.m3primaryContainer
    property color bg2: Colours.palette.m3secondaryContainer

    implicitWidth: Config.dashboard.sizes.resourceSize * primaryMult
    implicitHeight: Config.dashboard.sizes.resourceSize * primaryMult

    onValue1Changed: canvas.requestPaint()
    onValue2Changed: canvas.requestPaint()
    onFg1Changed: canvas.requestPaint()
    onFg2Changed: canvas.requestPaint()
    onBg1Changed: canvas.requestPaint()
    onBg2Changed: canvas.requestPaint()

    onSplitChanged: canvas.requestPaint()
    onThicknessChanged: canvas.requestPaint()

    Canvas {
        id: canvas

        anchors.fill: parent

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.lineWidth = res.thickness
            ctx.lineCap = "round"
            const radius = (Math.min(width, height) - ctx.lineWidth) / 2
            const rad = Math.PI / 180

            function arc(start, end, color) {
                ctx.beginPath()
                ctx.arc(width / 2, height / 2, radius, start * rad, end * rad, false)
                ctx.strokeStyle = color
                ctx.stroke()
            }
            function segment(start, end, value, fg, bg) {
                arc(start, end, bg)
                if (value > 0) arc(start, start + (end - start) * Math.min(1, value), fg)
            }
            segment(45, res.split ? 220 : 360, res.value1, res.fg1, res.bg1)
            if (res.split) segment(230, 360, res.value2, res.fg2, res.bg2)
        }
    }

    Behavior on value1 {
        NumberAnimation {
            duration: Appearance.anim.durations.normal
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Appearance.anim.curves.standard
        }
    }

    Behavior on value2 {
        NumberAnimation {
            duration: Appearance.anim.durations.normal
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Appearance.anim.curves.standard
        }
    }

    Behavior on fg1 {
        ColorAnimation {
            duration: Appearance.anim.durations.normal
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Appearance.anim.curves.standard
        }
    }

    Behavior on fg2 {
        ColorAnimation {
            duration: Appearance.anim.durations.normal
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Appearance.anim.curves.standard
        }
    }

    Behavior on bg1 {
        ColorAnimation {
            duration: Appearance.anim.durations.normal
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Appearance.anim.curves.standard
        }
    }

    Behavior on bg2 {
        ColorAnimation {
            duration: Appearance.anim.durations.normal
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Appearance.anim.curves.standard
        }
    }
}
