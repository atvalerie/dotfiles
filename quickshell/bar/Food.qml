// A food order on its way (FoodState, bin/pyszne): what the restaurant is doing and
// the delivery window, only while an order is active. Late orders turn yellow.
// Click: the food popup (restaurant, history, items, total).
import QtQuick
import Quickshell
import qs.theme

Item {
    id: root
    required property var screen
    readonly property var o: FoodState.o
    visible: o !== null
    implicitWidth: r.implicitWidth + 10
    implicitHeight: Style.barHeight
    readonly property color tint: o?.status === "Completed" ? Theme.c.success : o?.delayed ? Theme.c.warn : Theme.c.accent

    Row {
        id: r
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5
        Glyph { anchors.verticalCenter: parent.verticalCenter; text: "\u{F025A}"; color: root.tint }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: root.o ? [root.o.label, FoodState.eta(root.o), FoodState.far(FoodState.courier?.meters)].filter(s => s).join(", ") : ""
            color: root.tint
        }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Popup.toggle("food", root.screen, root.mapToItem(null, root.width / 2, 0).x)
    }
}
