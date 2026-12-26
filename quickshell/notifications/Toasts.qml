// Heads-up toasts: when something you switch changes, a small bar near the bottom
// centre of the focused screen says so for a moment ("Do Not Disturb on"). It
// watches the state itself, so it answers keys, the control center and scripts
// alike. One at a time: a new one replaces the one showing. Nothing at startup.
//   Do Not Disturb, mic, keyboard layout, night light, privacy, LED strip,
//   VNC connects, Discord mute and deafen
//   qs ipc call toasts say <glyph> <text>
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import qs.theme
import qs.bar
import qs.background

Scope {
    id: root
    property string glyph
    property string text
    property bool on: true                             // lights the icon square
    property bool showing: false
    property bool ready: false                         // skip the values the shell starts with
    Timer { running: true; interval: 3000; onTriggered: root.ready = true }

    function show(g, t, lit) {
        if (!ready) return;
        glyph = g; text = t; on = lit ?? true;
        showing = true;
        hide.restart();
    }
    Timer { id: hide; interval: 1600; onTriggered: root.showing = false }

    // ------------------------------------------------------------------ what to watch
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [root.source] }
    readonly property bool micMuted: source?.audio?.muted ?? false

    Connections { target: NotifStore
        function onDndChanged() { root.show(NotifStore.dnd ? "\u{F009B}" : "\u{F009A}", "Do Not Disturb " + (NotifStore.dnd ? "on" : "off"), NotifStore.dnd); } }
    onMicMutedChanged: show(micMuted ? "\u{F036D}" : "\u{F036C}", micMuted ? "Mic muted" : "Mic on", !micMuted)
    Connections { target: KeyboardState
        function onShortChanged() { if (KeyboardState.short) root.show("\u{F030C}", KeyboardState.long); } }
    Connections { target: NightState
        function onEnabledChanged() { root.show("\u{F0594}", "Night Light " + (NightState.enabled ? "on" : "off"), NightState.enabled); } }
    Connections { target: Privacy
        function onActiveChanged() { root.show(Privacy.active ? "\u{F0209}" : "\u{F0208}", Privacy.active ? "Private" : "Not private", Privacy.active); } }
    Connections { target: LightState
        function onPowerChanged() { if (LightState.st) root.show(LightState.power ? "\u{F06E8}" : "\u{F06E9}", "LED strip " + (LightState.power ? "on" : "off"), LightState.power); } }
    Connections { target: VncState
        function onConnectedChanged() {
            root.show("\u{F0379}", VncState.connected ? "VNC: " + VncState.clients.map(c => c.address).join(", ") + " connected"
                                                      : "VNC: disconnected", VncState.connected);
        } }
    Connections { target: DiscordState
        function onMutedChanged() { if (DiscordState.online) root.show(DiscordState.muted ? "\u{F036D}" : "\u{F036C}", "Discord " + (DiscordState.muted ? "muted" : "unmuted"), !DiscordState.muted); }
        function onDeafenedChanged() { if (DiscordState.online) root.show(DiscordState.deafened ? "\u{F07CE}" : "\u{F02CB}", "Discord " + (DiscordState.deafened ? "deafened" : "undeafened"), !DiscordState.deafened); } }

    // ------------------------------------------------------------------ the toast
    PanelWindow {
        id: win
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        visible: root.showing || bar.opacity > 0
        anchors.bottom: true
        margins.bottom: 90
        implicitWidth: row.implicitWidth + 24 + 40
        implicitHeight: 44 + 20
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-toast"
        mask: Region {}                                // never in the way of the mouse

        Rectangle {
            id: bar
            anchors.horizontalCenter: parent.horizontalCenter
            width: row.implicitWidth + 7 + 14            // 7 around the icon, 14 after the text
            height: 44
            y: root.showing ? 10 : 22
            opacity: root.showing ? 1 : 0
            Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 200 } }
            color: Qt.alpha(Theme.c.surface, Theme.glass.popup ?? 0.85)
            border.width: 1
            border.color: Theme.c.border
            Row {
                id: row
                anchors { left: parent.left; leftMargin: 7; verticalCenter: parent.verticalCenter }
                spacing: 10
                Rectangle {
                    width: 30; height: 30
                    color: root.on ? Theme.c.accent : Qt.alpha(Theme.c.text, 0.08)
                    Behavior on color { ColorAnimation { duration: 150 } }
                    InkGlyph { anchors.centerIn: parent; text: root.glyph; size: 16; color: root.on ? Theme.c.bg : Theme.c.text }
                }
                PopupText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.text
                    size: 13; weight: 600
                }
            }
        }
    }

    IpcHandler {
        target: "toasts"
        function say(glyph: string, text: string): void { root.show(glyph, text, true); }
        function snapshot(file: string): void { bar.grabToImage(r => r.saveToFile(file)); }
    }
}
