pragma Singleton
// The Yeelight strip (bin/light). In "sky" mode (`light sky`) the strip takes the
// sky's colour, the same hue the accents and borders follow (Theme.skyAccent), at full
// colour; brightness stays yours. It only sends when the colour really moves, at most
// once a minute, with a slow fade, so it drifts with the sunset.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme

Singleton {
    id: root
    readonly property string mode: modeFile.text().trim() || "manual"
    readonly property bool following: mode === "sky"
    // the sky's hue and saturation at full value: an LED shows colour, not darkness
    readonly property color target: Theme.skyAccent.a === 0 ? "transparent"
        : Qt.hsva(Math.max(0, Theme.skyAccent.hsvHue), Math.max(0.55, Theme.skyAccent.hsvSaturation), 1, 1)
    property string sent: ""
    // what the strip says it is (bin/light status --json), read every 20 s and right
    // after each change
    property var st: null
    readonly property bool power: st?.on ?? false
    readonly property int bright: st?.bright ?? 0
    readonly property color shown: st ? (st.colorMode === 2 ? kelvin(st.ct) : st.rgb) : "transparent"
    function kelvin(k) {                      // rough white for a colour temperature
        const t = Math.max(0, Math.min(1, (k - 1700) / 4800));
        return Qt.rgba(1, 0.62 + 0.33 * t, 0.32 + 0.6 * t, 1);
    }
    Process {
        id: poll
        command: [Theme.cinderRoot + "/bin/light", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: { try { const d = JSON.parse(text); if (!d.error) root.st = d; } catch (e) {} }
        }
    }
    function refresh() { if (!poll.running) poll.running = true; }
    Timer { interval: 20000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }
    Timer { id: soon; interval: 900; onTriggered: root.refresh() }
    // commands for widgets and the control center
    function toggle() { if (st) st = Object.assign({}, st, { on: !st.on }); run(["toggle"]); }
    function setBright(v) {
        v = Math.max(1, Math.min(100, Math.round(v)));
        if (st) st = Object.assign({}, st, { bright: v, on: true });
        run(["bright", String(v)]);
    }
    function setColor(hex) { if (st) st = Object.assign({}, st, { rgb: hex, colorMode: 1, on: true, mode: "manual" }); run(["color", hex]); }
    function setWarm(k) { if (st) st = Object.assign({}, st, { ct: k, colorMode: 2, on: true, mode: "manual" }); run(["warm", String(k)]); }
    function followSky() { run(["sky"]); }

    FileView {
        id: modeFile
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/cinder-light"
        watchChanges: true; onFileChanged: reload(); printErrors: false
    }

    function run(args) {
        const p = runner.createObject(root, { command: [Theme.cinderRoot + "/bin/light", ...args] });
        p.running = true;
        soon.restart();
    }
    Component { id: runner; Process { onExited: destroy() } }

    function push() {
        if (!following || target.a === 0) return;
        const hex = target.toString();
        if (hex === sent) return;
        sent = hex;
        run(["color", hex, "20000", "--keep-mode"]);     // a 20 s fade
    }
    onFollowingChanged: { sent = ""; push(); }
    onTargetChanged: if (!pacer.running) { push(); pacer.start(); }
    Timer { id: pacer; interval: 60000; onTriggered: root.push() }
}
