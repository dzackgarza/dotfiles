pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import QtQuick

Singleton {
    id: root

    readonly property string identity: "Phone"
    property var event: null
    property var sessions: []
    property var history: []
    readonly property var track: (history[0]?.ts ?? 0) > (event?.ts ?? 0) ? history[0] : event
    readonly property string trackTitle: track?.title ?? ""
    readonly property string trackArtist: track?.artist ?? ""
    readonly property string trackAlbum: track?.album ?? ""
    readonly property string trackArtUrl: ""
    readonly property real length: track?.duration ?? 0
    readonly property real recorded: Math.max(0, track?.position ?? 0)
    readonly property bool observing: oma.current || rack.current
    readonly property real projected: track?.playing && observing
        ? recorded + Math.max(0, Time.date.getTime() / 1000 - track.ts) * (track.speed || 1)
        : recorded
    readonly property bool isPlaying: !!track?.playing && observing && projected < length
    readonly property real position: isPlaying ? projected : Math.min(length, recorded)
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
        if (!track) return "Waiting for phone activity"
        if (isPlaying) return "Playing · estimated"
        if (track.event === "pause") return "Paused " + stamp(track.ts)
        if (track.event === "stopped") return "Stopped " + stamp(track.ts)
        return "Last played " + stamp(track.ts)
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

    function receive(data): void {
        if (data.history) history = data.history
        if (data.event && (!event || data.event.ts > event.ts ||
            (data.event.ts === event.ts && data.event.id >= event.id))) {
            event = data.event
            sessions = data.sessions
        }
    }

    ActivityReader { id: oma; host: "oma"; onSnapshot: data => root.receive(data) }
    ActivityReader { id: rack; host: "rack"; onSnapshot: data => root.receive(data) }
}
