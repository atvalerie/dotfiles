// A Nerd Font icon glyph. The glyphs sit high in their font cells, so the drawing is
// nudged down until its ink is centred on the item (the layout box stays the same,
// so rows don't shift). That keeps them level with the tray's icons.
import QtQuick
import qs.theme

Text {
    id: g
    color: Theme.c.textDim
    font.family: Style.mono
    font.pointSize: Style.fontSize + 1
    verticalAlignment: Text.AlignVCenter

    TextMetrics { id: tm; font: g.font; text: g.text }
    FontMetrics { id: fm; font: g.font }
    // where the ink's middle is now, against where the box's middle is
    readonly property real inkMid: (g.height - fm.height) / 2 + fm.ascent + tm.tightBoundingRect.y + tm.tightBoundingRect.height / 2
    transform: Translate { y: g.text === "" ? 0 : Math.ceil(g.height / 2 - g.inkMid) }
}
