// dwatch 1.3.4 ranks changes and chooses the comparison snapshots. Its
// reports have no JSON flag. Match the numeric suffix so paths can have spaces.
function directories(text, largest, root) {
    const rows = []
    let start = "", end = "", inSizes = false
    for (const line of text.split("\n")) {
        const stamp = line.match(/^\s*(From|To|Snapshot):\s+([\d-]+) ([\d:]+)/)
        if (stamp) {
            const date = new Date(stamp[2] + "T" + stamp[3])
            if (stamp[1] === "From") start = date
            else end = date
        }
        if (line.includes("Current largest:")) inSizes = true
        if (largest && inSizes && !line.trim()) break
        const m = largest
            ? inSizes && line.match(/^(\/.+?)\s+([\d.]+ [KMGT]?B)\s*$/)
            : line.match(/^(\/.+?)\s+([\d.]+ [KMGT]?B)\s+([\d.]+ [KMGT]?B)\s+([+-][\d.]+ [KMGT]?B)\s+[+-]\d+%\s*$/)
        if (!m || m[1] === root) continue
        // dwatch uses powers of 1024 even though its column suffixes say MB/GB.
        const size = s => s.replace(/([KMGT])B$/, "$1iB")
        const value = largest ? m[2] : m[4]
        rows.push({name:m[1], left:largest ? "" : size(m[3]), right:size(value),
                   amount:parseFloat(value) * Math.pow(1024, "BKMGT".indexOf(value.split(" ")[1][0])),
                   tip:largest ? m[1] : m[1] + "\n" + size(m[2]) + "  →  " + size(m[3]),
                   canOpen:(largest ? m[2] : m[3]) !== "0 B"})
    }
    if (!end || (!largest && !start)) throw new Error("Missing snapshot timestamp")
    // A parent and its descendants include the same bytes. Keep the dwatch
    // ranking, nesting smaller changes under the first matching parent.
    const groups = []
    for (const row of rows) {
        const parent = groups.find(r => row.name.startsWith(r.name + "/"))
        if (parent) parent.children.push(row)
        else {
            row.children = []
            groups.push(row)
        }
    }
    return {rows:groups, start, end}
}

function activity(text, processes) {
    const stats = JSON.parse(text).sysstat.hosts[0].statistics[0]
    const rate = k => k >= 1024 ? (k / 1024).toFixed(1) + " MiB/s" : Math.round(k) + " KiB/s"
    return ((processes ? stats.io : stats.disk) ?? []).map(d => {
        const read = processes ? d["kB_rd/s"] : d["rkB/s"]
        const write = processes ? d["kB_wr/s"] : d["wkB/s"]
        const name = processes ? d.cmd + "  ·  " + d.PID : d.disk_device
        return {name, left:rate(read), right:rate(write), amount:read + write,
                tip:processes ? name : d.util + "% busy   ·   " + d["r/s"] + " read IOPS   ·   " + d["w/s"] + " write IOPS"}
    }).sort((a,b) => b.amount - a.amount)
}
