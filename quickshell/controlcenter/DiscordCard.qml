// Live card: the Discord call you are in, with mute, deafen and hang up.
// Shared by the control center and the side panel; clicked() is the caller's.
import QtQuick
import qs.theme
import qs.bar

Tile {
    readonly property var d: DiscordState
    readonly property int n: d.voice?.members?.length ?? 0
    Square { id: dsq; anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
             glyph: "\u{F066F}"; fill: Theme.c.accent; ink: Theme.c.bg }   // the Discord logo
    Column {
        anchors { left: dsq.right; leftMargin: 10; right: dctl.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
        Head { width: parent.width; text: d.voice?.channel ?? "" }
        Detail { width: parent.width
              text: n + (n === 1 ? " person" : " people") + ((d.voice?.ping ?? 0) > 0 ? ", " + d.voice.ping + " ms" : "") }
    }
    Row {
        id: dctl
        anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
        Icon { glyph: d.muted ? "\u{F036D}" : "\u{F036C}"; tint: d.muted ? Theme.c.error : Theme.c.text; onClicked: d.send("mute") }
        Icon { glyph: d.deafened ? "\u{F07CE}" : "\u{F02CB}"; tint: d.deafened ? Theme.c.error : Theme.c.text; onClicked: d.send("deafen") }
        Icon { glyph: "\u{F03F5}"; tint: Theme.c.error; onClicked: d.send("disconnect") }
    }
}
