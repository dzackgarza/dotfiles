pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "root:/widgets"
import "root:/config"

ColumnLayout {
    id: root
    spacing: Appearance.spacing.large

    // Coordinator apps/nw/usage uses one reading for each distinct limit.
    // Pair neighbouring windows of the same account on Performance's two arcs.
    readonly property var limits: {
        const result = []
        for (const account of Usage.dialProviders) {
            const rows = (account.rows ?? []).filter(r => account.rows.length === 1 ||
                !r.identifier.startsWith("Claude Console credits:"))
            for (let i = 0; i < Math.max(1, rows.length); i += 2)
                result.push({ account, first: rows[i], second: rows[i + 1] })
        }
        return result
    }

    function name(p) {
        const names = {claude: "Claude", "claude-console": "Claude API", "claude-duet": "Claude Duet",
                       antigravity: "AGY", copilot: "Copilot"}
        const title = names[p.provider] || p.display_name || ""
        const multiple = Usage.dialProviders.some(q => q.provider === p.provider && q.account !== p.account)
        return multiple && p.account ? title + " · " + p.account.split("@")[0] : title
    }

    function windowName(row) {
        if (!row) return ""
        const scope = row.identifier.match(/\(([^)]*)\)/)?.[1] || ""
        const periods = {"5h": "5h", daily: "Daily", "daily freebucks": "Daily", "7d": "Weekly",
                         weekly: "Weekly", "30d": "Monthly", monthly: "Monthly", "promo total": "Promo"}
        const model = row.model?.replace(/ models$/i, "").replace(" and ", "/")
        if (model && / models$/i.test(row.model)) return model + (scope.toLowerCase() === "weekly" ? " W" : " " + scope)
        const period = periods[scope.toLowerCase()]
        const label = [model, period || (!model ? scope : "")].filter(Boolean).join(" ") || row.identifier.split(":")[0]
        return row.identifier.startsWith("Claude Duet") && balance(row)
            ? label + " · " + balance(row).split(".")[0] : label
    }

    function percentage(row) {
        return row?.pct_used == null ? "—" : Math.round(row.pct_used) + "%"
    }

    function ink(row, normal) {
        const used = row?.pct_used
        return used == null ? Theme.subtle : row.is_exhausted || used > 85 ? Theme.red : used > 60 ? Theme.amber : normal
    }

    function reset(row) {
        if (!row) return ""
        const left = Date.parse(row.reset_at) - Usage.clockTime
        if (!Number.isFinite(left)) return (row.time_until_reset || "").replace(/^in /, "")
        if (left <= 0) return "Due"
        const m = Math.ceil(left / 60000)
        return m >= 1440 ? Math.floor(m / 1440) + "d " + Math.floor(m / 60) % 24 + "h" : Theme.duration(m * 60)
    }

    function balance(row) {
        return row?.identifier.match(/(\$[\d,.]+) (?:of|left)/)?.[1] || ""
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Appearance.padding.normal
        Layout.rightMargin: Appearance.padding.normal
        spacing: Appearance.spacing.normal

        MaterialIcon {
            text: "schedule"
            color: Theme.subtle
            font.pointSize: 13
        }
        Label {
            Layout.fillWidth: true
            color: Theme.subtle
            text: {
                const stamps = Usage.dialProviders.map(p => Date.parse(p.boardStamp ||
                    Usage.readings[Usage.groupFor(p)]?.captured)).filter(Number.isFinite)
                if (!stamps.length) return Usage.refreshing ? "Refreshing…" : "No readings"
                const age = Math.max(0, Math.floor((Usage.clockTime - Math.min(...stamps)) / 60000))
                return !age ? "Just now" : age < 60 ? age + "m ago" : Math.floor(age / 60) + "h ago"
            }
        }
        Pill {
            text: Config.autoStartUsageWindows ? "Auto-start on" : "Auto-start off"
            active: Config.autoStartUsageWindows
            tip: "Send one minimal Claude or Codex request at a fresh reset to start its five-hour window. Uses quota."
            onClicked: Config.autoStartUsageWindows = !Config.autoStartUsageWindows
        }
        Pill {
            text: Usage.refreshing ? "Refreshing…" : "Refresh"
            enabled: !Usage.refreshing
            onClicked: Usage.refresh()
        }
    }

    Label {
        visible: !!text
        Layout.fillWidth: true
        text: Object.values(Usage.errors).filter(Boolean).join("   ")
        color: Theme.red
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 3
        rowSpacing: Appearance.spacing.large
        columnSpacing: 0
        Repeater {
            // Preserve hover and ring animations across collector updates.
            model: root.limits.length

            Item {
                id: cell
                required property int index
                readonly property var account: root.limits[index]?.account ?? ({})
                readonly property var main: root.limits[index]?.first
                readonly property var other: root.limits[index]?.second
                readonly property var saved: account.saved_resets
                readonly property string url: saved?.usage_url || ""
                readonly property string money: root.balance(main) || (account.balance != null ? "$" + Number(account.balance).toFixed(2) : "")
                readonly property string cache: account.cached ? Usage.readings.claude?.cache || "" : ""
                readonly property string details: {
                    const lines = [cache, account.boardStamp ? "Coordinator · " + Theme.age(account.boardStamp) : "", Usage.summary(account)]
                    for (const r of account.rows ?? [])
                        if (r.reset_at) lines.push(root.windowName(r) + "  " + Qt.formatDateTime(new Date(r.reset_at), "ddd d MMM  HH:mm"))
                    if (saved) lines.push(saved.applicable_now_count + " usable now")
                    if (url) lines.push("Open usage page ↗")
                    return lines.filter(Boolean).join("\n")
                }

                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: header.height + ring.height + Appearance.spacing.small

                Row {
                    id: header
                    anchors.horizontalCenter: ring.horizontalCenter
                    spacing: 5
                    Label {
                        width: Math.min(implicitWidth, 170)
                        font.pointSize: 13
                        font.weight: Font.DemiBold
                        color: hover.hovered && cell.url ? Theme.aqua : Theme.ink
                        text: (cell.cache ? "~" : "") + root.name(cell.account)
                    }
                    MaterialIcon {
                        visible: !!cell.url
                        anchors.verticalCenter: parent.verticalCenter
                        text: "north_east"
                        font.pointSize: 11
                        color: Theme.subtle
                    }
                    Label {
                        visible: !!cell.saved?.available_count
                        text: "↻ " + (cell.saved?.available_count ?? 0)
                        color: cell.saved?.applicable_now_count ? Theme.green : Theme.subtle
                    }
                }

                ResourceRing {
                    id: ring
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: -30
                    anchors.bottom: parent.bottom
                    primaryMult: 0.75
                    value1: (cell.main?.pct_used ?? 0) / 100
                    value2: (cell.other?.pct_used ?? 0) / 100
                    split: !!cell.other
                    fg1: root.ink(cell.main, Theme.aqua)
                    fg2: root.ink(cell.other, Theme.green)
                    bg1: Qt.alpha(fg1, 0.22)
                    bg2: Qt.alpha(fg2, 0.22)
                }

                Column {
                    anchors.centerIn: ring
                    spacing: 1
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.percentage(cell.main)
                        font.pointSize: 22
                        color: ring.fg1
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: cell.main ? root.windowName(cell.main) : cell.account.status === "rate_limited" ? "Rate limited" : "No data"
                        width: Math.min(implicitWidth, ring.width - 32)
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: !!text
                        color: Theme.subtle
                        font.pointSize: 10
                        text: cell.other ? root.reset(cell.main) : ""
                    }
                }

                Column {
                    anchors.horizontalCenter: ring.right
                    anchors.horizontalCenterOffset: 29
                    anchors.top: ring.verticalCenter
                    anchors.topMargin: 9
                    spacing: 1
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: cell.other ? root.percentage(cell.other) : cell.money || root.reset(cell.main)
                        color: cell.other ? ring.fg2 : Theme.ink
                        font.pointSize: cell.other ? 14 : 12
                        font.weight: Font.Medium
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(implicitWidth, 96)
                        text: cell.other ? root.windowName(cell.other) : cell.money ? "left" : root.reset(cell.main) ? "to reset" : ""
                        color: Theme.subtle
                        font.pointSize: 10
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: cell.other ? root.reset(cell.other) : ""
                        color: Theme.subtle
                        font.pointSize: 10
                    }
                }

                HoverHandler {
                    id: hover
                    cursorShape: cell.url ? Qt.PointingHandCursor : Qt.ArrowCursor
                }
                TapHandler { enabled: !!cell.url; onTapped: Qt.openUrlExternally(cell.url) }
                Controls.ToolTip.visible: hover.hovered
                Controls.ToolTip.delay: 350
                Controls.ToolTip.text: details
            }
        }
    }
}
