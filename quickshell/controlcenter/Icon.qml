// Control center: Icon.
import QtQuick
import qs.theme
import qs.bar

Item {
    id: ic
    property string glyph
    property color tint: Theme.c.text
    signal clicked()
    width: 32; height: 32
    opacity: enabled ? 1 : 0.35
    Rectangle { anchors.fill: parent; color: im.containsMouse ? Qt.alpha(Theme.c.text, 0.08) : "transparent" }
    InkGlyph { anchors.centerIn: parent; text: ic.glyph; size: 16; color: ic.tint }
    MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ic.clicked() }
}
