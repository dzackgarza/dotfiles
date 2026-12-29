pragma ComponentBehavior: Bound

import QtQuick
import QtWebSockets
import Quickshell
import Quickshell.Io

Item {
    id: root
    signal snapshot(var data)
    readonly property bool current: wire.status === WebSocket.Open && publisher
    property bool publisher: false

    // Extract only the NW viewer credential. Never pass the device key to Qt.
    Process {
        running: true
        command: ["sed", "-n", "s/^export CAELESTIA_MEDIA_VIEW=//p", Quickshell.env("HOME") + "/.envrc"]
        stdout: SplitParser {
            onRead: line => {
                if (!/^[a-f0-9]{64}\.[a-f0-9]{64}$/.test(line)) return
                const [room, view] = line.split(".")
                wire.requestedSubprotocols = [view]
                wire.url = "wss://nw-rack.dzackgarza.com/" + room + "/wire"
                wire.active = true
            }
        }
    }

    function sample(): void {
        if (current) wire.sendTextMessage('{"id":"sample"}')
    }

    function control(track: var, action: string, seconds: real): void {
        if (!current || !track) return
        wire.sendTextMessage(JSON.stringify({
            id: "media", action, seconds, ts: track.ts,
            player: track.package, title: track.title
        }))
    }

    WebSocket {
        id: wire
        active: false
        onTextMessageReceived: message => {
            const state = JSON.parse(message)
            if (!state.data) return
            watchdog.restart()
            const joined = !root.publisher && state.connected
            root.publisher = state.connected
            root.snapshot(state.data)
            if (joined) root.sample()
        }
        onStatusChanged: status => {
            if (status === WebSocket.Open) watchdog.restart()
            if (status === WebSocket.Error || status === WebSocket.Closed) {
                root.publisher = false
                watchdog.stop()
                active = false
                retry.restart()
            }
        }
    }

    Timer {
        running: root.current
        interval: 12000
        repeat: true
        onTriggered: root.sample()
    }
    Timer {
        id: watchdog
        interval: 40000
        onTriggered: wire.active = false
    }
    Timer {
        id: retry
        interval: 5000
        onTriggered: wire.active = true
    }
}
