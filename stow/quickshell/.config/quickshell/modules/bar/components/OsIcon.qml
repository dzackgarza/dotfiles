import "root:/widgets"
import "root:/services"
import "root:/utils"
import "root:/config"

import "root:/" as Laptop
import QtQuick
StyledText {
    TapHandler { onTapped: Laptop.Desktop.toggle("control") }
    text: Icons.osIcon
    font.pointSize: Appearance.font.size.smaller
    font.family: Appearance.font.family.mono
    color: Colours.palette.m3tertiary
}
