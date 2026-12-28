import QtQuick
import Quickshell
import Quickshell.Io

Process {
    signal snapshot(var data)
    id: stream
    required property string host
    property bool current: false
    running: true
    stdinEnabled: true
    command: ["python3", "-B", Quickshell.shellPath("scripts/phone_media.py"), host]
    stdout: SplitParser {
        onRead: line => {
            const data = JSON.parse(line)
            if (data.error) {
                if (data.error === "live_plays.db") stream.current = false
                console.warn("Phone activity", stream.host, data.error, data.reason)
                return
            }
            if (data.event) stream.current = true
            stream.snapshot(data)
        }
    }
    onExited: {
        current = false
        retry.restart()
    }
    readonly property Timer retry: Timer {
        interval: 30000
        onTriggered: stream.running = true
    }
}
