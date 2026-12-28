import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "root:/widgets"

ColumnLayout {
    id: root
    property int hours: 1
    property var observed: []
    property var fit: ({})
    property string error
    property real now: Date.now()/1000
    function refresh(h) {
        hours = h
        error = ""
        now = Date.now()/1000
        fit = ({})
        observed = []
        load.running = true
    }
    Component.onCompleted: refresh(1)
    Process {
        id: load
        command: ["python3","-B",Desktop.scripts+"history.py",String(root.hours*3600)]
        stdout: SplitParser {
            onRead: line => {
                if (!line.trim()) return
                const result = JSON.parse(line)
                if (result.samples) root.observed = result.samples
                else root.fit = result
            }
        }
        onExited: code => {
            if (code || !root.fit.forecast) root.error = root.observed.length ? "Forecast unavailable" : "No UPower history"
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
        samples: root.observed
        rangeStart: root.now-root.hours*3600
        rangeEnd: forecast.length ? forecast[forecast.length-1][0] : root.now
        visibleDuration: rangeSpan
        fit: root.fit.smooth ?? []
        forecast: root.fit.forecast ?? []
        deviceName: root.error || (load.running ? "Reading history and fitting forecast…" :
                    "Battery level   ·   Observed and smoothed   ·   Forecast with 95% interval")
    }
}
