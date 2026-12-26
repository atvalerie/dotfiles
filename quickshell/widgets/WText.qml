// Widget text in one of the shared sizes: role "hero" | "title" | "body" | "small".
import QtQuick
import qs.theme

Text {
    property string role: "body"
    font.family: WStyle.font
    font.pixelSize: ({ hero: WStyle.hero, title: WStyle.title, body: WStyle.body, small: WStyle.small })[role]
    font.weight: role === "hero" || role === "title" ? 600 : 500
    color: role === "hero" || role === "title" ? Theme.c.text : role === "body" ? WStyle.dim : WStyle.mute
    elide: Text.ElideRight
    textFormat: Text.PlainText
    lineHeight: role === "hero" ? 0.9 : 1
}
