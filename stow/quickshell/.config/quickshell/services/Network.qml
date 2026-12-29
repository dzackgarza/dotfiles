pragma Singleton
import "root:/utils"
import Quickshell
import Quickshell.Networking as NM

Singleton {
    readonly property bool wifiEnabled: NM.Networking.wifiEnabled
    readonly property var device: NM.Networking.devices.values.find(d => d instanceof NM.WifiDevice)
    readonly property var link: device?.networks.values.find(n => n.connected)
    readonly property var active: wifiEnabled && link ? ({
        ssid: link.name,
        // WifiNetwork reports a fraction. Consumers use whole percentages.
        strength: Math.round(link.signalStrength * 100)
    }) : null
    readonly property string icon: active ? Icons.getNetworkIcon(active.strength) : wifiEnabled ? "wifi_find" : "wifi_off"
    readonly property string description: active?.ssid || (wifiEnabled ? "Disconnected" : "Off")

    function toggleWifi(): void {
        NM.Networking.wifiEnabled = !wifiEnabled
    }
}
