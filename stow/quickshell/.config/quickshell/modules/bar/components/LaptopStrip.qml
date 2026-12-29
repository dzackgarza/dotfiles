pragma ComponentBehavior: Bound
import QtQuick
import "root:/widgets"
import "root:/services"
import "root:/config"
import "root:/" as Laptop

StyledRect {
    id: strip
    property bool compact
    readonly property var m: Laptop.Desktop.metrics
    radius: Appearance.rounding.full
    color: Colours.palette.m3surfaceContainer
    implicitWidth: Config.bar.sizes.innerHeight + Appearance.padding.small*2
    implicitHeight: entries.implicitHeight + Appearance.padding.normal*2

    Column {
        id: entries
        anchors.centerIn: parent
        spacing: 4

        RailEntry {
            compact: strip.compact
            interactive: false
            glyph: "memory"
            value: strip.m.cpu != null ? strip.m.cpu + "%" : "—"
            tip: strip.m.cores ? "CPU " + value + "\nRAM " + strip.m.memory.map(Laptop.Theme.bytes).join(" / ") + " GiB" : "CPU"
        }

        RailEntry {
            compact: strip.compact
            readonly property var disk: SystemUsage.disk
            glyph: "hard_disk"
            value: disk?.total ? Laptop.Theme.bytes(disk.free) + "G\n" + Math.round(disk.percent) + "%" : "—"
            ink: disk?.percent >= 95 ? Colours.palette.m3error : Colours.palette.m3tertiary
            tip: SystemUsage.storageFree + "\n" + SystemUsage.storageSummary + "\nRight-click for disk history"
            TapHandler { onTapped: Laptop.Desktop.open("performance") }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: Laptop.Desktop.openStorage(0) }
        }

        RailEntry {
            compact: strip.compact
            readonly property var io: strip.m.io
            glyph: "speed"
            value: io ? Math.round(io[4]) + "%\nR " + Laptop.Theme.diskRate(io[0]) + "\nW " + Laptop.Theme.diskRate(io[1]) : "—"
            tip: io ? strip.m.device + "   " + io[4] + "% busy\nRead " + io[0] + " MiB/s   " + Math.round(io[2] * 1000) +
                " IOPS\nWrite " + io[1] + " MiB/s   " + Math.round(io[3] * 1000) + " IOPS\nClick for devices · Right-click for processes" : "Disk I/O"
            TapHandler { onTapped: Laptop.Desktop.openStorage(2) }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: Laptop.Desktop.openStorage(3) }
        }

        Repeater {
            model: Laptop.Usage.groups
            RailEntry {
                id: usage
                compact: strip.compact
                required property string modelData
                readonly property var info: Laptop.Usage.entry(modelData)
                image: "root:/icons/"+modelData+".svg"
                value: info.text.split(/[ ·/]/)[0].slice(0,6)
                ink: info.ink
                tip: info.text+"\n"+info.tip
                TapHandler { onTapped: Laptop.Usage.open(usage.modelData) }
                TapHandler { acceptedButtons: Qt.RightButton; onTapped: Laptop.Desktop.toggle("usage") }
            }
        }
    }
}
