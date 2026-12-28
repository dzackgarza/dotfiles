pragma Singleton
import Quickshell
import Quickshell.Bluetooth as BlueZ

Singleton {
    readonly property bool powered: BlueZ.Bluetooth.defaultAdapter?.enabled ?? false
    readonly property var devices: BlueZ.Bluetooth.devices.values
}
