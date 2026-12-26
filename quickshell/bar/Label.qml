// Bar text with the UI font.
import QtQuick
import qs.theme

Text {
    color: Theme.c.text
    font.family: Style.font
    font.pointSize: Style.fontSize
    font.weight: Style.fontWeight
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
}
