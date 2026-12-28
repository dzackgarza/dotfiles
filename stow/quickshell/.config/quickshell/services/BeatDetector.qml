pragma Singleton

import "root:/" as Laptop
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property real bpm

    Process {
        running: !Players.phone && ["media", "dashboard"].includes(Laptop.Desktop.page) && (Players.active?.isPlaying ?? false)
        command: ["python3", "-B", Quickshell.shellPath("scripts/beat.py")]
        onExited: root.bpm = 0
        stdout: SplitParser {
            onRead: data => {
                const match = data.match(/BPM: ([0-9]+\.[0-9])/);
                if (match)
                    root.bpm = parseFloat(match[1]);
            }
        }
    }
}
