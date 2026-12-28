pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

Singleton {
    id: root
    property bool quiet: false
    property var popups: []
    readonly property var items: server.trackedNotifications.values.slice().reverse()
    function hide(id) { popups = popups.filter(n => n.id !== id) }
    function clear() { for (const item of items.slice()) item.dismiss() }
    function toggleQuiet() {
        quiet = !quiet
        if (quiet) popups = []
    }
    function activate(n, action) {
        hide(n.id)
        if (action) action.invoke()
        else n.dismiss()
        if (!Desktop.pinned) Desktop.close()
    }
    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        bodySupported: true
        onNotification: n => {
            n.tracked = true
            root.hide(n.id)
            if (!root.quiet && Desktop.page !== "notifications" &&
                !(n.appName === "Spotify" && n.urgency === NotificationUrgency.Low))
                root.popups = [n,...root.popups].slice(0,4)
        }
    }
    Variants {
        model: root.items
        Scope {
            required property var modelData
            readonly property int nid: modelData.id
            Connections {
                target: modelData
                function onClosed() { root.hide(nid) }
            }
            Timer {
                interval: modelData.expireTimeout > 0 ? modelData.expireTimeout :
                          modelData.urgency === NotificationUrgency.Low ? 4000 : 6000
                running: root.popups.includes(modelData) && modelData.expireTimeout !== 0 &&
                         modelData.urgency !== NotificationUrgency.Critical
                onTriggered: {
                    root.hide(nid)
                    if (modelData.transient) modelData.expire()
                }
            }
        }
    }
    Connections {
        target: Desktop
        function onPageChanged() { if (Desktop.page === "notifications") root.popups = [] }
    }
}
