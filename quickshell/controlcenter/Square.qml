// Control center: Square.
import QtQuick
import qs.theme
import qs.bar

Rectangle {
    id: sq
    property string glyph
    property color fill: Qt.alpha(Theme.c.text, 0.08)
    property color ink: Theme.c.text
    width: 30; height: 30
    color: fill
    border.width: 0
    border.color: Theme.c.border
    Behavior on color { ColorAnimation { duration: 150 } }
    InkGlyph { anchors.centerIn: parent; text: sq.glyph; size: 16; color: sq.ink }
}
