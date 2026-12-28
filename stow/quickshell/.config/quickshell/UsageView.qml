import QtQuick
import QtQuick.Layouts
import "root:/widgets"
import "root:/config"

ColumnLayout {
    id: root
    spacing: Appearance.spacing.normal
    RowLayout {
        Layout.fillWidth: true
        StyledText {
            Layout.fillWidth: true
            text: Usage.readings.claude?.cache || (Usage.refreshing ? "Refreshing accounts…" : "Account limits and reset times")
            color: Theme.subtle
        }
        Pill {
            text: Config.autoStartUsageWindows ? "Auto-start on" : "Auto-start off"
            active: Config.autoStartUsageWindows
            tip: "Send one minimal Claude or Codex request at a fresh reset to start its five-hour window. Uses quota."
            onClicked: Config.autoStartUsageWindows = !Config.autoStartUsageWindows
        }
        Pill { text: "Refresh"; enabled: !Usage.refreshing; onClicked: Usage.refresh() }
    }
    Label {
        visible: !!text
        Layout.fillWidth: true
        text: Object.values(Usage.errors).filter(Boolean).join("   ")
        color: Theme.red
    }
    GridLayout {
        columns: 2
        columnSpacing: Appearance.spacing.normal
        rowSpacing: Appearance.spacing.normal
        Repeater {
            model: Usage.providers
            Card {
                id: provider
                required property var modelData
                readonly property var p: modelData
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: 396
                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        Layout.fillWidth: true
                        font.pointSize: 13
                        font.weight: 600
                        text: provider.p.display_name + (provider.p.account && provider.p.account!=="default" ? "   "+provider.p.account : "")
                    }
                    Label {
                        text: provider.p.balance!=null ? "$"+Number(provider.p.balance).toFixed(2) : provider.p.status.replaceAll("_"," ")
                        color: provider.p.status==="ok" ? Theme.aqua : Theme.red
                    }
                }
                Repeater {
                    model: provider.p.rows ?? []
                    ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 5
                        RowLayout {
                            Layout.fillWidth: true
                            Label { Layout.fillWidth: true; text: modelData.identifier }
                            Label { color: Theme.subtle; text: modelData.time_until_reset || "" }
                            Label { text: Math.round(modelData.pct_used)+"%"; color: Theme.warn(modelData.pct_used) }
                        }
                        Meter { value: modelData.pct_used/100; accent: Theme.warn(modelData.pct_used) }
                    }
                }
                Repeater {
                    model: provider.p.availability ?? []
                    Label {
                        required property var modelData
                        Layout.fillWidth: true
                        text: modelData.name + "   " + (modelData.available_now ? "Available" : modelData.available_when ? Qt.formatDateTime(new Date(modelData.available_when),"ddd HH:mm") : "Unavailable")
                        color: modelData.available_now ? Theme.green : Theme.amber
                    }
                }
                Label {
                    visible: !!text
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    color: Theme.red
                    text: (provider.p.errors ?? []).map(e=>e.message).join("\n")
                }
                RowLayout {
                    visible: !!provider.p.saved_resets
                    Label {
                        Layout.fillWidth: true
                        color: Theme.subtle
                        text: (provider.p.saved_resets?.available_count ?? 0)+" saved resets · "+(provider.p.saved_resets?.applicable_now_count ?? 0)+" usable now"
                    }
                    Pill { text: "Usage page ↗"; fill: Theme.raised; onClicked: Qt.openUrlExternally(provider.p.saved_resets.usage_url) }
                }
            }
        }
    }
}
