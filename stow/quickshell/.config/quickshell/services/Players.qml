pragma Singleton

import "root:/widgets"
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

Singleton {
    id: root

    readonly property list<MprisPlayer> localPlayers: Mpris.players.values.filter(p => p.ready && p.identity && p.identity !== "playerctld")
    readonly property var list: [...localPlayers, PhoneMedia]
    property var manualActive: null
    readonly property var active: manualActive ?? list.find(p => p.isPlaying)
        ?? localPlayers.find(p => p.identity === "Spotify") ?? list[0] ?? null
    readonly property bool phone: active === PhoneMedia
    onListChanged: if (manualActive && !list.includes(manualActive)) manualActive = null

    function seekTo(fraction: real): void {
        if (!active?.canSeek) return
        if (phone) PhoneMedia.seekTo(fraction * active.length)
        else if (active.positionSupported) active.position = fraction * active.length
    }

    CustomShortcut {
        name: "mediaToggle"
        description: "Toggle media playback"
        onPressed: {
            const active = root.active;
            if (active && active.canTogglePlaying)
                active.togglePlaying();
        }
    }

    CustomShortcut {
        name: "mediaPrev"
        description: "Previous track"
        onPressed: {
            const active = root.active;
            if (active && active.canGoPrevious)
                active.previous();
        }
    }

    CustomShortcut {
        name: "mediaNext"
        description: "Next track"
        onPressed: {
            const active = root.active;
            if (active && active.canGoNext)
                active.next();
        }
    }

    CustomShortcut {
        name: "mediaStop"
        description: "Stop media playback"
        onPressed: { if (!root.phone) root.active?.stop() }
    }

    IpcHandler {
        target: "mpris"

        function getActive(prop: string): string {
            const active = root.active;
            return active ? active[prop] ?? "Invalid property" : "No active player";
        }

        function list(): string {
            return root.list.map(p => p.identity).join("\n");
        }

        function play(): void {
            const active = root.active;
            if (active?.canPlay)
                active.play();
        }

        function pause(): void {
            const active = root.active;
            if (active?.canPause)
                active.pause();
        }

        function playPause(): void {
            const active = root.active;
            if (active?.canTogglePlaying)
                active.togglePlaying();
        }

        function previous(): void {
            const active = root.active;
            if (active?.canGoPrevious)
                active.previous();
        }

        function next(): void {
            const active = root.active;
            if (active?.canGoNext)
                active.next();
        }

        function stop(): void {
            if (!root.phone) root.active?.stop();
        }
    }
}
