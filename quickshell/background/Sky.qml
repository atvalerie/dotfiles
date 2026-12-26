pragma Singleton
// Sun elevation for the configured location (computed locally) and the sky
// colours blended from the scheme's skyKeys. `overrideHour` previews any time.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme

Singleton {
    id: root

    FileView {
        id: cfgFile
        path: Theme.cinderRoot + "/quickshell/background/config.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }
    // your own location (and other personal values) live in config/local.json, not in git
    FileView {
        id: localFile
        path: Theme.cinderRoot + "/config/local.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }
    readonly property var local: { try { return JSON.parse(localFile.text() || "{}"); } catch (e) { return {}; } }
    readonly property var config: {
        const c = JSON.parse(cfgFile.text());
        if (local.location) c.location = local.location;
        return c;
    }

    property real overrideHour: -1          // >= 0: pretend it's this hour today
    property real elevation: 0
    property bool rising: true

    function now() {
        const d = new Date();
        if (overrideHour >= 0) {
            d.setHours(Math.floor(overrideHour), Math.round((overrideHour % 1) * 60), 0, 0);
        }
        return d;
    }

    // NOAA-style low-precision solar position; returns degrees above horizon
    function sunElevation(date, lat, lon) {
        const rad = Math.PI / 180;
        const d = date.getTime() / 86400000 + 2440587.5 - 2451545.0;
        const g = (357.529 + 0.98560028 * d) * rad;
        const q = 280.459 + 0.98564736 * d;
        const L = (q + 1.915 * Math.sin(g) + 0.020 * Math.sin(2 * g)) * rad;
        const e = (23.439 - 0.00000036 * d) * rad;
        const ra = Math.atan2(Math.cos(e) * Math.sin(L), Math.cos(L));
        const dec = Math.asin(Math.sin(e) * Math.sin(L));
        const gmst = ((18.697374558 + 24.06570982441908 * d) % 24 + 24) % 24;
        const ha = (gmst * 15 + lon) * rad - ra;
        return Math.asin(Math.sin(lat * rad) * Math.sin(dec)
                         + Math.cos(lat * rad) * Math.cos(dec) * Math.cos(ha)) / rad;
    }

    // sunrise / sunset (Date or null) for the day of `date`, by scanning the
    // elevation in 5 minute steps for the -0.833° crossing (refraction + disc)
    function sunEvents(date) {
        const loc = config.location;
        const d0 = new Date(date); d0.setHours(0, 0, 0, 0);
        const h0 = -0.833;
        let rise = null, set = null;
        let prev = sunElevation(d0, loc.lat, loc.lon);
        for (let m = 5; m <= 1440; m += 5) {
            const t = new Date(d0.getTime() + m * 60000);
            const e = sunElevation(t, loc.lat, loc.lon);
            if ((prev - h0) * (e - h0) < 0) {
                const f = (h0 - prev) / (e - prev);
                const at = new Date(t.getTime() - (1 - f) * 300000);
                if (e > prev) rise = rise ?? at; else set = at;
            }
            prev = e;
        }
        return { rise: rise, set: set };
    }
    function elevationAt(date) {
        return sunElevation(date, config.location.lat, config.location.lon);
    }

    function update() {
        const loc = config.location;
        const d = now();
        elevation = sunElevation(d, loc.lat, loc.lon);
        rising = sunElevation(new Date(d.getTime() + 600000), loc.lat, loc.lon) > elevation;
        // the UI's accents dim a little in the evening (off with nightLight.warmUi: false)
        const hi = config.nightLight?.dayElev ?? 8, lo = config.nightLight?.nightElev ?? -8;
        const t = Math.max(0, Math.min(1, (hi - elevation) / (hi - lo)));
        Theme.warmth = (config.nightLight?.warmUi ?? true) ? t * t * (3 - 2 * t) : 0;
    }

    function mixColor(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t,
                       a.b + (b.b - a.b) * t, 1);
    }

    // blend the two keyframes around the current elevation
    readonly property var blend: {
        const keys = Theme.skyKeys;
        if (!keys.length) return null;
        let i = 0;
        while (i < keys.length - 1 && keys[i + 1].elev <= elevation) i++;
        const a = keys[i], b = keys[Math.min(i + 1, keys.length - 1)];
        const span = b.elev - a.elev;
        const t = span > 0 ? Math.max(0, Math.min(1, (elevation - a.elev) / span)) : 0;
        const s = t * t * (3 - 2 * t);
        return { a: a, b: b, t: s };
    }
    function key(n) {
        if (!blend) return "#000000";
        return mixColor(Qt.color(blend.a[n]), Qt.color(blend.b[n]), blend.t);
    }
    readonly property color c0: key("c0")
    readonly property color c1: key("c1")
    readonly property color c2: key("c2")
    readonly property color c3: key("c3")
    onC3Changed: Theme.skyAccent = c3      // the UI's accents follow the sky's hue
    Component.onCompleted: Theme.skyAccent = c3
    readonly property string phase: blend ? (blend.t < 0.5 ? blend.a.name : blend.b.name) : "none"

    Timer {
        interval: 60000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.update()
    }
    onOverrideHourChanged: update()
}
