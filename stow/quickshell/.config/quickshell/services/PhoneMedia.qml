pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import QtQuick

Singleton {
    id: root

    readonly property string identity: "Phone"
    property var media: null
    property var sessions: []
    property var history: []
    readonly property real now: Time.date.getTime() / 1000
    readonly property bool observing: reader.current && !!media && now - media.ts < 28
    readonly property var track: observing && media.available ? media : null
    readonly property string trackTitle: track?.title ?? ""
    readonly property string trackArtist: track?.artist ?? ""
    readonly property string trackAlbum: track?.album ?? ""
    readonly property string trackArtUrl: ""
    readonly property real length: track?.duration ?? 0
    readonly property real recorded: Math.max(0, track?.position ?? 0)
    readonly property bool isPlaying: !!track?.playing
    readonly property real elapsed: isPlaying ? Math.max(0, now - track.ts) * (track.speed || 1) : 0
    readonly property real position: length > 0 ? Math.min(length, recorded + elapsed) : recorded + elapsed

    // Sample at the track boundary, including when the dashboard is closed.
    readonly property bool atEnd: isPlaying && length > 0 && position >= length
    onAtEndChanged: if (atEnd) refresh()

    readonly property bool canSeek: false
    readonly property bool canTogglePlaying: false
    readonly property bool canGoNext: false
    readonly property bool canGoPrevious: false
    readonly property bool canRaise: false
    readonly property bool canQuit: false
    readonly property bool canPlay: false
    readonly property bool canPause: false

    function stamp(ts: real): string {
        const at = new Date(ts * 1000)
        return Qt.formatDateTime(at, at.toDateString() === Time.date.toDateString() ? "hh:mm" : "MMM d, hh:mm")
    }

    readonly property string status: {
        if (!observing) return "Waiting for Android media"
        if (!media.available) return "Media access unavailable"
        if (isPlaying) return "Playing"
        return trackTitle ? "Paused" : "No active media"
    }

    // A session can first be observed partway through a track. Keep the actual
    // history start time when it covers that session. Preserve repeated plays.
    readonly property var recent: {
        const rows = [...history]
        const matched = new Set()
        for (const session of sessions) {
            const index = history.findIndex((h, i) => !matched.has(i) &&
                h.title === session.title && h.artist === session.artist &&
                h.ts <= session.ts + 5 && session.ts <= h.ts + (h.duration || session.duration || 0) + 5)
            if (index < 0) rows.push(session)
            else matched.add(index)
        }
        return rows.sort((a,b) => b.ts - a.ts).slice(0, 12)
    }

    function refresh(): void {
        reader.sample()
    }

    ActivityReader {
        id: reader
        onSnapshot: data => {
            if (data.recent?.history) root.history = data.recent.history
            if (data.recent?.sessions) root.sessions = data.recent.sessions
            if (current && data.media && data.media.ts > (root.media?.ts ?? 0))
                root.media = data.media
        }
        onCurrentChanged: if (!current) root.media = null
    }
}
