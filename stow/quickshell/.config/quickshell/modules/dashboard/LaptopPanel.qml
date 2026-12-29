import QtQuick
import "root:/" as Laptop

Flickable {
    id: panel
    required property string viewName
    implicitWidth: 830
    implicitHeight: Math.min(680, Math.max(160, page.item?.implicitHeight ?? 0))
    contentHeight: page.implicitHeight
    flickableDirection: Flickable.VerticalFlick
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    Loader {
        id: page
        width: panel.width
        active: Laptop.Desktop.page === ({StorageView:"storage", ControlsView:"control", Projects:"projects", UsageView:"usage", BatteryView:"battery", Inbox:"notifications"})[panel.viewName]
        source: "root:/" + panel.viewName + ".qml"
    }
}
