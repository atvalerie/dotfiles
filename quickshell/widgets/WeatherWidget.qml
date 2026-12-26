// Weather now (data from WeatherData: Open-Meteo for the configured location).
//   s: now   m: now + next hours   l: + next five days with ranges
import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme
import qs.bar
import qs.background

Item {
    id: root
    property string size: "s"
    property bool active: true
    property string style: "card"
    property string align: "right"
    property bool hovered: false

    // data, glyphs and words: WeatherData (shared with the tomorrow widget)
    readonly property var wx: WeatherData.wx
    readonly property var cur: WeatherData.cur
    readonly property var daily: WeatherData.daily
    readonly property var hourly: WeatherData.hourly
    function glyph(code, day) { return WeatherData.glyph(code, day); }
    function words(code) { return WeatherData.words(code); }
    function deg(v) { return WeatherData.deg(v); }
    Component.onCompleted: WeatherData.users++
    Component.onDestruction: WeatherData.users--

    property color iconColor: hovered ? Theme.c.accent2 : WStyle.dim
    Behavior on iconColor { ColorAnimation { duration: 300 } }

    WText {
        visible: !root.cur
        anchors.centerIn: parent
        text: WeatherData.fetching ? "Loading weather" : "No weather yet"
        role: "small"
    }

    // ---------------------------------------------------------------- now
    Item {
        id: now
        visible: root.cur !== null
        width: parent.width
        height: root.size === "l" ? 164 : parent.height

        // left: temperature, feels like
        WText { id: temp; role: "hero"; text: root.cur ? root.deg(root.cur.temperature_2m) : "" }
        WText {
            anchors { top: temp.bottom; topMargin: 4 }
            role: "small"
            text: root.cur ? "feels " + root.deg(root.cur.apparent_temperature) : ""
        }
        // right: icon, condition, high / low
        Column {
            anchors { right: parent.right; top: parent.top }
            spacing: 2
            Glyph {
                anchors.right: parent.right
                text: root.cur ? root.glyph(root.cur.weather_code, root.cur.is_day) : ""
                color: root.iconColor
                font.pointSize: 17
            }
            WText {
                anchors.right: parent.right
                role: "body"; color: Theme.c.text
                text: root.cur ? root.words(root.cur.weather_code) : ""
            }
            WText {
                anchors.right: parent.right
                role: "small"
                text: root.daily ? "H " + root.deg(root.daily.temperature_2m_max[0]) + "   L " + root.deg(root.daily.temperature_2m_min[0]) : ""
            }
        }

        // bottom: the next hours (m, l), every 2 hours
        Row {
            id: hours
            visible: root.size !== "s" && root.hourly !== null
            anchors.bottom: parent.bottom
            width: parent.width
            readonly property int n: 6
            Repeater {
                model: root.hourly ? hours.n : 0
                Column {
                    required property int index
                    readonly property int i: (index + 1) * 2
                    readonly property var h: root.hourly
                    width: hours.width / hours.n
                    spacing: 3
                    WText { anchors.horizontalCenter: parent.horizontalCenter; role: "small"; text: h.time[i].slice(11, 13) }
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; color: root.iconColor; font.pointSize: 13
                            text: root.glyph(h.weather_code[i], h.is_day[i]) }
                    WText { anchors.horizontalCenter: parent.horizontalCenter; role: "body"; color: Theme.c.text
                            text: root.deg(h.temperature_2m[i]) }
                }
            }
        }
        // s: wind at the bottom
        WText {
            visible: root.size === "s"
            anchors.bottom: parent.bottom
            role: "small"
            text: root.cur ? Math.round(root.cur.wind_speed_10m) + " km/h   " + root.cur.relative_humidity_2m + "%" : ""
        }
    }

    // ---------------------------------------------------------------- next days
    Column {
        visible: root.size === "l" && root.daily !== null
        y: now.height + 14
        width: parent.width
        spacing: 0
        Rectangle { width: parent.width; height: 1; color: Theme.c.border }
        Item { width: 1; height: 8 }
        Repeater {
            model: root.daily ? 5 : 0
            Item {
                required property int index
                readonly property int i: index + 1
                readonly property var d: root.daily
                readonly property real wLo: Math.min(...d.temperature_2m_min.slice(1, 6))
                readonly property real wHi: Math.max(...d.temperature_2m_max.slice(1, 6))
                width: parent.width; height: 34
                WText { anchors.verticalCenter: parent.verticalCenter; width: 104; role: "body"; color: Theme.c.text
                        text: Qt.formatDate(new Date(d.time[i] + "T12:00"), "dddd") }
                Glyph { x: 110; anchors.verticalCenter: parent.verticalCenter; color: root.iconColor
                        text: root.glyph(d.weather_code[i], 1) }
                WText { x: 150; width: 34; anchors.verticalCenter: parent.verticalCenter; role: "body"
                        horizontalAlignment: Text.AlignRight; text: root.deg(d.temperature_2m_min[i]) }
                Item {                                            // the day's range on the week's scale
                    x: 194; width: parent.width - 194 - 44; height: 4
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle { anchors.fill: parent; color: Theme.c.overlay }
                    Rectangle {
                        readonly property real span: Math.max(1, parent.parent.wHi - parent.parent.wLo)
                        x: (parent.parent.d.temperature_2m_min[parent.parent.i] - parent.parent.wLo) / span * parent.width
                        width: Math.max(4, (parent.parent.d.temperature_2m_max[parent.parent.i] - parent.parent.d.temperature_2m_min[parent.parent.i]) / span * parent.width)
                        height: parent.height
                        color: root.hovered ? Theme.c.accent : WStyle.mute
                    }
                }
                WText { anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        role: "body"; color: Theme.c.text
                        text: root.deg(d.temperature_2m_max[i]) }
            }
        }
    }
}
