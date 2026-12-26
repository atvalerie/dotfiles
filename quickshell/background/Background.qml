// Shader background on every monitor, one shared clock so they stay in sync.
//   qs ipc call background calibrate true|false
//   qs ipc call background pixelLayout true|false   (bin/screenshot uses it)
//   qs ipc call background setHour 17.5      (preview a time of day; -1 = live)
//   qs ipc call background status
//   qs ipc call background snapshot /path/prefix   (renders the background only)
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.theme

Scope {
    id: root
    property real time: 0            // flow time: advances a little faster with music
    property real lastMs: Date.now()

    // the clock only runs while some monitor is showing the background
    readonly property bool anyVisible: {
        for (let i = 0; i < windows.instances.length; i++)
            if (windows.instances[i].showing) return true;
        return false;
    }

    // a fullscreen window has focus (gaming): freeze everything, on every
    // monitor, so the GPU does no background work at all
    readonly property bool gaming: Hyprland.focusedWorkspace?.hasFullscreen ?? false
    readonly property bool animating: anyVisible && !gaming

    Timer {
        interval: Math.round(1000 / (Sky.config.fps ?? 30))
        running: root.animating; repeat: true
        onTriggered: {
            const now = Date.now();
            const dt = Math.min(0.2, (now - root.lastMs) / 1000);
            root.lastMs = now;
            root.time += dt * (1 + Audio.level * 1.2);
        }
        onRunningChanged: root.lastMs = Date.now()
    }
    Binding { target: Audio; property: "wanted"; value: root.animating }

    Variants {
        id: windows
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "qs-background"
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            color: remote ? Theme.c.bg : "black"

            // fade out (and stop rendering) behind fullscreen windows
            readonly property var hyprMonitor: Hyprland.monitorFor(modelData)
            readonly property bool covered: hyprMonitor?.activeWorkspace?.hasFullscreen ?? false
            property real fadeLevel: covered ? 0 : 1
            Behavior on fadeLevel { NumberAnimation { duration: 700; easing.type: Easing.InOutQuad } }
            // the VNC output (HEADLESS-*) gets a flat colour: an animated sky would make
            // every frame new and eat the remote connection's bandwidth
            readonly property bool remote: modelData.name.startsWith("HEADLESS-")
            readonly property bool showing: fadeLevel > 0.001 && !remote

            ShaderEffect {
                id: fx
                anchors.fill: parent
                visible: win.showing
                fragmentShader: Qt.resolvedUrl("shaders/flow.frag.qsb")
                // render at reduced resolution; soft shapes don't need more
                layer.enabled: (Sky.config.renderScale ?? 1) < 1
                layer.smooth: true
                layer.textureSize: Qt.size(width * (Sky.config.renderScale ?? 1),
                                           height * (Sky.config.renderScale ?? 1))

                property real time: root.time
                property real calib: Calibration.active ? 1 : 0
                property real fade: win.fadeLevel
                property vector2d originMm: Calibration.origin(win.modelData)
                property vector2d sizeMm: Calibration.sizeMm(win.modelData)
                property vector2d canvasMm: Calibration.canvas
                property real scaleMm: Sky.config.waveScaleMm ?? 160
                property real energy: Audio.level
                property color c0: Sky.c0
                property color c1: Sky.c1
                property color c2: Sky.c2
                property color c3: Sky.c3
                property color accent: Theme.c.accent
            }

            function snapshot(prefix) {
                fx.grabToImage(r => r.saveToFile(prefix + "-" + win.modelData.name + ".png"));
            }
        }
    }

    IpcHandler {
        target: "background"
        function calibrate(on: bool): void { Calibration.active = on; }
        // seamless-in-screenshots layout, see Calibration.pixelLayout
        function pixelLayout(on: bool): void { Calibration.pixelLayout = on; }
        function setHour(h: real): void { Sky.overrideHour = h; }
        function snapshot(prefix: string): void {
            for (let i = 0; i < windows.instances.length; i++) windows.instances[i].snapshot(prefix);
        }
        function status(): string {
            const lines = ["clock " + (root.animating ? "running" : root.gaming ? "frozen (fullscreen focused)" : "paused")
                           + "   sun " + Sky.elevation.toFixed(1) + "° " + (Sky.rising ? "rising" : "setting")
                           + "   phase " + Sky.phase
                           + "   hour " + (Sky.overrideHour >= 0 ? Sky.overrideHour : "live")
                           + "   audio " + Audio.level.toFixed(2)
                           + "   layout " + (Calibration.pixelLayout ? "pixels" : "physical")];
            for (let i = 0; i < windows.instances.length; i++) {
                const w = windows.instances[i], s = w.modelData;
                const o = Calibration.origin(s), z = Calibration.sizeMm(s);
                lines.push(s.name + (w.covered ? "   covered (fullscreen)" : "   showing")
                           + "   origin " + o.x.toFixed(1) + "," + o.y.toFixed(1)
                           + " mm   size " + z.x.toFixed(1) + "x" + z.y.toFixed(1)
                           + " mm   density " + s.physicalPixelDensity.toFixed(3));
            }
            return lines.join("\n");
        }
    }
}
