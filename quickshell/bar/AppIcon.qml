// App icon for a window class, tinted into the palette.
import QtQuick
import Quickshell
import qs.theme

TintedIcon {
    id: root
    property string appId: ""
    readonly property string iconName: Apps.icon(appId)
    source: Quickshell.iconPath(iconName, "application-x-executable")
}
