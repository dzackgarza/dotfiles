import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth as BlueZ
import Quickshell.Networking as NM
import Quickshell.Services.UPower
import "root:/services"
import "root:/widgets"
import "root:/config"

ColumnLayout {
    id: panel
    spacing: Appearance.spacing.normal
    readonly property var m: Desktop.metrics
    readonly property var monitor: Brightness.getMonitorForScreen(Desktop.display)
    readonly property var adapter: BlueZ.Bluetooth.defaultAdapter
    readonly property var profiles: PowerProfiles.hasPerformanceProfile ?
        [PowerProfile.PowerSaver,PowerProfile.Balanced,PowerProfile.Performance] :
        [PowerProfile.PowerSaver,PowerProfile.Balanced]

    component Tile: StyledRect {
        id: tile
        required property string glyph
        required property string title
        required property string detail
        property bool selected: false
        signal tapped()
        Layout.fillWidth: true
        Layout.preferredHeight: 77
        Layout.preferredWidth: 158
        radius: Appearance.rounding.normal
        color: selected ? Colours.palette.m3secondaryContainer : Colours.palette.m3surfaceContainer
        opacity: enabled ? 1 : 0.55
        MaterialIcon {
            id: icon
            anchors.left: parent.left
            anchors.leftMargin: Appearance.padding.large
            anchors.verticalCenter: parent.verticalCenter
            text: tile.glyph
            fill: tile.selected ? 1 : 0
            color: tile.selected ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
        }
        Column {
            anchors.left: icon.right
            anchors.right: parent.right
            anchors.margins: Appearance.padding.normal
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            StyledText { text: tile.title; font.weight: 600; width: parent.width; elide: Text.ElideRight }
            StyledText { text: tile.detail; color: Theme.subtle; width: parent.width; elide: Text.ElideRight; font.pointSize: 10 }
        }
        StateLayer { function onClicked(): void { tile.tapped() } }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.large
        GridLayout {
            columns: 3
            Layout.fillWidth: true
            columnSpacing: 9
            rowSpacing: 9
            Tile {
                glyph: selected ? "wifi" : "wifi_off"
                title: "Wi-Fi"
                selected: NM.Networking.wifiEnabled
                detail: selected ? Network.active?.ssid || "Disconnected" : "Off"
                onTapped: NM.Networking.wifiEnabled = !NM.Networking.wifiEnabled
            }
            Tile {
                glyph: selected ? "bluetooth" : "bluetooth_disabled"
                title: "Bluetooth"
                enabled: !!panel.adapter
                selected: panel.adapter?.enabled ?? false
                detail: !enabled ? "Unavailable" : selected ? Bluetooth.devices.filter(d=>d.connected).map(d=>d.name).join(", ") || "On" : "Off"
                onTapped: panel.adapter.enabled = !panel.adapter.enabled
            }
            Tile {
                glyph: "energy_savings_leaf"
                title: "Power profile"
                detail: PowerProfile.toString(PowerProfiles.profile)
                onTapped: PowerProfiles.profile = panel.profiles[(panel.profiles.indexOf(PowerProfiles.profile)+1)%panel.profiles.length]
            }
            Tile {
                glyph: Desktop.dark ? "dark_mode" : "light_mode"
                title: "Appearance"
                detail: Desktop.scheme.replace(/'/g,"")
                selected: Desktop.dark
                onTapped: Desktop.run(["gsettings","set","org.gnome.desktop.interface","color-scheme",Desktop.dark?"prefer-light":"prefer-dark"])
            }
            Tile {
                glyph: Alerts.quiet ? "notifications_off" : "notifications"
                title: "Do not disturb"
                selected: Alerts.quiet
                detail: selected ? "On" : "Off"
                onTapped: Alerts.toggleQuiet()
            }
            Tile {
                glyph: selected ? "mic_off" : "mic"
                title: "Microphone"
                selected: Audio.source?.audio?.muted ?? false
                enabled: !!Audio.source?.audio
                detail: !enabled ? "Unavailable" : selected ? "Muted" : "On"
                onTapped: Audio.source.audio.muted = !selected
            }
            Tile {
                glyph: "laptop_chromebook"
                title: "Lid close"
                selected: Desktop.ignoreLid
                detail: selected ? "Ignore" : Desktop.lidPolicy || "Unknown"
                onTapped: Desktop.lid()
            }
            Tile {
                glyph: "keyboard"
                title: "Keyboard light"
                enabled: !!panel.m.keys
                selected: !!panel.m.keys?.[0]
                detail: panel.m.keys?.join(" / ") ?? "Unavailable"
                onTapped: Desktop.cycleKeys()
            }
            Tile {
                glyph: "system_update"
                title: "Package updates"
                detail: (Desktop.updates.text ?? "?")+"   "+Theme.age(Desktop.updates.checked_at)
                onTapped: Desktop.run(["python3",Desktop.home+"/.config/hypr/scripts/systemupdate.py","--refresh"])
            }
        }
        VerticalSlider {
            icon: Audio.muted ? "volume_off" : "volume_up"
            value: Audio.volume
            onMoved: Audio.setVolume(value)
            Layout.preferredWidth: 40
            Layout.preferredHeight: 238
        }
        VerticalSlider {
            icon: "brightness_6"
            value: panel.monitor?.brightness ?? 0
            onMoved: panel.monitor?.setBrightness(value)
            Layout.preferredWidth: 40
            Layout.preferredHeight: 238
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Tile {
            glyph: "memory"
            title: panel.m.cores ? panel.m.cpu+"% CPU" : "CPU unavailable"
            detail: panel.m.cores?.slice(0,12).map(c=>"▁▂▃▄▅▆▇█"[Math.min(7,Math.floor(c/12.5))]).join("") ?? ""
            onTapped: Desktop.open("performance")
        }
        Tile {
            glyph: "memory_alt"
            title: "Memory"
            detail: panel.m.memory ? panel.m.memory.map(Theme.bytes).join(" / ")+" GiB" : "Unavailable"
            onTapped: Desktop.open("performance")
        }
        Tile {
            glyph: "hard_disk"
            title: panel.m.disk ? Theme.bytes(panel.m.disk[0])+" GiB free" : "Disk unavailable"
            detail: panel.m.io ? "↑ "+panel.m.io[1]+"  ↓ "+panel.m.io[0]+" MiB/s" : ""
            onTapped: Desktop.diskTool(false)
        }
        Tile {
            glyph: UPower.onBattery ? "battery_full" : "battery_charging_full"
            title: Desktop.percent+"%   "+Desktop.power
            detail: Desktop.eta
            onTapped: Desktop.open("battery")
        }
    }
    Flow {
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: Usage.providers
            Pill {
                required property var modelData
                text: modelData.display_name + (modelData.balance!=null ? " $"+Number(modelData.balance).toFixed(2) : modelData.rows?.length ? "  "+modelData.rows[0].pct_used+"%" : "")
                ink: modelData.status === "ok" ? Theme.aqua : Theme.red
                tip: Usage.summary(modelData)
                onClicked: Desktop.open("usage")
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Pill { text: "Alerts   "+Alerts.items.length; onClicked: Desktop.open("notifications") }
        Pill { text: "Active repos"; onClicked: Desktop.open("projects") }
        Pill { text: "Disk processes"; onClicked: Desktop.diskTool(true) }
        Item { Layout.fillWidth: true }
        Pill { text: "Suspend"; onClicked: Desktop.run(["systemctl","suspend"]) }
        Pill { text: "Hibernate"; onClicked: Desktop.run(["systemctl","hibernate"]) }
        Pill { text: "Power menu"; ink: Theme.red; onClicked: { Desktop.close(); Visibilities.getForActive().session=true } }
    }
    Label { visible: !!text; Layout.fillWidth: true; color: Theme.red; text: Desktop.error }
}
