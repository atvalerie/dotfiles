// A Nerd Font icon centred on its ink rather than its font cell. The glyphs sit off
// centre in their cells, which shows inside small squares. Size the item from the
// ink, so anchors.centerIn puts the drawing itself in the middle.
import QtQuick
import qs.theme

Item {
    id: root
    property string text
    property int size: 16
    property color color: Theme.c.text
    implicitWidth: tm.tightBoundingRect.width
    implicitHeight: tm.tightBoundingRect.height

    TextMetrics { id: tm; font: t.font; text: root.text }
    FontMetrics { id: fm; font: t.font }
    Text {
        id: t
        text: root.text
        color: root.color
        font { family: Style.mono; pixelSize: root.size }
        x: -tm.tightBoundingRect.x
        y: -(fm.ascent + tm.tightBoundingRect.y)
    }
}
