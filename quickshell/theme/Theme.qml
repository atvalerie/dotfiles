pragma Singleton
// The active scheme (~/dotfiles/theme/current.json) + fonts, live-reloaded.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root
    // the dotfiles folder; the login screen runs from a system copy and sets
    // CINDER_ROOT to it (bin/install-greeter)
    readonly property string cinderRoot: Quickshell.env("CINDER_ROOT") || Quickshell.env("HOME") + "/dotfiles"
    readonly property string dir: cinderRoot + "/theme"

    FileView {
        id: schemeFile
        path: root.dir + "/current.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }
    FileView {
        id: fontsFile
        path: root.dir + "/fonts.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }

    // windows of another Linux user (bin/foreign-user): one pair of reds, scheme-independent
    FileView {
        id: foreignFile
        path: root.dir + "/foreign.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }
    readonly property var foreign: JSON.parse(foreignFile.text() || '{"active":"#ff2b2b","inactive":"#a31616"}')

    readonly property var scheme: JSON.parse(schemeFile.text())

    // The main monitor (switcher, the lock screen's "while you were away" panel, the
    // login screen's buttons): "mainMonitor" in quickshell/background/config.json, or the
    // largest screen when that's empty or not connected
    FileView {
        id: shellFile
        path: root.cinderRoot + "/quickshell/background/config.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }
    readonly property string mainMonitor: {
        let want = "";
        try { want = JSON.parse(shellFile.text() || "{}").mainMonitor || ""; } catch (e) {}
        const screens = Quickshell.screens.filter(s => !s.name.startsWith("HEADLESS"));
        if (want && screens.some(s => s.name === want)) return want;
        let best = null;
        for (const s of screens)
            if (!best || s.width * s.height > best.width * best.height) best = s;
        return best ? best.name : "";
    }
    // 0 by day, 1 at night: set from the sun (background/Sky.qml). The accents dim a
    // little toward night.
    property real warmth: 0
    // The sky's brightest band right now (Sky.c3, set by background/Sky.qml). The accent
    // and border colours take its hue: pink-red at dawn and dusk, orange at sunset,
    // gold by day. Each keeps its own saturation and lightness.
    property color skyAccent: "transparent"
    readonly property var base: scheme.colors
    readonly property var tinted: ["accent", "accent2", "accentDim", "borderActive", "border", "barBorder"]
    readonly property var dimmed: ["accent", "accent2", "borderActive"]
    // degrees between the scheme's accent and the sky (whole degrees, so it settles)
    readonly property int skyShift: {
        if (skyAccent.a === 0 || !base.accent) return 0;
        const a = Qt.color(base.accent).hslHue, b = skyAccent.hslHue;
        if (a < 0 || b < 0) return 0;
        return Math.round((((b - a) * 360 + 540) % 360) - 180);
    }
    readonly property var c: {
        const out = Object.assign({}, base);
        for (const k of tinted)
            if (base[k]) out[k] = tint(base[k], skyShift, dimmed.includes(k) ? warmth : 0);
        return out;
    }
    function tint(hex, shift, w) {
        const x = Qt.color(hex);
        if (x.hslHue < 0 || (shift === 0 && w <= 0.001)) return hex;
        const h = ((x.hslHue * 360 + shift) % 360 + 360) % 360;
        return Qt.hsla(h / 360, x.hslSaturation, x.hslLightness * (1 - 0.06 * w), 1).toString();
    }

    // The same tint goes out to the rest of the desktop. The login screen runs this
    // file too, from a system copy (CINDER_ROOT set): it leaves both alone.
    readonly property bool live: !Quickshell.env("CINDER_ROOT")
    // Discord: its theme is rewritten (bin/apply-theme --discord-tint=SHIFT,W) when
    // the shift moves a degree or the warmth a twentieth
    readonly property string discordTint: skyShift + "," + Math.round(warmth * 20) / 20
    onDiscordTintChanged: if (live) discordTimer.restart()
    Timer {
        id: discordTimer
        interval: 2000
        onTriggered: discordRun.running ? restart() : discordRun.running = true
    }
    Process {
        id: discordRun
        command: [root.cinderRoot + "/bin/apply-theme", "--discord-tint=" + root.discordTint]
    }
    // Hyprland's window borders, set live (and again after a config reload, which
    // puts back the plain scheme colours from hypr/modules/look.lua)
    readonly property string hyprBorders: "rgb(" + String(c.borderActive).slice(1) + ")|rgb(" + String(c.border).slice(1) + ")"
    onHyprBordersChanged: if (live) hyprTimer.restart()
    Connections {
        target: Hyprland
        enabled: root.live
        function onRawEvent(e) { if (e.name === "configreloaded") hyprTimer.restart(); }
    }
    Timer {
        id: hyprTimer
        interval: 500
        onTriggered: hyprRun.running ? restart() : hyprRun.running = true
    }
    Process {
        id: hyprRun
        command: {
            const [a, i] = root.hyprBorders.split("|");
            return ["hyprctl", "dispatch", `function() hl.config({ general = { col = { active_border = "${a}", inactive_border = "${i}" } } }) end`];
        }
    }
    Component.onCompleted: if (live) { discordTimer.restart(); hyprTimer.restart(); }
    readonly property var glass: scheme.glass ?? ({})
    readonly property var skyKeys: scheme.skyKeys ?? []
    readonly property var fonts: JSON.parse(fontsFile.text())
}
