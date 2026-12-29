pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var rows: []
    property string error: ""
    property real updated: 0
    property real nextCheck: 0
    readonly property bool refreshing: reader.running

    function refresh(force = false) {
        if (reader.running || (!force && Date.now() < nextCheck)) return
        const args = ["python3", "-B", Desktop.scripts + "projects.py", "--stream"]
        if (force) args.push("--refresh")
        reader.exec(args)
    }

    Process {
        id: reader
        stdout: SplitParser {
            onRead: line => {
                const data = JSON.parse(line)
                root.nextCheck = data.nextCheck * 1000
                root.error = data.error
                if (!data.updated) return
                root.updated = data.updated * 1000
                if (JSON.stringify(root.rows) !== JSON.stringify(data.rows))
                    root.rows = data.rows
            }
        }
        onExited: code => {
            if (code) {
                root.error = "Repository refresh failed."
                root.nextCheck = Date.now() + 60000
            }
        }
    }
}
