pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "root:/config"

Singleton {
    id: root
    readonly property var groups: ["claude","codex","openmath"]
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

    // The NW subscription already carries every provider. Fill gaps on the
    // Usage tab only, matching accounts and leaving the rail's sources intact.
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
        // Keep dials in place as local requests complete in different orders.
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
        const now = clockTime
        const data = readings[group]
        if (errors[group]) return {text:"err", tip:errors[group], ink:Theme.red}
        if (!data) return {text:"…", tip:group, ink:Theme.subtle}
        const items = providers.filter(p=>p.provider === group || (group === "claude" && p.provider.startsWith("claude-")))
        let worst = 0
        function compact(rows) {
            const blocked = rows.filter(r=>r.is_exhausted && r.reset_at).map(r=>Date.parse(r.reset_at))
            if (blocked.length) {
                worst = 100
                const diff = Math.max(0, (Math.min(...blocked)-now)/1000)
                return diff <= 3600 ? Math.round(diff/60)+"m" : (diff/3600).toFixed(1)+"h"
            }
            return rows.map(r=>{ worst=Math.max(worst,r.pct_used); return Math.round(r.pct_used) }).join("/")
        }
        const chunks = []
        for (const p of items.filter(p=>p.provider === group)) {
            if (p.status !== "ok") {
                chunks.push(p.status === "rate_limited" ? "429" : "err")
                worst=100
                continue
            }
            const rows = (p.rows??[]).filter(r=>!r.identifier.startsWith("Claude (API Spend"))
            const spark = r=>r.identifier.toLowerCase().includes("spark")
            const basic = rows.filter(r=>!spark(r))
            let label = compact(basic.filter(r=>!r.model))
            if (rows.some(spark)) label += " ϟ"+compact(rows.filter(spark))
            if (p.saved_resets?.available_count) label+=" ↻"+p.saved_resets.available_count
            if (label) chunks.push(label)
            for (const name of [...new Set(basic.map(r=>r.model).filter(Boolean))])
                chunks.push(compact(basic.filter(r=>r.model===name)))
        }
        for (const p of items) if (p.balance != null && p.status === "ok") chunks.push("$"+Math.round(Number(p.balance)))
        return {text:(data.cache ? "~" : "")+(chunks.join(" · ") || "—"), ink:Theme.warn(worst),
                tip:[data.cache, ...items.map(summary),Theme.age(data.captured)].filter(Boolean).join("\n\n")}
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
