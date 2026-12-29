pragma Singleton

import "root:/" as Laptop
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property var sample: Laptop.Desktop.metrics
    readonly property real cpuPerc: (sample.cpu ?? 0) / 100
    property real cpuTemp
    readonly property var gpu: sample.gpu ?? null
    readonly property real memUsed: (sample.memory?.[0] ?? 0) / 1024
    readonly property real memTotal: (sample.memory?.[1] ?? 0) / 1024
    readonly property real memPerc: memTotal > 0 ? memUsed / memTotal : 0
    readonly property var disk: sample.disk
    readonly property real storageUsed: (disk?.used ?? 0) / 1024
    readonly property real storageTotal: (disk?.total ?? 0) / 1024
    readonly property real storagePerc: (disk?.percent ?? 0) / 100
    readonly property string storageFree: disk?.total ? Laptop.Theme.bytes(disk.free) + " GiB free" : "Disk unavailable"
    readonly property string storageSummary: {
        if (!disk?.total) return ""
        const reserved = disk.total - disk.used - disk.free
        const used = Laptop.Theme.bytes(disk.used) + " of " + Laptop.Theme.bytes(disk.total) + " GiB used on /"
        return used + "\n" + disk.percent + "% of usable space" +
            (reserved > 0 ? " · " + Laptop.Theme.bytes(reserved) + " GiB reserved" : "")
    }

    property int refCount

    function formatKib(kib: real): var {
        const mib = 1024;
        const gib = 1024 ** 2;
        const tib = 1024 ** 3;

        if (kib >= tib)
            return {
                value: kib / tib,
                unit: "TiB"
            };
        if (kib >= gib)
            return {
                value: kib / gib,
                unit: "GiB"
            };
        if (kib >= mib)
            return {
                value: kib / mib,
                unit: "MiB"
            };
        return {
            value: kib,
            unit: "KiB"
        };
    }

    Timer {
        running: root.refCount > 0
        interval: 3000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            sensors.running = true;
        }
    }

    Process {
        id: sensors

        command: ["sensors"]
        environment: ({
                LANG: "C",
                LC_ALL: "C"
            })
        stdout: StdioCollector {
            onStreamFinished: {
                let cpuTemp = text.match(/(?:Package id [0-9]+|Tdie):\s+((\+|-)[0-9.]+)(°| )C/);
                if (!cpuTemp)
                    // If AMD Tdie pattern failed, try fallback on Tctl
                    cpuTemp = text.match(/Tctl:\s+((\+|-)[0-9.]+)(°| )C/);

                if (cpuTemp)
                    root.cpuTemp = parseFloat(cpuTemp[1]);
            }
        }
    }
}
