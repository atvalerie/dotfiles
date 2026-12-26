// Control center: Toggle.
import QtQuick
import qs.theme
import qs.bar

Item {
    id: tg
    property string glyph
    property string label
    property bool on: false
    property color onColor: Theme.c.accent
    signal clicked()
    width: parent.width; height: 30
    Square {
        id: tsq
        glyph: tg.glyph
        fill: tg.on ? tg.onColor : Qt.alpha(Theme.c.text, 0.08)
        ink: tg.on ? Theme.c.bg : Theme.c.text
    }
    Head {
        anchors { left: tsq.right; leftMargin: 10; right: parent.right; verticalCenter: parent.verticalCenter }
        text: tg.label
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tg.clicked() }
}
