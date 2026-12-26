// Tools, colours, sizes, undo and redo for an Ink.
import QtQuick
import qs.theme

Row {
    id: bar
    required property QtObject ink
    property string tip: ""                    // what the hovered button does
    spacing: 2
    height: 34

    Repeater {
        model: bar.ink.tools
        EdButton {
            required property string modelData
            readonly property var def: bar.ink.defs[modelData]
            glyph: def.glyph
            active: bar.ink.tool === modelData
            onHoveredChanged: bar.tip = hovered ? def.tip + "   " + def.key : ""
            onClicked: { bar.ink.tool = modelData; bar.ink.selected = -1; }
        }
    }
    Item { width: 10; height: 1 }
    Repeater {
        model: bar.ink.colours
        Rectangle {
            id: sw
            required property string modelData
            anchors.verticalCenter: parent.verticalCenter
            width: 28; height: 30
            color: "transparent"
            border.width: 1
            border.color: Qt.colorEqual(bar.ink.colour, modelData) ? Theme.c.accent : (swm.containsMouse ? Theme.c.border : "transparent")
            Rectangle { anchors.centerIn: parent; width: 16; height: 16; color: sw.modelData; border.width: 1; border.color: Qt.alpha(Theme.c.text, 0.25) }
            MouseArea { id: swm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bar.ink.colour = sw.modelData }
        }
    }
    Item { width: 10; height: 1 }
    Repeater {
        model: 3
        EdButton {
            required property int index
            glyph: ["\u{F09DF}", "\u{F09DE}", "\u{F0765}"][index]
            active: bar.ink.size === index
            onHoveredChanged: bar.tip = hovered ? ["Thin", "Medium", "Thick"][index] + "   " + (index + 1) : ""
            onClicked: bar.ink.size = index
        }
    }
    Item { width: 10; height: 1 }
    EdButton {
        glyph: "\u{F054C}"; dim: bar.ink.undos.length === 0
        onHoveredChanged: bar.tip = hovered ? "Undo   Ctrl+Z" : ""
        onClicked: bar.ink.undo()
    }
    EdButton {
        glyph: "\u{F044E}"; dim: bar.ink.redos.length === 0
        onHoveredChanged: bar.tip = hovered ? "Redo   Ctrl+Shift+Z" : ""
        onClicked: bar.ink.redo()
    }
}
