// Live card: the food order on its way (pyszne), with its state, ETA and courier distance.
// Shared by the control center and the side panel; clicked() is the caller's.
import QtQuick
import qs.theme
import qs.bar

Tile {
    readonly property var o: FoodState.o
    Square { id: fsq; anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
             glyph: "\u{F025A}"; ink: Theme.c.bg
             fill: o?.status === "Completed" ? Theme.c.success : o?.delayed ? Theme.c.warn : Theme.c.accent }
    Column {
        anchors { left: fsq.right; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        Head { width: parent.width; text: o?.restaurant ?? "Food" }
        Detail { width: parent.width
              text: o ? [o.label, FoodState.eta(o), FoodState.far(FoodState.courier?.meters)].filter(s => s).join(", ") : "" }
    }
}
