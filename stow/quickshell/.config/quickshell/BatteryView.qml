import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "root:/widgets"
import "BatteryHistory.js" as History

ColumnLayout {
    id: root
    property int hours: 1
    property var observed: []
    readonly property var model: Desktop.prediction
    readonly property var timing: model.timing
    readonly property var stats: model.live ?? model.replay
    readonly property var next: Desktop.forecastReady ? model.forecast ?? [] : []
    property real now: Date.now() / 1000
    function refresh(h) {
        hours = h
        now = Date.now() / 1000
        load.running = true
    }
    Component.onCompleted: refresh(1)
    onModelChanged: if (model.stamp && !load.running) refresh(hours)
    Process {
        id: load
        command: ["python3", "-B", Desktop.scripts + "history.py", String(root.hours * 3600)]
        stdout: StdioCollector {
            onStreamFinished: root.observed = text.trim() ? JSON.parse(text) : []
        }
    }
    RowLayout {
        Layout.fillWidth: true
        StyledText {
            font.pointSize: 14
            text: Desktop.percent+"%   ·   "+Desktop.power+"   "+Desktop.eta
            Layout.fillWidth: true
        }
        Repeater {
            model: [1,3,8,24]
            Pill {
                required property int modelData
                text: modelData===24 ? "1d" : modelData+"h"
                active: root.hours===modelData
                enabled: !load.running
                onClicked: root.refresh(modelData)
            }
        }
    }
    BatteryHistoryChart {
        Layout.fillWidth: true
        Layout.preferredHeight: 336
        samples: History.windowSamples(root.observed, rangeStart, root.now,
            [root.now, Desktop.percent, Desktop.battery?.state ?? 0])
        rangeStart: root.now - root.hours * 3600
        rangeEnd: forecast.length ? forecast[forecast.length - 1][0] : root.now
        visibleDuration: rangeSpan
        forecast: root.next
        deviceName: !root.observed.length ? "Waiting for battery history" : !forecast.length ? "Battery level"
            : "Battery level  ·  10-minute forecast" + (root.model.interval ? "  ·  Historical error band (10th–90th percentile)" : "")
    }
    Card {
        visible: root.next.length > 0
        Label {
            color: Theme.aqua
            text: "In 10 minutes   " + (root.next.length ? root.next[root.next.length - 1][1].toFixed(1) : "—") + "%"
        }
        Label {
            visible: !!root.stats
            text: !root.stats ? "" : (root.model.live ? "Live" : "Historical replay") + "  ·  "
                + root.stats.count + " forecasts  ·  Mean absolute error  " + root.stats.mae.toFixed(2)
                + " pp  ·  Constant power  " + root.stats.baseline.toFixed(2) + " pp"
        }
        Label {
            visible: !!root.timing
            text: !root.timing ? "" : "Time to lose 10 points  ·  " + (root.timing.replay ? "Replay" : "Live")
                + "  ·  " + root.timing.count + " forecasts  ·  Mean absolute error  " + root.timing.mae.toFixed(1)
                + " min  ·  Constant power  " + root.timing.baseline.toFixed(1) + " min"
        }
        Label {
            visible: !!root.stats
            color: Theme.subtle
            text: !root.stats ? "" : "Last actual − forecast   " + (root.stats.error > 0 ? "+" : "")
                + root.stats.error.toFixed(2) + " percentage points"
        }
    }
}
