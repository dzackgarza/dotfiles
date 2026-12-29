pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "root:/services"
import "root:/widgets"

Card {
    id: chart
    property int days: 7
    property var history: []
    readonly property var samples: history.filter(s => s.time >= Date.now() - days * 86400000)
    readonly property var last: samples[samples.length - 1]
    readonly property int deltaGiB: last ? Math.round((last.used - samples[0].used) / 1024) : 0

    Process {
        id: series
        command: ["sh", "-c", "for n in 7 6 5 4 3 2 1 0; do sadf -d -U -$n -- -F MOUNT --fs=/; done"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const samples = []
                for (const line of text.split("\n")) {
                    const fields = line.split(";")
                    if (fields[3] === "/" && Number.isFinite(+fields[5]))
                        samples.push({time:+fields[2] * 1000, used:+fields[5]})
                }
                chart.history = samples
            }
        }
    }
    Timer { interval: 60000; repeat: true; running: true; onTriggered: series.running = true }

    RowLayout {
        Layout.fillWidth: true
        spacing: 24
        ResourceRing {
            id: ring
            split: false
            value1: SystemUsage.storagePerc
            value2: 0
            readonly property real freeGiB: Number(Theme.bytes(SystemUsage.disk?.free ?? 0))
            fg1: !SystemUsage.disk?.total ? Theme.subtle : freeGiB <= 5 ? Theme.red : freeGiB < 25
                ? Colours.palette.yellow : freeGiB < 60 ? Theme.aqua : freeGiB < 100 ? Theme.green : Colours.palette.m3success
            bg1: Theme.raised
            Column {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: -5
                anchors.verticalCenterOffset: 5
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: SystemUsage.disk?.total ? Math.round(SystemUsage.disk.percent) + "%" : "—"
                    font.pointSize: 21
                    font.weight: Font.DemiBold
                    color: ring.fg1
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: SystemUsage.disk?.total ? Math.round(SystemUsage.disk.free / 1073741824) + " GiB free" : "Disk unavailable"
                    font.pointSize: 10
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            RowLayout {
                Label {
                    text: "Used on /"
                    font.pointSize: 13
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.fillWidth: true
                    color: Theme.subtle
                    text: SystemUsage.disk?.total ? Math.round(SystemUsage.disk.used / 1073741824) + " of " + Math.round(SystemUsage.disk.total / 1073741824) + " GiB" : ""
                }
                Repeater {
                    model: [1, 7]
                    Pill {
                        required property int modelData
                        active: chart.days === modelData
                        text: modelData === 1 ? "24h" : "7d"
                        ink: active ? Theme.aqua : Theme.subtle
                        onClicked: chart.days = modelData
                    }
                }
            }
            DSparkline {
                id: line
                Layout.fillWidth: true
                Layout.preferredHeight: 116
                Layout.leftMargin: values.length ? axisWidth.advanceWidth + 12 : 4
                Layout.rightMargin: 4
                values: chart.samples.map(s => s.used)
                xValues: chart.samples.map(s => s.time)
                minimumX: chart.samples[0]?.time ?? 0
                maximumX: chart.last?.time ?? 1
                readonly property var axis: {
                    const lo = values.length ? Math.min(...values) / 1024 : 0
                    const hi = values.length ? Math.max(...values) / 1024 : 0
                    const target = Math.max(1, (hi - lo) / 4)
                    const unit = Math.pow(10, Math.floor(Math.log10(target)))
                    const step = [1, 2, 5, 10].find(n => n * unit >= target) * unit
                    const first = Math.max(0, Math.floor(lo / step) - (hi - lo < step ? 1 : 0))
                    const last = Math.max(first + 2, Math.ceil(hi / step))
                    return {first, last, step}
                }
                minimum: axis.first * axis.step * 1024
                maximum: axis.last * axis.step * 1024
                insetTop: 9
                insetBottom: 9
                TextMetrics {
                    id: axisWidth
                    font.family: Theme.face
                    font.pointSize: 9
                    text: (line.maximum / 1024) + " GiB"
                }
                Repeater {
                    model: line.values.length ? line.axis.last - line.axis.first + 1 : 0
                    delegate: Rectangle {
                        required property int index
                        z: -1
                        width: line.width
                        height: 1
                        color: Qt.alpha(Theme.subtle, 0.2)
                        y: line.insetTop + index * (line.height - line.insetTop - line.insetBottom)
                            / (line.axis.last - line.axis.first)
                        Label {
                            anchors.right: parent.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.subtle
                            font.pointSize: 9
                            text: ((line.axis.last - parent.index) * line.axis.step) + " GiB"
                        }
                    }
                }
                curved: false
                showDots: values.length < 24
                lineWidth: 2.5
                fillOpacity: 0.16
                readonly property int nearest: {
                    if (!mouse.containsMouse || !points.length) return -1
                    let best = 0
                    for (let i = 1; i < points.length; i++)
                        if (Math.abs(mouse.mouseX - points[i].x) < Math.abs(mouse.mouseX - points[best].x)) best = i
                    return best
                }
                MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }
                Rectangle {
                    visible: line.nearest >= 0
                    color: Theme.aqua
                    opacity: 0.6
                    width: 1
                    height: parent.height
                    x: line.points[line.nearest]?.x ?? 0
                }
                Label {
                    anchors.centerIn: parent
                    visible: !line.values.length
                    text: series.running ? "Reading filesystem history…" : "No filesystem samples in this period"
                    color: Theme.subtle
                }
            }
            RowLayout {
                visible: !!chart.last
                Layout.leftMargin: line.Layout.leftMargin
                Label { text: chart.last ? Qt.formatDateTime(new Date(line.minimumX), "MMM d  HH:mm") : ""; color: Theme.subtle }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    readonly property var sample: chart.samples[line.nearest]
                    text: sample ? Qt.formatDateTime(new Date(sample.time), "MMM d  HH:mm") + "   ·   " + Math.round(sample.used / 1024) + " GiB"
                        : chart.samples.length < 2 ? "First sample" : chart.deltaGiB > 0
                            ? "+" + chart.deltaGiB + " GiB used" : Math.round(chart.last.used / 1024) + " GiB used"
                    color: sample ? Theme.aqua : chart.deltaGiB > 0 ? Theme.amber : Theme.subtle
                }
                Label { text: chart.last ? Qt.formatDateTime(new Date(line.maximumX), "MMM d  HH:mm") : ""; color: Theme.subtle }
            }
        }
    }
    RowLayout {
        id: device
        Layout.fillWidth: true
        readonly property var io: Desktop.metrics.io
        visible: !!io
        Label { text: Desktop.metrics.device ?? ""; color: Theme.aqua }
        Item { Layout.fillWidth: true }
        Label { text: "Read  " + Theme.diskRate(device.io?.[0] ?? 0) + "/s" }
        Item { Layout.fillWidth: true }
        Label { text: "Write  " + Theme.diskRate(device.io?.[1] ?? 0) + "/s" }
        Item { Layout.fillWidth: true }
        Label { text: Math.round(device.io?.[4] ?? 0) + "% busy" }
        Item { Layout.fillWidth: true }
        Label { text: Math.round(Desktop.metrics.ioStall ?? 0) + "% I/O pressure" }
    }
}
