function bytes(value) {
    const power = Math.min(4, Math.max(0, Math.floor(Math.log2(value || 1) / 10)))
    return (value / Math.pow(1024, power)).toFixed(power ? 1 : 0) + [" B"," KiB"," MiB"," GiB"," TiB"][power]
}

function directories(text, largest) {
    const data = JSON.parse(text)
    const groups = []
    for (const row of data.rows.sort((a,b) => a.name.length - b.name.length)) {
        row.left = largest ? "" : bytes(row.size)
        row.right = (largest ? "" : "+") + bytes(row.amount)
        row.tip = row.name + "\n" + row.period
        const parent = groups.find(group => row.name.startsWith(group.name + "/"))
        if (parent) parent.children.push(row)
        else {
            row.children = []
            groups.push(row)
        }
    }
    return {rows:groups, periods:data.periods}
}

function activity(samples, seconds) {
    const totals = new Map()
    for (const sample of samples) {
        for (const d of sample) {
            const read = Math.max(0, +d["kB_rd/s"])
            const write = Math.max(0, +d["kB_wr/s"])
            if (!(read + write > 0)) continue
            const key = d.cmd + "  ·  " + d.PID
            const row = totals.get(key) || {name:d.cmd, pid:+d.PID, read:0, write:0}
            row.read += read * 1024
            row.write += write * 1024
            totals.set(key, row)
        }
    }
    const rows = Array.from(totals.values())
    for (const row of rows) {
        row.amount = (row.read + row.write) * seconds
        row.left = bytes(row.read / samples.length) + "/s"
        row.right = bytes(row.write / samples.length) + "/s"
        row.tip = row.name + "  ·  PID " + row.pid + "\n" + bytes(row.amount) + " read + written"
    }
    return {rows}
}

function sorted(rows, key, descending, expanded) {
    function compare(a,b) {
        const order = key === "name" ? a.name.localeCompare(b.name) : a[key] - b[key]
        return (descending ? -order : order) || a.name.localeCompare(b.name) || (a.pid || 0) - (b.pid || 0)
    }
    const result = []
    for (const row of rows.slice().sort(compare)) {
        result.push(row)
        if (row.children && row.name === expanded) result.push(...row.children.slice().sort(compare))
    }
    return result
}
