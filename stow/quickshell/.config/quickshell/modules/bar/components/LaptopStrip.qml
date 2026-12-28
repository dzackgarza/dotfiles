pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import "root:/widgets"
import "root:/services"
import "root:/config"
import "root:/" as Laptop

StyledRect {
    id: strip
    property bool compact
    readonly property var m: Laptop.Desktop.metrics
    radius: Appearance.rounding.full
    color: Colours.palette.m3surfaceContainer
    implicitWidth: Config.bar.sizes.innerHeight + Appearance.padding.small*2
    implicitHeight: entries.implicitHeight + Appearance.padding.normal*2

    component Entry: Item {
        id: entry
        property string glyph
        property string image
        property string value
        readonly property bool hovered: hover.hovered
        property string tip
        property color ink: Colours.palette.m3primary
        default property alias content: interactions.data
        implicitWidth: strip.width
        implicitHeight: (strip.compact ? 21 : 26) + (value ? 14 : 0)
        MaterialIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            text: entry.glyph
            visible: !!text
            color: entry.ink
            font.pointSize: strip.compact ? 12 : 14
        }
        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            source: entry.image
            visible: !!entry.image
            sourceSize: Qt.size(17,17)
        }
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
            text: entry.value
            color: entry.ink
            font.pointSize: 8
            font.weight: 600
        }
        Item {
            id: interactions
            anchors.fill: parent
            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
            Controls.ToolTip.visible: hover.hovered && !!entry.tip
            Controls.ToolTip.text: entry.tip
            Controls.ToolTip.delay: 260
        }
    }

    Column {
        id: entries
        anchors.centerIn: parent
        spacing: 2
        Entry {
            visible: !!Players.active
            onHoveredChanged: if (hovered && Players.phone) PhoneMedia.refresh()
            glyph: Players.phone ? "smartphone" : Players.active?.isPlaying ? "pause" : "play_arrow"
            tip: [Players.phone ? PhoneMedia.status : Players.active?.identity,Players.active?.trackArtist,Players.active?.trackTitle].filter(Boolean).join("\n")
            TapHandler { onTapped: Players.phone ? Laptop.Desktop.toggle("media") : Players.active?.togglePlaying() }
            TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: if (!Players.phone) Players.active?.previous() }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: if (!Players.phone) Players.active?.next() }
            WheelHandler { enabled: !Players.phone; onWheel: e=>Laptop.Desktop.volume(Math.sign(e.angleDelta.y)*0.05) }
        }
        Entry {
            glyph: "tune"
            tip: strip.m.cores ? "Controls · CPU "+strip.m.cpu+"%\nRAM "+strip.m.memory.map(Laptop.Theme.bytes).join(" / ")+" GiB\nDisk "+Laptop.Theme.bytes(strip.m.disk[0])+" GiB free" : "Controls"
            value: !strip.compact && strip.m.cores ? strip.m.cpu+"%" : ""
            TapHandler { onTapped: Laptop.Desktop.toggle("control") }
        }
        Entry {
            glyph: "swap_vert"
            tip: strip.m.io ? strip.m.device+"   "+strip.m.io[4]+"% busy\nWrite "+strip.m.io[1]+" MiB/s   "+Math.round(strip.m.io[3]*1000)+" IOPS\nRead "+strip.m.io[0]+" MiB/s   "+Math.round(strip.m.io[2]*1000)+" IOPS" : "Disk I/O"
            TapHandler { onTapped: Laptop.Desktop.diskTool(false) }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: Laptop.Desktop.diskTool(true) }
        }
        Entry {
            glyph: Laptop.Desktop.ignoreLid ? "visibility" : "bedtime"
            tip: "Lid close · "+(Laptop.Desktop.ignoreLid ? "Ignore" : Laptop.Desktop.lidPolicy)
            TapHandler { onTapped: Laptop.Desktop.lid() }
        }
        Entry {
            glyph: "keyboard"
            tip: "Keyboard light · "+(strip.m.keys?.join("/") ?? "Unavailable")
            ink: strip.m.keys?.[0] ? Colours.palette.m3primary : Colours.palette.m3outline
            TapHandler { onTapped: Laptop.Desktop.cycleKeys() }
        }
        Entry {
            glyph: Notifs.quiet ? "notifications_off" : "notifications"
            value: Notifs.list.length ? String(Notifs.list.length) : ""
            tip: "Alerts · Right-click for do not disturb"
            TapHandler { onTapped: Laptop.Desktop.toggle("notifications") }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: Laptop.Alerts.toggleQuiet() }
        }
        Repeater {
            model: Laptop.Usage.groups
            Entry {
                id: usage
                required property string modelData
                readonly property var info: Laptop.Usage.entry(modelData)
                image: "root:/icons/"+modelData+".svg"
                value: info.text.split(/[ ·/]/)[0].slice(0,6)
                ink: info.ink
                tip: info.text+"\n"+info.tip
                TapHandler { onTapped: Laptop.Usage.open(usage.modelData) }
                TapHandler { acceptedButtons: Qt.RightButton; onTapped: Laptop.Desktop.toggle("usage") }
            }
        }
    }
}
