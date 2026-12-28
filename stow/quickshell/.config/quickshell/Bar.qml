import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.UPower
import Quickshell.Services.SystemTray
import Quickshell.Widgets

PanelWindow {
    id: bar
    anchors { top: true; left: true; right: true }
    WlrLayershell.namespace: "quickshell-bar"
    margins { left: 5; right: 5; top: 5 }
    implicitHeight: 32
    color: "transparent"
    readonly property var m: Desktop.metrics
    readonly property bool small: width < 1600
    readonly property bool tiny: width < 1200
    readonly property var ws: Hyprland.workspaces.values
    readonly property var numbers: [...new Set([...Array.from({length:10},(_,i)=>i+1),
        ...ws.map(w=>w.id).filter(id=>id>0)])].sort((a,b)=>a-b)
    function open(page) { Desktop.toggle(page,bar.screen) }
    function diskColor(rate) {
        return ["#819697","#73daca","#aad94c","#c2d94c","#ffd173","#ffb454","#f28779","#fc796a"][
            [0.5,2,8,32,96,256,600].filter(t=>rate>=t).length]
    }
    function rate(value) { return value >= 1024 ? (value/1024).toFixed(1)+"G" : Math.round(value) }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Rectangle {
        anchors.fill: parent
        radius: 15
        color: Theme.base
        border.color: Theme.edge
    }
    Row {
        id: spaces
        anchors { left: parent.left; leftMargin: 4; verticalCenter: parent.verticalCenter }
        spacing: 1
        Repeater {
            model: bar.numbers
            Pill {
                required property int modelData
                readonly property var workspace: bar.ws.find(w=>w.id === modelData)
                readonly property int count: workspace?.toplevels.values.length ?? 0
                readonly property bool selected: Hyprland.focusedWorkspace?.id === modelData
                width: bar.tiny ? 23 : bar.small ? 28 : 34
                height: 24
                pad: 0
                text: "" + modelData + (count ? "<sup>"+count+"</sup>" : "")
                rich: Text.RichText
                fill: selected ? Theme.aqua : "transparent"
                ink: hovered ? Theme.ink : selected ? Theme.base : count ? Theme.ink : "#708386"
                tip: "Workspace "+modelData+" · "+count+" windows"
                onClicked: Hyprland.dispatch("workspace "+modelData)
                onScroll: steps => Hyprland.dispatch("workspace e"+(steps>0 ? "+1" : "-1"))
            }
        }
        Pill {
            readonly property var p: Desktop.player
            visible: !!p
            text: (p?.isPlaying ? "" : "") + (bar.small ? "" : "  "+(p?.trackTitle || p?.identity || ""))
            width: Math.min(implicitWidth, Math.max(40, bar.width * 0.13))
            ink: Theme.green
            tip: [p?.identity,p?.trackArtist,p?.trackTitle,p?.trackAlbum].filter(Boolean).join("\n")
            onClicked: p.togglePlaying()
            onRightClick: p.next()
            onMiddle: p.previous()
            onScroll: steps => Desktop.volume(steps * 0.05)
        }
    }
    Pill {
        id: time
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(spaces.x+spaces.width+6, Math.min((bar.width-width)/2, indicators.x-width-7))
        text: Qt.formatDateTime(clock.date, bar.tiny ? "HH:mm" : bar.small ? "ddd MM/dd HH:mm" : "ddd  MM/dd/yy   HH:mm")
        ink: Theme.ink
        fill: "transparent"
        tip: Qt.formatDate(clock.date,"dddd, MMMM d, yyyy")+"\nLeft · Calendar    Right · Month view"
        onClicked: Desktop.launch(["gnome-calendar"])
        onRightClick: bar.open("calendar")
        onScroll: steps => { Desktop.open("calendar",bar.screen); Desktop.month -= steps }
        onExtra: button => Desktop.zone += button === Qt.ForwardButton ? 1 : -1
    }
    Row {
        id: indicators
        anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
        spacing: bar.small ? 3 : 5
        Pill {
            visible: !bar.tiny
            ink: Theme.blue
            text: !bar.m.cores ? "CPU ?" : (bar.small ? "" : bar.m.cores.slice(0,4).map(c=>"▁▂▃▄▅▆▇█"[Math.min(7,Math.floor(c/12.5))]).join("")+" ")+bar.m.cpu+"%"
            tip: "CPU · "+(bar.m.cores?.join("%  ") ?? "No sample")+"%"
            onClicked: bar.open("control")
        }
        Pill {
            visible: !bar.tiny
            text: bar.m.memory ? " "+Theme.bytes(bar.m.memory[0])+(bar.small ? "" : "/"+Theme.bytes(bar.m.memory[1]))+"G" : "RAM ?"
            ink: Theme.blue
            onClicked: bar.open("control")
        }
        Pill {
            visible: !bar.small
            text: bar.m.disk ? " "+Theme.bytes(bar.m.disk[0])+"G" : " ?"
            tip: bar.m.disk ? Theme.bytes(bar.m.disk[0])+" of "+Theme.bytes(bar.m.disk[1])+" GiB free on /" : ""
            onClicked: bar.open("control")
        }
        Pill {
            visible: !bar.tiny
            readonly property var io: bar.m.io
            rich: Text.RichText
            text: io ? "<font color='"+bar.diskColor(io[1])+"'>↑"+bar.rate(io[1])+"</font>  <font color='"+bar.diskColor(io[0])+"'>↓"+bar.rate(io[0])+"</font>" : "I/O ?"
            tip: io ? bar.m.device+"  ·  "+io[4]+"% busy\nRead  "+io[0]+" MiB/s  "+Math.round(io[2]*1000)+" IOPS\nWrite  "+io[1]+" MiB/s  "+Math.round(io[3]*1000)+" IOPS" : ""
            onClicked: Desktop.launch(["kitty","--title","disk-io","-e","iostat","-dx","1"])
            onRightClick: Desktop.launch(["kitty","--title","disk-io-processes","-e","pidstat","-d","1"])
        }
        Pill {
            text: !Desktop.battery?.isPresent ? "Battery ?" : (UPower.onBattery ? " " : " ")+Desktop.percent+"%"+
                (bar.small ? "" : "  "+Desktop.power+"  "+Desktop.eta.replace(" left","").replace(" to full",""))
            tip: Desktop.power+"  "+Desktop.eta+"\nBattery history and forecast"
            ink: Desktop.percent <= 15 ? Theme.red : Desktop.percent <= 30 ? Theme.amber : Theme.green
            onClicked: bar.open("battery")
        }
        Pill {
            text: Desktop.ignoreLid ? "󰌢  " : "󰌢 "
            ink: Desktop.ignoreLid ? Theme.amber : Theme.green
            tip: "Lid close · "+(Desktop.ignoreLid ? "ignore" : Desktop.lidPolicy)
            onClicked: Desktop.lid()
        }
        Pill {
            text: ""
            tip: bar.m.keys ? "Keyboard backlight  "+bar.m.keys.join("/") : "Keyboard backlight unavailable"
            ink: bar.m.keys?.[0] ? Theme.green : Theme.subtle
            enabled: !!bar.m.keys
            onClicked: Desktop.run(["brightnessctl","-q","-d","platform::kbd_backlight","set",String((bar.m.keys[0]+1)%(bar.m.keys[1]+1))])
        }
        Pill {
            readonly property int n: Alerts.items.length
            text: (Alerts.quiet ? "󰂛" : "󰂚") + (n ? " "+n : "")
            ink: !n ? Theme.green : Qt.tint(Theme.amber,Qt.alpha(Theme.red,Math.min(1,n/100)))
            tip: "Notifications · Right-click for do not disturb"
            onClicked: bar.open("notifications")
            onRightClick: Alerts.toggleQuiet()
        }
        Repeater {
            model: Usage.groups
            Pill {
                required property string modelData
                readonly property var info: Usage.entry(modelData)
                width: Math.min(implicitWidth, bar.tiny ? 65 : bar.small ? 114 : 230)
                text: "   "+info.text
                ink: info.ink
                tip: info.tip
                size: 12
                Image {
                    anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                    source: "icons/"+parent.modelData+".svg"
                    sourceSize: Qt.size(15,15)
                }
                onClicked: Usage.open(modelData,bar.screen)
                onRightClick: bar.open("usage")
            }
        }
        Pill {
            text: "󰒓"
            fill: Theme.aqua
            ink: hovered ? Theme.ink : Theme.base
            size: 18
            tip: "Control center · Right-click for projects"
            onClicked: bar.open("control")
            onRightClick: bar.open("projects")
        }
        Repeater {
            model: SystemTray.items
            Item {
                id: tray
                required property var modelData
                implicitWidth: bar.small ? 19 : 23
                implicitHeight: 26
                IconImage {
                    id: icon
                    anchors.centerIn: parent
                    implicitSize: 18
                    source: tray.modelData.icon.toString().includes("dropboxstatus-logo") ? "file:///usr/share/pixmaps/dropbox.svg" : tray.modelData.icon
                    asynchronous: true
                    backer.retainWhileLoading: true
                    visible: status !== Image.Error
                }
                Label { visible: !icon.visible; anchors.centerIn: parent; text: tray.modelData.id.slice(0,1) }
                QsMenuAnchor {
                    id: menu
                    menu: tray.modelData.menu
                    anchor.window: bar
                    anchor.rect.x: tray.mapToItem(bar.contentItem,0,0).x
                    anchor.rect.y: bar.height
                }
                Pill {
                    anchors.fill: parent
                    fill: "transparent"
                    opacity: hovered ? 0.35 : 1
                    tip: tray.modelData.tooltipTitle || tray.modelData.title || tray.modelData.id
                    onClicked: tray.modelData.onlyMenu ? menu.open() : tray.modelData.activate()
                    onMiddle: tray.modelData.secondaryActivate()
                    onRightClick: if (tray.modelData.hasMenu) menu.open()
                    onScroll: steps => tray.modelData.scroll(steps*120,false)
                }
            }
        }
    }
}
