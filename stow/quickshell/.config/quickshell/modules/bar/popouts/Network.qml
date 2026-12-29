import "root:/widgets"
import "root:/services" as Services
import "root:/config"
import QtQuick

Column {
    id: root

    spacing: Appearance.spacing.normal

    StyledText {
        text: Services.Network.active ? Services.Network.description : qsTr("Wi-Fi %1").arg(Services.Network.description.toLowerCase())
    }

    StyledText {
        visible: !!Services.Network.active
        text: qsTr("Signal %1%").arg(Services.Network.active?.strength ?? 0)
    }
}
