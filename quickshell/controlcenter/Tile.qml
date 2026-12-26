// Control center: Tile.
import QtQuick
import qs.theme
import qs.bar

Rectangle {
    id: t
    default property alias content: box.data
    property bool clickable: true
    signal clicked()
    signal wheel(bool up)
    color: Qt.alpha(Theme.c.text, tm.containsMouse && clickable ? 0.08 : 0.05)
    border.width: 1
    border.color: Theme.c.border
    MouseArea {
        id: tm
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: t.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: t.clicked()
        onWheel: w => t.wheel(w.angleDelta.y > 0)
    }
    Item { id: box; anchors.fill: parent }
}
