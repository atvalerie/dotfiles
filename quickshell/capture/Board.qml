// Draws an Ink's annotations and takes the pointer for its drawing tools.
// One per overlay monitor, one in the editor; they share the Ink.
import QtQuick
import qs.theme
import qs.bar

Item {
    id: board
    required property QtObject ink
    property point origin: Qt.point(0, 0)    // this board's top left, in ink coordinates
    property Item source                      // the screenshot under it, for blur and pixelate
    property bool active: true                // take the pointer
    property real viewScale: 1                // for 1px outlines when scaled
    property Item keyTarget: parent           // gets the keyboard back after typing
    clip: true

    Item {
        x: -board.origin.x; y: -board.origin.y
        Repeater {
            model: board.ink.items
            Annot {
                required property var modelData
                required property int index
                d: modelData
                source: board.source
                origin: board.origin
                visible: index !== board.ink.editing
            }
        }
        Annot {
            visible: board.ink.draft !== null
            d: board.ink.draft ?? ({})
            source: board.source
            origin: board.origin
        }

        TextEdit {
            id: typer
            visible: board.ink.editing >= 0 && activeFocus
            readonly property var d: board.ink.editing >= 0 ? board.ink.items[board.ink.editing] : null
            x: d?.x ?? 0; y: d?.y ?? 0
            color: d?.c ?? "white"
            font { family: Style.font; pixelSize: d?.fs ?? 20; weight: 600 }
            cursorDelegate: Rectangle { width: Math.max(2, board.ink.unit * 2); color: Theme.c.accent }
            onActiveFocusChanged: if (!activeFocus && board.ink.editing >= 0) board.ink.commitText(text)
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Escape || ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !(e.modifiers & Qt.ShiftModifier))) {
                    board.ink.commitText(text);
                    board.keyTarget.forceActiveFocus();
                    e.accepted = true;
                }
            }
        }

        // crop: dim what gets cut
        Item {
            visible: board.ink.crop !== null && !board.ink.exporting
            readonly property var c: board.ink.crop ?? { x: 0, y: 0, w: 0, h: 0 }
            readonly property var b: board.ink.bounds ?? { x: 0, y: 0, w: 0, h: 0 }
            Rectangle { x: parent.b.x; y: parent.b.y; width: parent.b.w; height: parent.c.y - parent.b.y; color: Qt.rgba(0, 0, 0, 0.55) }
            Rectangle { x: parent.b.x; y: parent.c.y + parent.c.h; width: parent.b.w; height: parent.b.y + parent.b.h - y; color: Qt.rgba(0, 0, 0, 0.55) }
            Rectangle { x: parent.b.x; y: parent.c.y; width: parent.c.x - parent.b.x; height: parent.c.h; color: Qt.rgba(0, 0, 0, 0.55) }
            Rectangle { x: parent.c.x + parent.c.w; y: parent.c.y; width: parent.b.x + parent.b.w - x; height: parent.c.h; color: Qt.rgba(0, 0, 0, 0.55) }
            Rectangle {
                x: parent.c.x; y: parent.c.y; width: parent.c.w; height: parent.c.h
                color: "transparent"; border.width: Math.max(1, 1 / board.viewScale); border.color: Theme.c.accent
            }
        }

        // selection outline
        Rectangle {
            readonly property var b: board.ink.selected >= 0 && board.ink.items[board.ink.selected] ? board.ink.bbox(board.ink.items[board.ink.selected]) : null
            visible: b !== null && !board.ink.exporting
            readonly property real m: 6 / board.viewScale
            x: (b?.x ?? 0) - m; y: (b?.y ?? 0) - m; width: (b?.w ?? 0) + m * 2; height: (b?.h ?? 0) + m * 2
            color: "transparent"
            border.width: Math.max(1, 1 / board.viewScale); border.color: Theme.c.accent
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: board.active && !board.ink.exporting
        acceptedButtons: Qt.LeftButton
        cursorShape: board.ink.tool === "select" ? (pressed && board.ink.selected >= 0 ? Qt.ClosedHandCursor : Qt.ArrowCursor)
                   : board.ink.tool === "text" ? Qt.IBeamCursor : Qt.CrossCursor
        onPressed: m => {
            if (board.ink.editing >= 0) board.ink.commitText(typer.text);
            board.ink.press(Qt.point(m.x + board.origin.x, m.y + board.origin.y), m.modifiers);
            if (board.ink.editing >= 0) { typer.text = ""; typer.forceActiveFocus(); }      // a text was placed here
        }
        onPositionChanged: m => board.ink.move(Qt.point(m.x + board.origin.x, m.y + board.origin.y), m.modifiers)
        onReleased: board.ink.release()
    }
}
