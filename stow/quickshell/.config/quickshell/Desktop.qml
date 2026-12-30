pragma Singleton
import QtQuick
import "root:/services" as Shell
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.Mpris

Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    readonly property string scripts: Quickshell.shellPath("scripts") + "/"
    property int month: 0
    property bool yearView: false
    property var selectedDate: null
    onMonthChanged: selectedDate = null
    onYearViewChanged: if (yearView) selectedDate = null
    readonly property var pages: ["dashboard","media","performance","storage","control","usage","projects","battery","notifications"]
    readonly property var current: display ? Shell.Visibilities.panels[display]?.dashboard : null
    readonly property string page: current?.visibilities.dashboard ? pages[current.state.currentTab] : ""
    property var display: null
    property bool pinned: false
    property string error: ""
    property var metrics: ({})
    property bool measured: metrics.cores !== undefined
    readonly property var active: Shell.Hyprland.activeToplevel?.lastIpcObject
    readonly property int pid: active?.pid ?? 0
    readonly property var battery: UPower.displayDevice
    readonly property var sink: Shell.Audio.sink
    readonly property var source: Shell.Audio.source
    readonly property var player: Shell.Players.active
    readonly property int percent: Math.round(100 * (battery?.percentage ?? 0))
    readonly property bool pluggedIn: !UPower.onBattery
    readonly property bool charging: pluggedIn && battery?.state === UPowerDeviceState.Charging
    readonly property bool discharging: !pluggedIn && battery?.state === UPowerDeviceState.Discharging
    readonly property var prediction: forecast.snapshot
    readonly property int batteryMode: charging ? 1 : discharging ? 2 : 0
    readonly property bool forecastReady: {
        if (!batteryMode || prediction.mode !== batteryMode) return false
        const age = Shell.Time.date.getTime() / 1000 - prediction.stamp
        return age >= -2 && age < 90
    }
    readonly property int etaMinutes: discharging && forecastReady ? prediction.minutes : 0
    FileView {
        id: forecast
        property var snapshot: ({})
        path: root.home + "/.local/state/quickshell/battery-forecast.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                snapshot = JSON.parse(text())
            } catch (e) {
                snapshot = ({})
            }
        }
        onLoadFailed: snapshot = ({})
    }
    readonly property string etaShort: etaMinutes > 0
        ? Math.floor(etaMinutes / 60) + ":" + String(etaMinutes % 60).padStart(2, "0")
        : ""
    readonly property string eta: {
        if (charging) return "Charging"
        if (pluggedIn) return battery?.state === UPowerDeviceState.PendingCharge ? "Charging paused" : "Plugged in"
        return etaMinutes > 0 ? Theme.duration(etaMinutes * 60) + " left" : "Estimating…"
    }
    readonly property string power: battery?.isPresent ? Math.abs(battery.changeRate).toFixed(2) + "W" : ""
    readonly property bool ignoreLid: inhibit.running
    property string lidPolicy: ""
    property var updates: ({})
    readonly property bool dark: !Shell.Colours.light
    function open(name, screen) {
        display = screen ?? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        const panel = Shell.Visibilities.panels[display]
        if (!panel) return
        panel.dashboard.state.currentTab = Math.max(0,pages.indexOf(name))
        panel.visibilities.dashboard = true
    }
    function toggle(name, screen) {
        if (page === name && (!screen || display === screen)) close()
        else open(name,screen)
    }
    function close() {
        pinned = false
        if (current) current.visibilities.dashboard = false
    }
    function launch(argv) {
        Quickshell.execDetached(argv)
        if (!pinned) close()
    }
    function run(argv) {
        if (action.running) return
        error = ""
        action.exec(argv)
    }
    function volume(delta) {
        if (sink?.audio) sink.audio.volume = Math.min(1.5, Math.max(0, sink.audio.volume + delta))
    }
    function brightness(percent) {
        run(["brightnessctl","-q","-c","backlight","set",Math.max(1,Math.round(percent))+"%"])
    }
    function cycleKeys() {
        const k = metrics.keys
        if (k) run(["brightnessctl","-q","-d","platform::kbd_backlight","set",String((k[0]+1)%(k[1]+1))])
    }
    property bool storageProcesses: false
    function openStorage(processes = false) {
        storageProcesses = processes
        open("storage")
    }
    function lid() {
        if (inhibit.running) inhibit.running = false
        else inhibit.running = true
    }
    function updatePid() {
        if (samples.running) samples.write(pid + "\n")
    }
    onPidChanged: updatePid()
    onPageChanged: {
        if (page !== "storage") storageProcesses = false
        if (page === "media" || page === "dashboard") Shell.PhoneMedia.refresh()
        if (page !== "dashboard") { month = 0; yearView = false; selectedDate = null }
        if (page === "control") {
            updateStatus.running = true
        }
    }

    Process {
        id: samples
        running: true
        stdinEnabled: true
        command: ["python3", "-B", root.scripts+"metrics.py"]
        onStarted: root.updatePid()
        stdout: SplitParser { onRead: line => root.metrics = JSON.parse(line) }
        onExited: { root.metrics = ({}); restart.start() }
    }
    Timer { id: restart; interval: 3000; onTriggered: samples.running = true }
    Process {
        id: action
        stderr: StdioCollector { onStreamFinished: if (text.trim()) root.error = text.trim() }
        onExited: code => {
            if (code && !root.error) root.error = "Command failed (" + code + ")"
        }
    }
    Process {
        id: updateStatus
        command: ["python3",root.home+"/.config/hypr/scripts/systemupdate.py","--check"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) root.updates = JSON.parse(text) }
    }
    Process {
        running: true
        command: ["systemd-analyze","cat-config","systemd/logind.conf"]
        stdout: StdioCollector {
            onStreamFinished: {
                let action = "", operations = ""
                for (const line of text.split("\n")) {
                    if (line.startsWith("HandleLidSwitch=")) action = line.split("=")[1].trim()
                    if (line.startsWith("SleepOperation=")) operations = line.split("=")[1].trim()
                }
                root.lidPolicy = action === "sleep" && operations === "hibernate" ? "hibernate" : action
            }
        }
    }
    Process {
        id: inhibit
        command: ["systemd-inhibit","--what=handle-lid-switch","--who=Quickshell","--why=Ignore lid close","--mode=block","sleep","infinity"]
        onExited: code => { if (code > 0) root.error = "Cannot inhibit lid close" }
    }
    Component.onCompleted: Hyprland.refreshToplevels()
}
