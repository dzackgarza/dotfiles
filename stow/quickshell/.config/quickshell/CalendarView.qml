import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C

Card {
    id: calendar
    readonly property date today: new Date()
    readonly property date shown: new Date(today.getFullYear(),today.getMonth()+Desktop.month,1)
    RowLayout {
        Layout.fillWidth: true
        Label {
            Layout.fillWidth: true
            text: Qt.formatDate(calendar.shown,"MMMM yyyy")
            font.pixelSize: 18
        }
        Pill { text: ""; fill: Theme.raised; onClicked: Desktop.month-- }
        Pill { text: "Today"; fill: Theme.raised; onClicked: Desktop.month=0 }
        Pill { text: ""; fill: Theme.raised; onClicked: Desktop.month++ }
    }
    C.DayOfWeekRow {
        Layout.fillWidth: true
        locale: days.locale
        delegate: Label {
            required property var model
            text: model.shortName
            horizontalAlignment: Text.AlignHCenter
            color: Theme.subtle
        }
    }
    C.MonthGrid {
        id: days
        Layout.fillWidth: true
        Layout.preferredHeight: 225
        month: calendar.shown.getMonth()
        year: calendar.shown.getFullYear()
        delegate: Rectangle {
            required property var model
            radius: 10
            color: model.today ? Theme.green : "transparent"
            Label {
                anchors.centerIn: parent
                text: parent.model.day
                color: parent.model.today ? Theme.base : parent.model.month === days.month ? Theme.ink : Theme.subtle
                opacity: parent.model.month === days.month ? 1 : 0.45
            }
        }
        onClicked: date => Desktop.launch(["gnome-calendar","--date",Qt.formatDate(date,"yyyy-MM-dd")])
        WheelHandler { onWheel: e => Desktop.month -= Math.sign(e.angleDelta.y) }
    }
}
