pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import "root:/widgets"
import "root:/services"

MaterialIcon {
    id: icon
    required property bool glowing
    property bool powered: true
    property color idleColor: powered ? Colours.palette.m3primary : Colours.palette.m3outline
    property color glowColor: Colours.palette.green
    property bool pulse: false

    animate: true
    color: glowing ? glowColor : idleColor
    layer.enabled: glowing
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: icon.color
        shadowHorizontalOffset: 0
        shadowVerticalOffset: 0
        shadowBlur: 0.65
        shadowOpacity: 1
        SequentialAnimation on shadowOpacity {
            running: icon.glowing && icon.pulse
            loops: Animation.Infinite
            NumberAnimation { from: 0.15; to: 1; duration: 1300; easing.type: Easing.InOutSine }
            NumberAnimation { from: 1; to: 0.15; duration: 1300; easing.type: Easing.InOutSine }
        }
        blurMax: 12
    }
}
