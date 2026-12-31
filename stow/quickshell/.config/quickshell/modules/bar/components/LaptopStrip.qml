pragma ComponentBehavior: Bound
import QtQuick
import "root:/widgets"
import "root:/services"
import "root:/config"
import "root:/" as Laptop

StyledRect {
    id: strip
    readonly property var m: Laptop.Desktop.metrics
    readonly property string memoryFree: {
        const part = (name, free, total) => name + ": " + Laptop.Theme.bytes(free) + " of " + Laptop.Theme.bytes(total) + " GiB"
        const ram = m.memory, swap = m.swap
        return "Memory free\n" + (ram ? part("RAM", ram[1] - ram[0], ram[1]) : "RAM unavailable") +
            (swap?.total > 0 ? "\n" + part("Swap", swap.free, swap.total) : "")
    }
    radius: Appearance.rounding.full
    color: Colours.palette.m3surfaceContainer
    implicitWidth: Config.bar.sizes.innerHeight + Appearance.padding.small*2
    implicitHeight: entries.implicitHeight + Appearance.padding.normal*2

    function loadBand(reading, light, moderate, high, critical) {
        if (reading == null) return -1
        const p = Math.round(reading)
        return p >= critical ? 4 : p >= high ? 3 : p >= moderate ? 2 : p >= light ? 1 : 0
    }

    function freeBand(bytes, critical, tight, comfortable, ample) {
        if (bytes == null) return -1
        const gib = Number(Laptop.Theme.bytes(bytes))
        return gib <= critical ? 4 : gib < tight ? 3 : gib < comfortable ? 2 : gib < ample ? 1 : 0
    }

    Ref { service: SystemUsage }

    Column {
        id: entries
        anchors.centerIn: parent
        spacing: 4

        Column {
            spacing: 1

            InlineMetric {
                glyph: "memory"
                band: strip.loadBand(strip.m.cpu, 25, 50, 75, 95)
                value: strip.m.cpu != null ? strip.m.cpu + "%" : "—"
                tip: strip.m.cores ? "CPU " + value + " (smoothed)\nRAM " + strip.m.memory.map(Laptop.Theme.bytes).join(" / ") + " GiB" : "CPU"
            }

            InlineMetric {
                readonly property var degrees: SystemUsage.cpuTemp > 0 ? Math.round(SystemUsage.cpuTemp) : null
                glyph: "thermostat"
                band: strip.loadBand(degrees, 50, 65, 80, 90)
                value: degrees == null ? "—" : degrees + "°C"
                tip: degrees == null ? "CPU temperature unavailable" : "CPU package temperature · " + value
            }

            InlineMetric {
                readonly property var ram: strip.m.memory
                readonly property var available: ram ? ram[1] - ram[0] : null
                glyph: "memory_alt"
                band: strip.freeBand(available, 1, 2, 4, 8)
                value: ram ? Laptop.Theme.bytes(available) + "G" : "—"
                tip: strip.memoryFree
            }

            InlineMetric {
                readonly property var swap: strip.m.swap
                visible: swap?.total > 0
                glyph: "swap_vert"
                band: strip.loadBand(swap?.percent, 25, 50, 75, 95)
                value: swap ? Laptop.Theme.bytes(swap.free) + "G" : "—"
                tip: strip.memoryFree
            }

            InlineMetric {
                readonly property var swap: strip.m.swap
                visible: swap?.total > 0
                glyph: "swap_vertical_circle"
                band: strip.loadBand(swap?.percent, 25, 50, 75, 95)
                value: swap ? Laptop.Theme.bytes(swap.used) + "G" : "—"
                tip: swap ? Laptop.Theme.bytes(swap.used) + " GiB used of " +
                    Laptop.Theme.bytes(swap.total) + " GiB swap" : "Swap unavailable"
            }
        }

        Column {
            spacing: 1

            InlineMetric {
                interactive: true
                readonly property var disk: SystemUsage.disk
                glyph: "hard_disk"
                value: disk?.total ? Laptop.Theme.bytes(disk.free) + "G" : "—"
                band: strip.freeBand(disk?.total ? disk.free : null, 5, 25, 60, 100)
                readonly property string status: ["Ample space", "Comfortable", "Adequate", "Cleanup recommended", "Critically low space"][band] ?? ""
                tip: SystemUsage.storageFree + (status ? " · " + status : "") + "\nRight-click for disk history"
                TapHandler { onTapped: Laptop.Desktop.open("performance") }
                TapHandler { acceptedButtons: Qt.RightButton; onTapped: Laptop.Desktop.openStorage() }
            }

            DiskRate {
                glyph: "speed"
                percent: strip.m.io?.[4] ?? null
                band: strip.loadBand(percent, 25, 60, 85, 98)
                tip: percent == null ? "Disk activity unavailable" :
                    strip.m.device + " busy " + Math.round(percent) + "% (smoothed)"
            }
            DiskRate {
                glyph: "hourglass_empty"
                percent: strip.m.ioStall ?? null
                band: strip.loadBand(percent, 1, 5, 10, 25)
                tip: percent == null ? "I/O pressure unavailable" :
                    "I/O pressure " + Math.round(percent) + "% (smoothed)\nAll active tasks waited for I/O for about " +
                    (percent / 10).toFixed(1) + " s per 10 s."
            }
        }

        Repeater {
            model: Laptop.Usage.groups
            InlineMetric {
                id: usage
                interactive: true
                required property string modelData
                readonly property var info: Laptop.Usage.entry(modelData)
                image: "root:/icons/"+modelData+".svg"
                value: info.text
                band: info.percent == null && (value === "err" || value === "429")
                    ? 4 : strip.loadBand(info.percent, 25, 50, 80, 100)
                tip: info.tip
                TapHandler { onTapped: Laptop.Usage.open(usage.modelData) }
                TapHandler { acceptedButtons: Qt.RightButton; onTapped: Laptop.Desktop.toggle("usage") }
            }
        }
    }
}
