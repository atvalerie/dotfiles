// Night light: the screen's colour temperature follows the same sun as the sky.
//   day (sun above `dayElev`)            neutral
//   golden hour down to sunset (0°)      day -> sunset temperature
//   twilight down to `nightElev`         sunset -> night temperature
// Applied through hyprsunset's IPC (hyprctl hyprsunset ...; the service starts it
// neutral). Never changes while a fullscreen window has focus, so a game doesn't
// shift colour mid-round; it catches up when you leave. Settings: config.json
// "nightLight" { enabled, day, sunset, night, dayElev, nightElev }.
//   qs ipc call nightlight status | enable true|false | set <K> (pin; 0 = follow the sun)
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Scope {
    id: root
    readonly property var cfg: Sky.config.nightLight ?? ({})
    readonly property bool enabled: NightState.enabled
    readonly property int pinned: NightState.pinned          // > 0: hold this temperature
    readonly property bool gaming: Hyprland.focusedWorkspace?.hasFullscreen ?? false

    // 0 = full day, 1 = full night, from the sun elevation, smoothed
    function smooth(t) { t = Math.max(0, Math.min(1, t)); return t * t * (3 - 2 * t); }
    readonly property int wanted: {
        if (!enabled) return 0;
        if (pinned > 0) return pinned;
        const e = Sky.elevation;
        const day = cfg.day ?? 6500, sunset = cfg.sunset ?? 4800, night = cfg.night ?? 3700;
        const hi = cfg.dayElev ?? 8, lo = cfg.nightElev ?? -8;
        let k;
        if (e >= hi) k = day;
        else if (e >= 0) k = sunset + (day - sunset) * smooth(e / hi);
        else k = night + (sunset - night) * smooth(1 - e / lo);
        k = Math.round(k / 50) * 50;
        return k >= day - 25 ? 0 : k;            // 0 = neutral
    }
    property int applied: -1

    function apply() {
        if (gaming || wanted === applied) return;
        cmd.command = wanted === 0 ? ["hyprctl", "hyprsunset", "identity"]
                                   : ["hyprctl", "hyprsunset", "temperature", String(wanted)];
        cmd.running = true;
        applied = wanted;
    }
    Process { id: cmd }
    onWantedChanged: apply()
    onGamingChanged: apply()
    // hyprsunset may have restarted (neutral again): re-send now and then
    Timer {
        interval: 300000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: { root.applied = -1; root.apply(); }
    }

    IpcHandler {
        target: "nightlight"
        function status(): string {
            return (root.enabled ? "on" : "off")
                + "   sun " + Sky.elevation.toFixed(1) + "°"
                + "   wanted " + (root.wanted === 0 ? "neutral" : root.wanted + "K")
                + (root.pinned > 0 ? " (pinned)" : "")
                + "   applied " + (root.applied <= 0 ? "neutral" : root.applied + "K")
                + (root.gaming ? "   holding (fullscreen focused)" : "");
        }
        function enable(on: bool): void { NightState.enabled = on; }
        function set(kelvin: int): void { NightState.pinned = kelvin; }
    }
}
