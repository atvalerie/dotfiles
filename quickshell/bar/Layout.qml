// The keyboard layout in the bar, as a flag (KeyboardState). Click or Super+Space switches.
import QtQuick
import qs.theme

Item {
    id: root
    readonly property string short: KeyboardState.short
    visible: short !== ""
    implicitWidth: label.implicitWidth + 4
    implicitHeight: Style.barHeight

    Text {                                            // the layout's flag (KeyboardState.flag)
        id: label
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 1                  // the flag sits a pixel high in its cell
        text: KeyboardState.flag || root.short
        font { family: "Twemoji"; pixelSize: 16 }
        color: Theme.c.textDim
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: KeyboardState.next()
    }
}
