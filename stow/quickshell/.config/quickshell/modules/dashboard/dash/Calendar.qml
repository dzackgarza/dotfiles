pragma ComponentBehavior: Bound

import "root:/widgets"
import "root:/services"
import "root:/config"
import QtQuick
import QtQuick.Controls
import "root:/" as Laptop

Column {
    id: root

    anchors.left: parent.left
    anchors.right: parent.right
    property int indexInYear: -1
    property string selectedDate: ""
    readonly property bool compact: indexInYear >= 0
    padding: compact ? Appearance.padding.small : Appearance.padding.large
    spacing: Appearance.spacing.small

    StyledText {
        visible: root.compact || Laptop.Desktop.month !== 0 || root.selectedDate !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.selectedDate || Qt.formatDate(new Date(grid.year, grid.month, 1), "MMMM yyyy")
        color: Colours.palette.m3primary
        TapHandler {
            onTapped: {
                root.selectedDate = ""
                Laptop.Desktop.month = root.compact ? (grid.year - Time.date.getFullYear()) * 12 + grid.month - Time.date.getMonth() : 0
                Laptop.Desktop.yearView = false
            }
        }
    }

    DayOfWeekRow {
        id: days
        visible: !root.compact

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: parent.padding

        delegate: StyledText {
            required property var model

            horizontalAlignment: Text.AlignHCenter
            text: model.shortName
            font.family: Appearance.font.family.sans
            font.weight: 500
        }
    }

    MonthGrid {
        id: grid
        readonly property date shown: new Date(Time.date.getFullYear(), Time.date.getMonth()+Laptop.Desktop.month, 1)
        month: root.compact ? root.indexInYear : shown.getMonth()
        year: shown.getFullYear()
        onMonthChanged: root.selectedDate = ""
        onYearChanged: root.selectedDate = ""
        onClicked: date => {
            Laptop.Desktop.month = (date.getFullYear() - Time.date.getFullYear()) * 12 + date.getMonth() - Time.date.getMonth()
            root.selectedDate = Qt.formatDate(date, "dddd, MMMM d yyyy")
            Laptop.Desktop.yearView = false
        }
        WheelHandler { onWheel: event => Laptop.Desktop.month -= Math.sign(event.angleDelta.y) * (root.compact ? 12 : 1) }

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: parent.padding

        spacing: root.compact ? 1 : 3

        delegate: Item {
            id: day

            required property var model

            implicitWidth: implicitHeight
            implicitHeight: text.implicitHeight + (root.compact ? 2 : Appearance.padding.small * 2)

            StyledRect {
                anchors.centerIn: parent

                implicitWidth: parent.implicitHeight
                implicitHeight: parent.implicitHeight

                radius: Appearance.rounding.full
                color: day.model.today ? Colours.palette.m3primary : "transparent"
                border.width: root.selectedDate === Qt.formatDate(day.model.date, "dddd, MMMM d yyyy") ? 2 : 0
                border.color: Colours.palette.m3tertiary

                StyledText {
                    id: text

                    anchors.centerIn: parent

                    horizontalAlignment: Text.AlignHCenter
                    font.pointSize: root.compact ? Appearance.font.size.small : Appearance.font.size.normal
                    text: Qt.formatDate(day.model.date, "d")
                    color: day.model.today ? Colours.palette.m3onPrimary : day.model.month === grid.month ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3outline
                }
            }
        }
    }
}
