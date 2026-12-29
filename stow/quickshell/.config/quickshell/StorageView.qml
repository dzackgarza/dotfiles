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
    readonly property int mode: Desktop.storageMode
    readonly property bool live: mode >= 2
    readonly property bool processes: mode === 3
    readonly property bool temporary: mode === 1
    property bool largest: false
    property var report: ({rows:[]})
    property string error
    property string expanded: ""
    readonly property var visibleRows: {
        if (error) return []
        if (!expanded || live) return report.rows
        const rows = []
        for (const group of report.rows) {
            rows.push(group)
            if (group.name === expanded) {
                for (const child of group.children) rows.push(child)
            }
        }
        return rows
    }
    readonly property string query: [mode, largest, chart.days].join("/")
    readonly property var args: {
        if (live) return processes ? ["pidstat", "-d", "-o", "JSON", "1", "1"] :
                                    ["iostat", "-dx", "-z", "-y", "-o", "JSON", "1", "1"]
        const cmd = [Desktop.home + "/.local/bin/disk-watch", largest ? "status" : "diff", "-l", "60", "--since", chart.days + "d"]
        if (temporary) cmd.push("-d", Desktop.home + "/.local/state/dwatch/tmp")
        return cmd
    }

    function refresh() {
        if (read.running) return
        read.request = query
        read.exec(args)
    }
    onQueryChanged: {
        expanded = ""
        report = {rows:[]}
        error = ""
        reload.restart()
    }
    Component.onCompleted: reload.restart()
    Timer { id: reload; interval: 20; onTriggered: root.refresh() }
    Timer { interval: root.live ? 2000 : 60000; running: true; repeat: true; onTriggered: root.refresh() }
    Process {
        id: read
        property string request
        environment: ({LC_ALL:"C", NO_COLOR:"1"})
        stdout: StdioCollector {
            onStreamFinished: {
                if (read.request !== root.query || !text.trim()) return
                try {
                    root.report = root.live ? {rows: Storage.activity(text, root.processes)}
                        : Storage.directories(text, root.largest, root.temporary ? "/tmp" : "/")
                    root.error = ""
                } catch (e) {
                    root.error = "Unable to read " + root.args[0] + " output"
                }
            }
        }
        stderr: StdioCollector { id: errors }
        onExited: code => {
            if (request !== root.query) reload.restart()
            else if (code) root.error = errors.text.includes("no earlier snapshot")
                ? "Waiting for a second directory snapshot" : "Could not load " + root.args[0].split("/").pop() + " data"
        }
    }

    StorageChart { id: chart }

    Card {
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: ["Folders", "/tmp", "Devices", "Processes"]
                Pill {
                    required property string modelData
                    required property int index
                    text: modelData
                    active: root.mode === index
                    ink: active ? Theme.aqua : Theme.subtle
                    onClicked: Desktop.storageMode = index
                }
            }
            Item { Layout.fillWidth: true }
            Label {
                visible: root.live
                text: "Live I/O"
                color: Theme.aqua
            }
            Repeater {
                model: ["Changes", "Largest"]
                Pill {
                    required property string modelData
                    required property int index
                    visible: !root.live
                    text: modelData
                    active: root.largest === (index === 1)
                    ink: active ? Theme.aqua : Theme.subtle
                    onClicked: root.largest = index === 1
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 16
            Label {
                Layout.fillWidth: true
                color: Theme.subtle
                font.pointSize: 10
                text: {
                    if (root.live) return root.processes ? "Process  ·  PID" : "Device"
                    const r = root.report
                    if (!r.end) return ""
                    const fmt = "MMM d  HH:mm"
                    return (r.start ? Qt.formatDateTime(r.start, fmt) + "   →   " : "") + Qt.formatDateTime(r.end, fmt)
                }
            }
            NumberCell { text: root.live ? "Read" : root.largest ? "" : "Size"; color: Theme.subtle }
            NumberCell { text: root.live ? "Write" : root.largest ? "Size" : "Change"; color: Theme.subtle }
        }
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.preferredHeight: 336
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.visibleRows
            Controls.ScrollBar.vertical: StyledScrollBar {}
            Label {
                anchors.centerIn: parent
                color: root.error ? Theme.red : Theme.subtle
                visible: !list.count
                text: root.error || (read.running ? "Reading…" : root.live ? "No disk activity"
                    : root.largest ? "No folders in this snapshot" : "No changes of at least 1 MiB")
            }
            delegate: Rectangle {
                id: row
                required property var modelData
                width: list.width - 6
                height: 42
                radius: 10
                readonly property bool nested: !root.live && !modelData.children
                readonly property color accent: root.live || root.largest ? Theme.aqua : modelData.amount < 0 ? Theme.green : Theme.amber
                color: hover.hovered ? Theme.raised : "transparent"
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 5
                    Item {
                        visible: !root.live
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
                        MouseArea {
                            anchors.fill: parent
                            enabled: !!row.modelData.children?.length
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.expanded = root.expanded === row.modelData.name ? "" : row.modelData.name
                        }
                    }
                    MaterialIcon {
                        text: root.live ? (root.processes ? "memory" : "hard_disk") : row.modelData.canOpen ? "folder" : "folder_off"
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
                    Meter {
                        Layout.fillWidth: false
                        Layout.preferredWidth: 130
                        Layout.rightMargin: 8
                        value: Math.abs(row.modelData.amount) / Math.max(1, Math.abs(root.report.rows[0]?.amount ?? 0))
                        accent: row.accent
                    }
                    NumberCell { text: row.modelData.left }
                    NumberCell { text: row.modelData.right; color: row.accent }
                }
                HoverHandler { id: hover; cursorShape: row.modelData.canOpen ? Qt.PointingHandCursor : Qt.ArrowCursor }
                Controls.ToolTip.visible: hover.hovered
                Controls.ToolTip.delay: 400
                Controls.ToolTip.text: row.modelData.tip
                TapHandler {
                    enabled: !!row.modelData.canOpen
                    onTapped: event => {
                        if (event.position.x > 34 || !row.modelData.children?.length)
                            Desktop.launch(["xdg-open", row.modelData.name])
                    }
                }
            }
        }
    }

    component NumberCell: Label {
        Layout.preferredWidth: 110
        horizontalAlignment: Text.AlignRight
        font.pointSize: 10
    }
}
