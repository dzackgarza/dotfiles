pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "root:/config"

Singleton {
    id: root
    readonly property var groups: ["claude","codex","openmath","antigravity"]
    property var readings: ({})
    property var errors: ({})
    function groupFor(p) {
        if (p.provider.startsWith("claude-")) return "claude"
        return groups.includes(p.provider) ? p.provider : "others"
    }
    readonly property var providers: {
        const result = []
        for (const group of [...groups, "others"])
            for (const p of readings[group]?.providers ?? [])
                if (groupFor(p) === group) result.push(p)
        return result
    }

    readonly property var dialProviders: {
        const board = readings.claude
        const age = clockTime - Date.parse(board?.captured)
        const result = providers.slice()
        for (const p of age < 360000 ? board.providers : []) {
            if (groupFor(p) === "claude" || p.status !== "ok" || !p.rows?.length) continue
            const index = providers.findIndex(q => q.provider === p.provider && (q.account || "default") === (p.account || "default"))
            const previous = providers[index]
            if (previous?.status === "ok" && previous.rows?.length) continue
            const fallback = Object.assign({}, p, {boardStamp: board.captured, errors: previous?.errors ?? []})
            if (index < 0) result.push(fallback)
            else result[index] = fallback
        }
        const order = ["claude", "claude-console", "claude-duet", "codex", "openmath",
                       "antigravity", "freebuff", "copilot", "kiro"]
        const rank = p => order.includes(p.provider) ? order.indexOf(p.provider) : order.length
        return result.sort((a, b) => rank(a) - rank(b) || a.provider.localeCompare(b.provider) ||
            (a.account || "").localeCompare(b.account || ""))
    }
    readonly property bool refreshing: extra.running
    property real clockTime: Date.now()
    function summary(p) {
        let lines = [p.display_name + (p.account && p.account !== "default" ? " · "+p.account : "")]
        for (const row of p.rows ?? [])
            lines.push(row.identifier + "  " + row.pct_used+"%   "+(row.time_until_reset || ""))
        for (const a of p.availability ?? [])
            lines.push(a.name + "  " + (a.available_now ? "Available" : a.available_when || "Unavailable"))
        if (p.saved_resets) lines.push("Saved resets  "+p.saved_resets.available_count)
        if (p.balance != null) lines.push("$"+Number(p.balance).toFixed(2))
        for (const e of p.errors ?? []) lines.push(e.message)
        return lines.join("\n")
    }
    function entry(group) {
        const data = readings[group]
        if (errors[group]) return {text: "err", tip: errors[group]}
        if (!data) return {text: "…", tip: group}
        const items = providers.filter(p => p.provider === group ||
            (group === "claude" && p.provider.startsWith("claude-")))
        const tip = [data.cache, ...items.map(summary), Theme.age(data.captured)].filter(Boolean).join("\n\n")
        const provider = items.find(p => p.provider === group)
        if (!provider || provider.status !== "ok")
            return {text: provider?.status === "rate_limited" ? "429" : "err", tip}
        const rows = (provider.rows ?? []).filter(r => !r.identifier.startsWith("Claude (API Spend"))
        const basic = rows.filter(r => !r.identifier.toLowerCase().includes("spark"))
        const primary = basic.find(r => !r.model) ?? basic[0] ?? rows[0]
        if (!primary) return {text: "—", tip}
        const windows = basic.length ? basic.filter(r => r.model === primary.model) : rows
        const exhausted = r => group === "antigravity" ? r.pct_used >= 99 : r.is_exhausted
        const resets = windows.filter(r => exhausted(r) && r.reset_at)
            .map(r => Date.parse(r.reset_at)).filter(Number.isFinite)
        if (resets.length) {
            const seconds = Math.max(0, (Math.min(...resets) - clockTime) / 1000)
            const hours = seconds / 3600
            const text = seconds <= 3600 ? Math.round(seconds / 60) + "m" :
                (hours >= 100 ? Math.round(hours) : hours.toFixed(1)) + "h"
            return {text, percent: 100, tip}
        }
        if (!Number.isFinite(primary.pct_used)) return {text: "—", tip}
        const percent = exhausted(primary) ? 100 : Math.round(primary.pct_used)
        return {text: percent + "%", percent, tip}
    }
    function open(group,screen) {
        const urls = providers.filter(p=>p.provider===group && p.saved_resets?.applicable_now_count>0)
                              .map(p=>p.saved_resets.usage_url)
        if (!urls.length) Desktop.toggle("usage", screen)
        else for (const url of new Set(urls)) Qt.openUrlExternally(url)
    }
    function refresh() {
        for (const proc of workers.instances) if (!proc.running) proc.running = true
        if (!extra.running) extra.running = true
    }
    component Feed: Process {
        id: job
        required property string group
        command: ["python3","-B",Desktop.scripts+"usage.py",group].concat(Config.autoStartUsageWindows ? ["--start-windows"] : [])
        readonly property Connections settings: Connections {
            target: Config
            function onAutoStartUsageWindowsChanged() { if (job.running) job.running = false }
        }
        stdout: SplitParser {
            onRead: line => {
                root.readings = Object.assign({},root.readings,{[job.group]:JSON.parse(line)})
                root.errors = Object.assign({},root.errors,{[job.group]:""})
            }
        }
        onExited: code => {
            if (code > 0) root.errors = Object.assign({},root.errors,{[group]:group + " · collection failed ("+code+")"})
        }
    }
    Variants {
        id: workers
        model: root.groups
        Feed { required property string modelData; group: modelData; running: true }
    }
    Feed { id: extra; group: "others" }
    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: {
            root.clockTime = Date.now()
            for (const proc of workers.instances) if (!proc.running) proc.running = true
            if (Desktop.page === "usage") extra.running = true
        }
    }
    Connections {
        target: Desktop
        function onPageChanged() {
            if (Desktop.page === "usage" || (Desktop.page === "control" && !root.readings.others))
                extra.running = true
        }
    }
}
