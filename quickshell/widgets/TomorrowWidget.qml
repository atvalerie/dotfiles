// Tomorrow's weather, laid out like the weather widget (data from WeatherData).
//   s: high and low, condition, chance of rain, wind
//   m: + tomorrow's day every three hours, 06 to 21
import QtQuick
import Quickshell
import qs.theme
import qs.bar

Item {
    id: root
    property string size: "s"
    property bool active: true
    property string style: "card"
    property string align: "right"
    property bool hovered: false

    Component.onCompleted: WeatherData.users++
    Component.onDestruction: WeatherData.users--

    readonly property var d: WeatherData.daily
    readonly property bool ready: d !== null && (d.time?.length ?? 0) > 1
    readonly property string date: ready ? d.time[1] : ""          // "YYYY-MM-DD"
    readonly property int code: ready ? d.weather_code[1] : 3
    readonly property int rain: ready ? (d.precipitation_probability_max?.[1] ?? 0) : 0

    // tomorrow's hours from the hourly forecast: 06, 09, 12, 15, 18, 21
    readonly property var hours: {
        const h = WeatherData.hourly;
        if (!ready || !h) return [];
        const out = [];
        for (let i = 0; i < h.time.length; i++) {
            if (!h.time[i].startsWith(date)) continue;
            const hr = Number(h.time[i].slice(11, 13));
            if (hr >= 6 && hr <= 21 && hr % 3 === 0) out.push(i);
        }
        return out;
    }

    property color iconColor: hovered ? Theme.c.accent2 : WStyle.dim
    Behavior on iconColor { ColorAnimation { duration: 300 } }

    WText {
        visible: !root.ready
        anchors.centerIn: parent
        text: WeatherData.fetching ? "Loading weather" : "No forecast yet"
        role: "small"
    }

    Item {
        visible: root.ready
        anchors.fill: parent

        // left: tomorrow's high, its low
        // which day: under the numbers when small, above them when wide
        WText {
            id: label
            y: root.size === "m" ? 0 : parent.height - height
            role: "small"
            color: Theme.c.accent2
            text: "Tomorrow   " + (root.ready ? Qt.formatDate(new Date(root.date + "T12:00"), "dddd") : "")
        }
        WText {
            id: high
            y: root.size === "m" ? label.height + 2 : 0
            role: "hero"
            text: root.ready ? WeatherData.deg(root.d.temperature_2m_max[1]) : ""
        }
        WText {
            anchors { top: high.bottom; topMargin: 4 }
            role: "small"
            text: root.ready ? "low " + WeatherData.deg(root.d.temperature_2m_min[1]) : ""
        }

        // right: icon, condition, rain and wind
        Column {
            anchors { right: parent.right; top: parent.top }
            spacing: 2
            Glyph {
                anchors.right: parent.right
                text: WeatherData.glyph(root.code, 1)
                color: root.iconColor
                font.pointSize: 17
            }
            WText {
                anchors.right: parent.right
                role: "body"; color: Theme.c.text
                text: WeatherData.words(root.code)
            }
            WText {
                anchors.right: parent.right
                role: "small"
                text: (root.rain >= 10 ? "rain " + root.rain + "%   " : "")
                    + (root.ready ? Math.round(root.d.wind_speed_10m_max?.[1] ?? 0) + " km/h" : "")
            }
        }

        // m: the day in steps of three hours
        Row {
            id: row
            visible: root.size === "m" && root.hours.length > 0
            anchors.bottom: parent.bottom
            width: parent.width
            Repeater {
                model: root.size === "m" ? root.hours : []
                Column {
                    required property int modelData
                    readonly property var h: WeatherData.hourly
                    width: row.width / Math.max(1, root.hours.length)
                    spacing: 3
                    WText { anchors.horizontalCenter: parent.horizontalCenter; role: "small"
                            text: h.time[modelData].slice(11, 13) }
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; color: root.iconColor
                            font.pointSize: 13; text: WeatherData.glyph(h.weather_code[modelData], h.is_day[modelData]) }
                    WText { anchors.horizontalCenter: parent.horizontalCenter; role: "body"; color: Theme.c.text
                            text: WeatherData.deg(h.temperature_2m[modelData]) }
                }
            }
        }
    }
}
