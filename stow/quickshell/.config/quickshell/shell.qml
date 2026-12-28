import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    Variants {
        model: Quickshell.screens
        Scope {
            required property var modelData
            Bar { id: panel; screen: modelData }
            WindowStats { screen: modelData }
            Drawer { screen: modelData; bar: panel }
            Toasts { screen: modelData }
        }
    }
    IpcHandler {
        target: "desktop"
        function open(page: string): void { Desktop.open(page) }
        function toggle(page: string): void { Desktop.toggle(page) }
        function close(): void { Desktop.close() }
        function quiet(): void { Alerts.toggleQuiet() }
        function status(): string {
            return JSON.stringify({page:Desktop.page,notifications:Alerts.items.length,
                quiet:Alerts.quiet, pid:Desktop.pid, sample:Desktop.metrics.pid, battery:Desktop.percent,
                audio:Desktop.sink?.audio?.volume, providers:Usage.providers.map(p=>p.provider),
                dataErrors:Usage.errors,metrics:Desktop.measured,error:Desktop.error})
        }
    }
}
