pragma Singleton

import Quickshell
import Quickshell.Services.SystemTray

Singleton {
    // The Wi-Fi indicator owns the applet's menu. Keep tray icons and their
    // indexed hover menus on the same model when an app registers or exits.
    readonly property var networkApplet: SystemTray.items.values.find(item => item.id === "nm-applet")
    readonly property ScriptModel items: ScriptModel {
        values: SystemTray.items.values.filter(item => item.id !== "nm-applet")
    }
}
