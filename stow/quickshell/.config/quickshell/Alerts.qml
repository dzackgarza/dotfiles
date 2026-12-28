pragma Singleton
import Quickshell
import "root:/services"

Singleton {
    readonly property bool quiet: Notifs.quiet
    readonly property var items: Notifs.list.map(n => n.notification).reverse()
    function clear() { for (const item of items.slice()) item.dismiss() }
    function toggleQuiet() { Notifs.quiet = !Notifs.quiet }
    function activate(n, action) {
        if (action) action.invoke()
        else n.dismiss()
        if (!Desktop.pinned) Desktop.close()
    }
}
