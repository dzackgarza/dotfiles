import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications

Card {
    id: card
    required property var note
    property bool compact: false
    readonly property var primary: note.actions.find(a=>a.identifier==="default")
    RowLayout {
        Layout.fillWidth: true
        Image {
            visible: status === Image.Ready
            source: card.note.appIcon ? (card.note.appIcon.startsWith("/") ? "file://"+card.note.appIcon : Quickshell.iconPath(card.note.appIcon, true)) : ""
            sourceSize: Qt.size(20,20)
        }
        Label {
            Layout.fillWidth: true
            text: card.note.appName || "Notification"
            color: card.note.urgency === NotificationUrgency.Critical ? Theme.red : Theme.aqua
        }
        Pill { text: ""; fill: Theme.raised; tip: "Dismiss"; onClicked: card.note.dismiss() }
    }
    RowLayout {
        Layout.fillWidth: true
        Image {
            source: card.note.image
            visible: status === Image.Ready
            sourceSize: Qt.size(68,68)
            fillMode: Image.PreserveAspectFit
            Layout.maximumWidth: 68
            Layout.maximumHeight: 68
        }
        ColumnLayout {
            Layout.fillWidth: true
            Label {
                Layout.fillWidth: true
                text: card.note.summary
                font.bold: true
                wrapMode: Text.Wrap
                maximumLineCount: card.compact ? 2 : 20
            }
            Label {
                Layout.fillWidth: true
                visible: text.length > 0
                text: card.note.body
                color: Theme.subtle
                wrapMode: Text.Wrap
                maximumLineCount: card.compact ? 4 : 100
            }
        }
        TapHandler { onTapped: Alerts.activate(card.note,card.primary) }
    }
    Flow {
        Layout.fillWidth: true
        spacing: 5
        visible: children.length > 1
        Repeater {
            model: card.note.actions.filter(a=>a.identifier !== "default")
            Pill {
                required property var modelData
                text: modelData.text
                fill: Theme.raised
                ink: Theme.aqua
                onClicked: Alerts.activate(card.note,modelData)
            }
        }
    }
}
