// Frameless clock. Styles:
//   big      bold time, date below
//   light    thin, huge time, spaced capital date
//   stacked  hours over minutes (minutes in the accent colour), date below
//   words    fuzzy time in words ("ten to four"), date below
// Text scales with the widget and aligns to where it sits on screen.
// Under the date: today as a line (00 to 24), daylight lit, a dot for now,
// sunrise and sunset at the ends of the lit part.
import QtQuick
import Quickshell
import qs.theme
import qs.bar
import qs.background

Item {
    id: root
    property string size: "m"
    property bool active: true
    property string style: "big"
    property string align: "right"

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property int hAlign: align === "left" ? Text.AlignLeft : align === "center" ? Text.AlignHCenter : Text.AlignRight
    readonly property string date: Qt.formatDateTime(clock.date, "dddd   d MMMM")
    readonly property var sun: Sky.sunEvents(clock.date)
    function dayFrac(d) { return d ? (d.getHours() * 60 + d.getMinutes()) / 1440 : 0; }

    readonly property string words: {
        const n = ["twelve", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven"];
        const d = clock.date;
        const m = Math.round(d.getMinutes() / 5) * 5;
        let h = d.getHours() % 12;
        const next = n[(h + 1) % 12], cur = n[h];
        switch (m) {
            case 0:  return cur + " o'clock";
            case 5:  return "five past " + cur;
            case 10: return "ten past " + cur;
            case 15: return "quarter past " + cur;
            case 20: return "twenty past " + cur;
            case 25: return "twenty five past " + cur;
            case 30: return "half past " + cur;
            case 35: return "twenty five to " + next;
            case 40: return "twenty to " + next;
            case 45: return "quarter to " + next;
            case 50: return "ten to " + next;
            case 55: return "five to " + next;
            default: return next + " o'clock";        // 60
        }
    }

    Column {
        id: col
        width: parent.width - 16
        x: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0

        // big / light: one line
        Text {
            visible: root.style === "big" || root.style === "light"
            width: parent.width
            horizontalAlignment: root.hAlign
            text: Qt.formatDateTime(clock.date, "HH:mm")
            color: Theme.c.text
            font.family: Style.font
            font.weight: root.style === "light" ? 300 : 600
            font.pixelSize: Math.min(root.height * (root.style === "light" ? 0.56 : 0.5), root.width * 0.34)
            lineHeight: 0.85
        }
        // stacked: two lines
        Repeater {
            model: root.style === "stacked" ? [Qt.formatDateTime(clock.date, "HH"), Qt.formatDateTime(clock.date, "mm")] : []
            Text {
                required property string modelData
                required property int index
                width: col.width
                horizontalAlignment: root.hAlign
                text: modelData
                color: index === 0 ? Theme.c.text : Theme.c.accent
                font.family: Style.font
                font.weight: 600
                font.pixelSize: Math.min(root.height * 0.27, root.width * 0.42)
                lineHeight: 0.78
            }
        }
        // words
        Text {
            visible: root.style === "words"
            width: parent.width
            horizontalAlignment: root.hAlign
            wrapMode: Text.WordWrap
            text: root.words
            color: Theme.c.text
            font.family: Style.font
            font.weight: 600
            font.pixelSize: Math.min(root.height * 0.24, root.width * 0.11)
            lineHeight: 0.9
            bottomPadding: 6
        }
        // date
        Text {
            width: parent.width
            horizontalAlignment: root.hAlign
            text: root.style === "light" ? root.date.toUpperCase() : root.date
            color: WStyle.dim
            font.family: Style.font
            font.weight: root.style === "light" ? 400 : 500
            font.letterSpacing: root.style === "light" ? 4 : 0
            font.pixelSize: Math.max(14, Math.min(root.height * 0.12, 30)) * (root.style === "light" ? 0.8 : 1)
            bottomPadding: 10
        }
        // sun day line
        Item {
            id: dayLine
            readonly property real w: Math.min(col.width, 300)
            width: col.width; height: 30
            readonly property real x0: root.align === "left" ? 0 : root.align === "center" ? (col.width - w) / 2 : col.width - w
            readonly property real rise: root.dayFrac(root.sun.rise)
            readonly property real set: root.dayFrac(root.sun.set)
            readonly property real now: root.dayFrac(clock.date)
            Rectangle { x: dayLine.x0; y: 4; width: dayLine.w; height: 2; color: Qt.alpha(Theme.c.text, 0.14) }
            Rectangle {
                x: dayLine.x0 + dayLine.rise * dayLine.w; y: 4; height: 2
                width: (dayLine.set - dayLine.rise) * dayLine.w
                color: Theme.c.accent
                opacity: 0.8
            }
            Rectangle {
                x: dayLine.x0 + dayLine.now * dayLine.w - 4; y: 1
                width: 8; height: 8; radius: 4
                color: dayLine.now > dayLine.rise && dayLine.now < dayLine.set ? Theme.c.accent2 : Theme.c.text
            }
            Text {
                x: dayLine.x0 + dayLine.rise * dayLine.w - width / 2; y: 12
                text: root.sun.rise ? Qt.formatDateTime(root.sun.rise, "HH:mm") : ""
                color: WStyle.mute; font.family: Style.font; font.pixelSize: 12; font.weight: 500
            }
            Text {
                x: dayLine.x0 + dayLine.set * dayLine.w - width / 2; y: 12
                text: root.sun.set ? Qt.formatDateTime(root.sun.set, "HH:mm") : ""
                color: WStyle.mute; font.family: Style.font; font.pixelSize: 12; font.weight: 500
            }
        }
    }
}
