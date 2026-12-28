pragma Singleton
import QtQuick
import "root:/services"
import "root:/config"
import Quickshell

Singleton {
    readonly property color base: Colours.palette.m3surface
    readonly property color surface: Colours.palette.m3surfaceContainer
    readonly property color raised: Colours.palette.m3surfaceContainerHighest
    readonly property color edge: Colours.palette.m3outlineVariant
    readonly property color ink: Colours.palette.m3onSurface
    readonly property color subtle: Colours.palette.m3onSurfaceVariant
    readonly property color green: Colours.palette.green
    readonly property color aqua: Colours.palette.m3primary
    readonly property color blue: Colours.palette.m3secondary
    readonly property color amber: Colours.palette.m3tertiary
    readonly property color red: Colours.palette.m3error
    readonly property string face: Appearance.font.family.sans
    function warn(p) { return p >= 100 ? red : p >= 80 ? amber : green }
    function bytes(n) { return (n / 1073741824).toFixed(1) }
    function duration(seconds) {
        const m = Math.ceil(seconds / 60)
        return m > 59 ? Math.floor(m / 60) + "h " + m % 60 + "m" : m + "m"
    }
    function age(iso) {
        if (!iso) return ""
        const sec = (Date.now() - Date.parse(iso)) / 1000
        return sec < 60 ? "just now" : duration(sec) + " ago"
    }
}
