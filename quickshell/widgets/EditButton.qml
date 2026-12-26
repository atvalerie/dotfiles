// Small square button drawn on a widget in edit mode (clicks: EditOverlay).
import QtQuick
import qs.theme
import qs.bar

Rectangle {
    property string glyph: ""
    property bool hot: false
    width: 26; height: 26
    color: hot ? Theme.c.accent : Theme.c.accentDim
    Glyph {
        anchors.centerIn: parent
        text: parent.glyph
        color: parent.hot ? Theme.c.onAccent : Theme.c.text
    }
}
