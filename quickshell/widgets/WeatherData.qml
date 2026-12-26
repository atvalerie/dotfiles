pragma Singleton
// Weather for the configured location (Open-Meteo, no key; only the city
// coordinates from background/config.json are sent), shared by the weather and
// tomorrow widgets. Refreshes every 15 min while one of them is on screen,
// cached in ~/.cache/qs-weather.json.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.background

Singleton {
    id: root

    property int users: 0                    // widgets showing weather; fetch only while > 0
    readonly property string cache: Quickshell.env("HOME") + "/.cache/qs-weather.json"
    property var wx: null
    readonly property var cur: wx?.current ?? null
    readonly property var hourly: wx?.hourly ?? null
    readonly property var daily: wx?.daily ?? null
    readonly property bool fetching: fetch.running

    FileView {
        id: cacheFile
        path: root.cache
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.wx = JSON.parse(text()); } catch (e) {} }
    }
    Component.onCompleted: { try { wx = JSON.parse(cacheFile.text()); } catch (e) {} }

    Process {
        id: fetch
        readonly property var loc: Sky.config.location
        command: ["sh", "-c",
            "curl -sf --max-time 20 'https://api.open-meteo.com/v1/forecast?latitude=" + loc.lat +
            "&longitude=" + loc.lon +
            "&current=temperature_2m,apparent_temperature,weather_code,is_day,wind_speed_10m,relative_humidity_2m" +
            "&hourly=temperature_2m,weather_code,is_day,precipitation_probability&forecast_hours=48" +
            "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max," +
            "wind_speed_10m_max,sunrise,sunset&forecast_days=6&timezone=auto'" +
            " > '" + root.cache + ".tmp' && mv '" + root.cache + ".tmp' '" + root.cache + "'"]
    }
    Timer {                                  // fetch when stale (> 15 min) or missing new fields
        interval: 60000; repeat: true; triggeredOnStart: true
        running: root.users > 0
        onTriggered: {
            const t = root.wx?.current?.time ? new Date(root.wx.current.time).getTime() : 0;
            const old = !root.wx?.daily?.precipitation_probability_max;
            if (!fetch.running && (old || Date.now() - t > 15 * 60000)) fetch.running = true;
        }
    }

    // WMO weather codes -> Nerd Font glyph + words
    function glyph(code, day) {
        if (code === 0 || code === 1) return day ? "\u{F0599}" : "\u{F0594}";
        if (code === 2) return day ? "\u{F0595}" : "\u{F0F31}";
        if (code === 3) return "\u{F0590}";
        if (code === 45 || code === 48) return "\u{F0591}";
        if (code >= 51 && code <= 57) return "\u{F0597}";
        if (code >= 61 && code <= 67) return code >= 65 ? "\u{F0596}" : "\u{F0597}";
        if (code >= 71 && code <= 77) return "\u{F0598}";
        if (code >= 80 && code <= 82) return "\u{F0596}";
        if (code === 85 || code === 86) return "\u{F0F36}";
        if (code >= 95) return "\u{F067E}";
        return "\u{F0590}";
    }
    function words(code) {
        const w = { 0: "Clear", 1: "Mostly clear", 2: "Partly cloudy", 3: "Overcast", 45: "Fog", 48: "Icy fog",
                    51: "Light drizzle", 53: "Drizzle", 55: "Heavy drizzle", 56: "Freezing drizzle", 57: "Freezing drizzle",
                    61: "Light rain", 63: "Rain", 65: "Heavy rain", 66: "Freezing rain", 67: "Freezing rain",
                    71: "Light snow", 73: "Snow", 75: "Heavy snow", 77: "Snow grains",
                    80: "Showers", 81: "Showers", 82: "Heavy showers", 85: "Snow showers", 86: "Snow showers",
                    95: "Thunderstorm", 96: "Thunderstorm", 99: "Thunderstorm" };
        return w[code] ?? "";
    }
    function deg(v) { const r = Math.round(v); return (r < 0 ? "−" : "") + Math.abs(r) + "°"; }
}
