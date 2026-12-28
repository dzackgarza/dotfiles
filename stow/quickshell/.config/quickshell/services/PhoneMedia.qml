pragma Singleton

import "root:/" as Laptop
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root
    readonly property string identity: "Phone"
    property var live: null
    property var last: null
    readonly property var track: live ?? last
    readonly property string trackTitle: track?.title ?? ""
    readonly property string trackArtist: track?.artist ?? ""
    readonly property string trackAlbum: track?.album ?? ""
    readonly property string trackArtUrl: ""
    readonly property bool isPlaying: live?.playing ?? false
    readonly property real length: track?.duration ?? 0
    readonly property real position: Math.max(0, Math.min(length, track?.position ?? 0))
    readonly property bool canSeek: false
    readonly property bool canTogglePlaying: false
    readonly property bool canGoNext: false
    readonly property bool canGoPrevious: false
    readonly property bool canRaise: false
    readonly property bool canQuit: false
    readonly property bool canPlay: false
    readonly property bool canPause: false
    readonly property string status: {
        if (live) return isPlaying ? "Phone · Playing" : "Phone · Paused"
        if (!last) return "Phone · Offline"
        const at = new Date(last.ts * 1000)
        const today = at.toDateString() === Time.date.toDateString()
        return "Last played " + Qt.formatDateTime(at, today ? "hh:mm" : "MMM d, hh:mm")
    }
    readonly property string script: Quickshell.shellPath("scripts/phone_media.py")
    readonly property bool viewing: ["dashboard", "media"].includes(Laptop.Desktop.page)
    property double checkedAt: 0

    function refresh(): void {
        if (live || history.running || Date.now() - checkedAt < 30000) return
        checkedAt = Date.now()
        history.running = true
    }

    function update(value): void {
        if (value && live && value.title === live.title && value.artist === live.artist
                && value.playing === live.playing && value.position === live.position) return
        if (value) {
            last = Object.assign({}, value, {ts: Math.floor(Date.now() / 1000)})
            checkedAt = Date.now()
        }
        live = value
        if (isPlaying) expiry.restart()
        else expiry.stop()
    }

    // Android publishes a position every second while playing. A stalled feed is history.
    Timer { id: expiry; interval: 8000; onTriggered: root.update(null) }

    Component.onCompleted: refresh()
    onViewingChanged: if (viewing) refresh()

    Process {
        id: history
        command: ["python3", "-B", root.script, "--last"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim()) return
                const event = JSON.parse(text)
                if (event.title && event.ts > (root.last?.ts ?? 0)) root.last = event
            }
        }
    }

    Process {
        id: feed
        command: ["python3", "-B", root.script]
        running: true
        stdout: SplitParser { onRead: line => root.update(JSON.parse(line)) }
        onExited: {
            root.update(null)
            retry.start()
        }
    }
    Timer { id: retry; interval: 15000; onTriggered: feed.running = true }
    Timer {
        interval: 30000
        repeat: true
        running: root.viewing && !root.live
        onTriggered: root.refresh()
    }
}
