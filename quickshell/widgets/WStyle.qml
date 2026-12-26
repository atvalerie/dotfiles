pragma Singleton
// Shared widget typography and spacing: three text sizes, one padding.
import QtQuick
import Quickshell
import qs.theme
import qs.bar

Singleton {
    readonly property int pad: 16                 // card padding
    readonly property int hero: 40                // the one big value (px)
    readonly property int title: 19               // secondary heading (px)
    readonly property int body: 14                // details (px)
    readonly property int small: 12               // tertiary (px)
    readonly property string font: Style.font

    // Dim and muted text: the main text colour, see-through, never a darker
    // brown. On the sky that reads as a lighter shade of whatever is behind,
    // day or night; the scheme's browns turned muddy on a bright day sky.
    readonly property color dim:  Qt.alpha(Theme.c.text, 0.78)
    readonly property color mute: Qt.alpha(Theme.c.text, 0.56)
}
