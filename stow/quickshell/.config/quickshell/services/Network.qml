pragma Singleton
import Quickshell
import Quickshell.Networking as NM

Singleton {
    readonly property var device: NM.Networking.devices.values.find(d => d instanceof NM.WifiDevice)
    readonly property var link: device?.networks.values.find(n => n.connected)
    readonly property var active: link ? ({ssid: link.name, strength: link.signalStrength}) : null
}
