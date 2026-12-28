pragma Singleton
import QtQuick
import Quickshell

Singleton {
    readonly property color base: "#131d21"
    readonly property color surface: "#1e2b30"
    readonly property color raised: "#2b3b40"
    readonly property color edge: "#394b50"
    readonly property color ink: "#e1e7dd"
    readonly property color subtle: "#a0b5b4"
    readonly property color green: "#b7da9a"
    readonly property color aqua: "#87d6ca"
    readonly property color blue: "#99c9ed"
    readonly property color amber: "#f1c184"
    readonly property color red: "#fb9995"
    readonly property string face: "JetBrainsMono Nerd Font"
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
