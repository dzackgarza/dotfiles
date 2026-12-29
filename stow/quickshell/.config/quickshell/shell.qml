//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
import "modules"
import "modules/drawers"
import "services" as Shell
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    Drawers {}
    Shortcuts {}
    Variants {
        model: Quickshell.screens
        WindowStats { required property var modelData; screen: modelData }
    }
    IpcHandler {
        target: "desktop"
        function open(page: string): void { Desktop.open(page) }
        function toggle(page: string): void { Desktop.toggle(page) }
        function calendar(year: bool): void { Desktop.open("dashboard"); Desktop.yearView = year }
        function close(): void { Desktop.close() }
        function quiet(): void { Shell.Notifs.quiet = !Shell.Notifs.quiet }
        function status(): string {
            return JSON.stringify({page:Desktop.page,notifications:Shell.Notifs.list.length,
                wallpapers:Shell.Wallpapers.list.length, wifi:!!Shell.Network.active, quiet:Shell.Notifs.quiet, pid:Desktop.pid, sample:Desktop.metrics.pid, battery:Desktop.percent,
                audio:Desktop.sink?.audio?.volume, providers:Usage.providers.map(p=>p.provider),
                dataErrors:Usage.errors,metrics:Desktop.measured,error:Desktop.error})
        }
    }
}
