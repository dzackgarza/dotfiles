pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell.Io
import "root:/widgets"
import "Storage.js" as Storage

ColumnLayout {
    id: root
    spacing: 12
    readonly property bool processes: Desktop.storageProcesses
    property bool largest: false
    property var report: ({rows:[]})
    property string error
    property string expanded
    property string sortKey: "amount"
    property bool descending: true
    property var samples: []
    readonly property int intervalSeconds: 5
    readonly property string query: processes ? "processes" : (largest ? "largest" : "growth") + chart.days
    readonly property var visibleRows: error ? [] : Storage.sorted(report.rows, sortKey, descending, expanded)
    readonly property real maximum: report.rows.reduce((n,r) => Math.max(n, r.amount), 1)

    onQueryChanged: {
        expanded = ""
        samples = []
        report = {rows:[]}
        error = ""
        sortKey = "amount"
        descending = true
        list.positionViewAtBeginning()
        if (read.running) read.running = false
        reload.restart()
    }
    Component.onCompleted: reload.restart()
    Timer {
        id: reload
        interval: 30
        onTriggered: {
            if (read.running) return
            read.request = root.query
            read.exec(root.processes ? ["pidstat", "-d", "-o", "JSON", String(root.intervalSeconds), "1"]
                : ["python3", "-B", Desktop.scripts + "storage.py", String(chart.days), root.largest ? "largest" : "growth"])
        }
    }
    Timer { interval: 60000; running: !root.processes; repeat: true; onTriggered: reload.restart() }
    Process {
        id: read
        property string request
        environment: ({LC_ALL:"C"})
        stdout: StdioCollector {
            onStreamFinished: {
                if (read.request !== root.query || !text.trim()) return
                try {
                    if (root.processes) {
                        const sample = JSON.parse(text).sysstat.hosts[0].statistics[0].io ?? []
                        root.samples = root.samples.concat([sample]).slice(-60 / root.intervalSeconds)
                        root.report = Storage.activity(root.samples, root.intervalSeconds)
                    } else root.report = Storage.directories(text, root.largest)
                    root.error = ""
                } catch (e) {
                    root.error = "Unable to read storage data"
                }
            }
        }
        onExited: code => {
            if (request !== root.query) reload.restart()
            else if (code) root.error = root.processes ? "Process I/O unavailable" : "Folder snapshots unavailable"
            else if (root.processes) reload.restart()
        }
    }

    StorageChart { id: chart }

    Card {
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Pill {
                text: "Folders"
                active: !root.processes
                ink: active ? Theme.aqua : Theme.subtle
                onClicked: Desktop.storageProcesses = false
            }
            Pill {
                text: "Processes"
                active: root.processes
                ink: active ? Theme.aqua : Theme.subtle
                onClicked: Desktop.storageProcesses = true
            }
            Item { Layout.fillWidth: true }
            Label {
                visible: root.processes
                text: "60s rolling average  ·  " + (root.samples.length * root.intervalSeconds) + "s sampled"
                color: Theme.subtle
                font.pointSize: 10
            }
            Repeater {
                model: ["Growth", "Largest"]
                Pill {
                    required property string modelData
                    required property int index
                    visible: !root.processes
                    text: modelData
                    active: root.largest === (index === 1)
                    ink: active ? Theme.aqua : Theme.subtle
                    onClicked: root.largest = index === 1
                }
            }
        }
        Label {
            visible: !root.processes
            text: root.report.periods?.join("     ·     ") ?? ""
            color: Theme.subtle
            font.pointSize: 10
            Layout.leftMargin: 10
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 16
            spacing: 5
            Heading { title: root.processes ? "Process" : "Folder"; field: "name"; Layout.fillWidth: true }
            Heading { visible: root.processes; title: "PID"; field: "pid"; Layout.preferredWidth: 65 }
            Heading { visible: root.processes; title: "Total I/O"; field: "amount"; Layout.preferredWidth: 138 }
            Heading { visible: root.processes || !root.largest; title: root.processes ? "Avg read" : "Size"; field: root.processes ? "read" : "size" }
            Heading { title: root.processes ? "Avg write" : root.largest ? "Size" : "Growth"; field: root.processes ? "write" : "amount" }
        }
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.preferredHeight: 292
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.visibleRows.length
            Controls.ScrollBar.vertical: StyledScrollBar {}
            Label {
                anchors.centerIn: parent
                color: root.error ? Theme.red : Theme.subtle
                visible: !list.count
                text: root.error || (root.processes ? (root.samples.length ? "No disk activity in this window" : "Sampling process I/O…")
                    : read.running ? "Reading…" : !root.report.periods?.length ? "Waiting for folder snapshots"
                    : root.largest ? "No folders of at least 1 MiB" : "No growth of at least 1 MiB")
            }
            delegate: Rectangle {
                id: row
                required property int index
                readonly property var modelData: root.visibleRows[index] ?? ({name:'', left:'', right:'', tip:'', amount:0})
                width: list.width - 6
                height: 42
                radius: 10
                readonly property bool nested: !root.processes && !modelData.children
                readonly property color accent: root.processes || root.largest ? Theme.aqua : Theme.amber
                color: hover.hovered ? Theme.raised : "transparent"
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 5
                    Item {
                        visible: !root.processes
                        Layout.preferredWidth: row.nested ? 40 : 20
                        Layout.fillHeight: true
                        MaterialIcon {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.nested ? "subdirectory_arrow_right" : !row.modelData.children?.length ? ""
                                : root.expanded === row.modelData.name ? "expand_more" : "chevron_right"
                            color: Theme.subtle
                            font.pointSize: 14
                        }
                    }
                    MaterialIcon {
                        text: root.processes ? "memory" : "folder"
                        color: row.accent
                        font.pointSize: 15
                    }
                    Label {
                        Layout.fillWidth: true
                        Layout.leftMargin: 5
                        text: row.nested ? row.modelData.name.slice(root.expanded.length + 1)
                            : row.modelData.name.replace(Desktop.home + "/", "~/")
                        elide: Text.ElideMiddle
                    }
                    NumberCell { visible: root.processes; Layout.preferredWidth: 65; text: String(row.modelData.pid ?? "") }
                    NumberCell { visible: root.processes; Layout.preferredWidth: 138; text: Storage.bytes(row.modelData.amount) }
                    Meter {
                        visible: !root.processes
                        Layout.fillWidth: false
                        Layout.preferredWidth: 130
                        Layout.rightMargin: 8
                        value: row.modelData.amount / root.maximum
                        accent: row.accent
                    }
                    NumberCell { text: row.modelData.left }
                    NumberCell { text: row.modelData.right; color: row.accent }
                }
                HoverHandler { id: hover; cursorShape: !root.processes ? Qt.PointingHandCursor : Qt.ArrowCursor }
                Controls.ToolTip.visible: hover.hovered
                Controls.ToolTip.delay: 400
                Controls.ToolTip.text: row.modelData.tip
                TapHandler {
                    enabled: !root.processes
                    onTapped: event => {
                        if (event.position.x <= 38 && row.modelData.children?.length)
                            root.expanded = root.expanded === row.modelData.name ? "" : row.modelData.name
                        else
                            Desktop.launch(["xdg-open", row.modelData.name])
                    }
                }
            }
        }
    }

    component Heading: NumberCell {
        required property string title
        required property string field
        text: title + (root.sortKey === field ? (root.descending ? " ↓" : " ↑") : " ↕")
        color: hoverTitle.hovered || root.sortKey === field ? Theme.aqua : Theme.subtle
        horizontalAlignment: field === "name" ? Text.AlignLeft : Text.AlignRight
        HoverHandler { id: hoverTitle; cursorShape: Qt.PointingHandCursor }
        TapHandler {
            onTapped: {
                root.descending = root.sortKey === field ? !root.descending : field !== "name"
                root.sortKey = field
                list.positionViewAtBeginning()
            }
        }
    }

    component NumberCell: Label {
        Layout.preferredWidth: 116
        horizontalAlignment: Text.AlignRight
        font.pointSize: 10
    }
}
