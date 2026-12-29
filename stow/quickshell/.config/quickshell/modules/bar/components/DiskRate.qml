pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import "root:/" as Laptop

InlineMetric {
    required property var percent
    interactive: true
    value: percent == null ? "—" : Math.round(percent) + "%"
    Controls.ToolTip.text: tip + "\nClick for storage · Right-click for processes"
    TapHandler { onTapped: Laptop.Desktop.openStorage() }
    TapHandler { acceptedButtons: Qt.RightButton; onTapped: Laptop.Desktop.openStorage(true) }
}
