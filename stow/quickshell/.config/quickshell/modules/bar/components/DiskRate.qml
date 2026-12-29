pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import "root:/" as Laptop

InlineMetric {
    required property var percent
    interactive: true
    value: percent == null ? "—" : Math.round(percent) + "%"
    Controls.ToolTip.text: tip + "\nClick for devices · Right-click for processes"
    TapHandler { onTapped: Laptop.Desktop.openStorage(2) }
    TapHandler { acceptedButtons: Qt.RightButton; onTapped: Laptop.Desktop.openStorage(3) }
}
