// A small key label for a hotkey, like the "1" on a notification button.
import QtQuick
import qs.theme
import qs.bar

Rectangle {
    property string key
    width: Math.max(16, t.implicitWidth + 8); height: 16
    anchors.verticalCenter: parent?.verticalCenter
    color: "transparent"
    border.width: 1
    border.color: Theme.c.accent
    Text {
        id: t
        anchors.centerIn: parent
        text: parent.key
        color: Theme.c.accent
        font { family: Style.mono; pixelSize: 10; weight: 700 }
    }
}
