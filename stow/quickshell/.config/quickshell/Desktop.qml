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
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging
    readonly property bool discharging: battery?.state === UPowerDeviceState.Discharging
    readonly property int etaMinutes: {
        if (!charging && !discharging) return 0
        const seconds = charging ? battery.timeToFull : battery.timeToEmpty
        if (seconds > 0) return Math.ceil(seconds / 60)
        // During a power-source change UPower may have energy and rate first.
        const wh = charging ? battery.energyCapacity - battery.energy : battery.energy
        const watts = Math.abs(battery.changeRate)
        return watts > 0 && wh > 0 ? Math.ceil(60 * wh / watts) : 0
    }
    readonly property string batteryStatus: {
        if (battery?.state === UPowerDeviceState.FullyCharged) return "Full"
        if (battery?.state === UPowerDeviceState.Empty) return "Empty"
        if (battery?.state === UPowerDeviceState.PendingCharge) return "Hold"
        return "…"
    }
    readonly property string etaShort: etaMinutes > 0
        ? Math.floor(etaMinutes / 60) + ":" + String(etaMinutes % 60).padStart(2, "0")
        : batteryStatus
    readonly property string eta: etaMinutes > 0
        ? Theme.duration(etaMinutes * 60) + (charging ? " to full" : " left")
        : batteryStatus === "…" ? "Estimating…" : batteryStatus === "Hold" ? "Charging paused" : batteryStatus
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
    // Storage subviews are ordered as folders, /tmp, devices and processes.
    property int storageMode: 0
    function openStorage(mode) {
        storageMode = mode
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
        if (page !== "storage") storageMode = 0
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
        stdout: SplitParser { onRead: line => { if (line.startsWith("HandleLidSwitch=")) root.lidPolicy = line.split("=")[1] } }
    }
    Process {
        id: inhibit
        command: ["systemd-inhibit","--what=handle-lid-switch","--who=Quickshell","--why=Ignore lid close","--mode=block","sleep","infinity"]
        onExited: code => { if (code > 0) root.error = "Cannot inhibit lid close" }
    }
    Component.onCompleted: Hyprland.refreshToplevels()
}
