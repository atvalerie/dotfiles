pragma Singleton
// Bar metrics and fonts in one place.
import QtQuick
import Quickshell
import qs.theme

Singleton {
    readonly property int barHeight: 30
    readonly property int pad: 12           // outer padding
    readonly property int gap: 18           // between groups
    readonly property int icon: 16
    readonly property string font: Theme.fonts.ui.family
    readonly property int fontSize: Theme.fonts.ui.size
    readonly property int fontWeight: Theme.fonts.ui.weight
    readonly property string mono: Theme.fonts.mono.family
}
