pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import QtQuick

Singleton {
    id: root

    readonly property string identity: "Phone"
    property var media: null
    property var heard: null
    property var finished: []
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
    onAtEndChanged: if (atEnd) boundary.restart()
    Timer {
        id: boundary
        interval: 1100
        onTriggered: root.refresh()
    }

    readonly property bool controllable: !!track?.package && !!trackTitle
    readonly property bool canSeek: controllable && !!track.canSeek && length > 0
    readonly property bool canTogglePlaying: controllable
    readonly property bool canGoNext: controllable
    readonly property bool canGoPrevious: controllable
    readonly property bool canRaise: false
    readonly property bool canQuit: false
    readonly property bool canPlay: controllable && !isPlaying
    readonly property bool canPause: controllable && isPlaying

    function play(): void { if (canPlay) reader.control(track, "play", 0) }
    function pause(): void { if (canPause) reader.control(track, "pause", 0) }
    function togglePlaying(): void { isPlaying ? pause() : play() }
    function next(): void { if (canGoNext) reader.control(track, "next", 0) }
    function previous(): void { if (canGoPrevious) reader.control(track, "previous", 0) }
    function seekTo(seconds: real): void {
        if (canSeek) reader.control(track, "seek", Math.min(length, Math.max(0, seconds)))
    }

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
    function mergePlays(known, additions): var {
        const rows = [...known]
        const matched = new Set()
        for (const session of additions) {
            const index = known.findIndex((h, i) => !matched.has(i) &&
                h.title === session.title && h.artist === session.artist &&
                h.ts <= session.ts + 5 && session.ts <= h.ts + (h.duration || session.duration || 0) + 5)
            if (index < 0) rows.push(session)
            else matched.add(index)
        }
        return rows.sort((a,b) => b.ts - a.ts).slice(0, 12)
    }

    readonly property var recent: mergePlays(mergePlays(history, sessions), finished)

    function accept(next): void {
        if (!next || next.ts <= (media?.ts ?? 0) || now - next.ts >= 28) return
        const changed = heard && (heard.title !== next.title || heard.artist !== next.artist || heard.app !== next.app)
        if (changed) {
            finished = [heard, ...finished].slice(0, 12)
            heard = null
            // Android can deliver new metadata before resetting the old position.
            if (next.playing && next.position > 3 && media?.playing &&
                (atEnd || Math.abs(next.position - position) < 3 ||
                 (next.duration > 0 && next.position >= next.duration))) {
                next = Object.assign({}, next, {position: 0})
                settle.restart()
            }
        }
        if (!heard && next.title && next.playing)
            heard = {title: next.title, artist: next.artist, app: next.app, duration: next.duration, ts: next.ts}
        media = next
    }

    Timer {
        id: settle
        interval: 2500
        onTriggered: root.refresh()
    }

    function refresh(): void {
        reader.sample()
    }

    ActivityReader {
        id: reader
        onSnapshot: data => {
            if (data.recent?.history) root.history = data.recent.history
            if (data.recent?.sessions) root.sessions = data.recent.sessions
            if (current) root.accept(data.media)
        }
        onCurrentChanged: if (!current) root.media = null
    }
}
