// Text inside bar popups (UI font, pixel sizes).
import QtQuick
import qs.theme

Text {
    property int size: 14
    property int weight: 500
    font { family: Style.font; pixelSize: size; weight: weight }
    color: Theme.c.text
    textFormat: Text.PlainText
    elide: Text.ElideRight
}
