// System tray: click to activate, right-click for the app's menu.
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs.theme

Row {
    id: root
    required property var window
    spacing: 10
    height: Style.barHeight

    Repeater {
        model: SystemTray.items.values

        TintedIcon {
            id: icon
            required property var modelData
            anchors.verticalCenter: parent.verticalCenter
            source: modelData.icon
            tint: hover.containsMouse ? Theme.c.text : Theme.c.textDim

            MouseArea {
                id: hover
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onClicked: m => {
                    const item = icon.modelData;
                    if (m.button === Qt.RightButton || (m.button === Qt.LeftButton && item.onlyMenu)) {
                        if (item.hasMenu) {
                            const p = icon.mapToItem(null, 0, icon.height + 6);
                            item.display(root.window, p.x, p.y);
                        }
                    } else if (m.button === Qt.MiddleButton) {
                        item.secondaryActivate();
                    } else {
                        item.activate();
                    }
                }
                onWheel: w => icon.modelData.scroll(w.angleDelta.y, false)
            }
        }
    }
}
