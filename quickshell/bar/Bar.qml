// Top bar on every monitor, laid out like macOS's menu bar:
//   workspaces  App  title      date and time      live item  tray  flag  control center  bell (side panel)
//   qs ipc call bar snapshot /path/prefix    (renders the bars only)
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.theme

Scope {
    id: root
    readonly property var light: LightState      // keeps the LED strip's sky mode running

    // Window positions come from Hyprland's client list; refresh it on window
    // events, and every second while windows exist (floating drags send none).
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (/^(openwindow|closewindow|movewindow|changefloatingmode|fullscreen|workspace|focusedmon|activewindow)/.test(e.name))
                refresh.restart();
        }
    }
    Timer { id: refresh; interval: 60; onTriggered: Hyprland.refreshToplevels() }
    Timer {
        interval: 1000; repeat: true
        running: Hyprland.toplevels.values.length > 0
        onTriggered: Hyprland.refreshToplevels()
    }

    Variants {
        id: bars
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "qs-bar"
            anchors { top: true; left: true; right: true }
            implicitHeight: Style.barHeight
            color: "transparent"

            readonly property string live: DiscordState.online && DiscordState.voice !== null ? "discord"
                                         : FoodState.o !== null ? "food"
                                         : VncState.active ? "vnc"
                                         : MediaState.hasTrack ? "media" : ""
            readonly property var windows: Screens.windows(modelData)
            readonly property string mode: Screens.mode(modelData)
            readonly property real alpha: mode === "blend" ? 0.18
                                        : mode === "glass" ? (Theme.glass.bar ?? 0.86) : 1

            Rectangle {
                id: content
                anchors.fill: parent
                color: Qt.alpha(Theme.c.bar, win.alpha)
                Behavior on color { ColorAnimation { duration: 350; easing.type: Easing.OutQuad } }

                Rectangle {                          // 1px bottom edge
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: 1
                    color: Theme.c.barBorder
                    opacity: win.mode === "blend" ? 0 : 1
                    Behavior on opacity { NumberAnimation { duration: 350 } }
                }

                Row {
                    id: left
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    spacing: Style.gap
                    Workspaces { screen: win.modelData }
                }

                Title {
                    screen: win.modelData
                    anchors { left: left.right; leftMargin: Style.gap; verticalCenter: parent.verticalCenter }
                    width: Math.max(0, clock.x - x - Style.gap * 2)
                }

                Clock {
                    id: clock
                    screen: win.modelData
                    anchors.centerIn: parent
                    // the desktop clock takes over on an empty workspace
                    opacity: win.mode === "blend" ? 0 : 1
                    Behavior on opacity { NumberAnimation { duration: 350 } }
                }

                Row {
                    id: right
                    anchors { right: parent.right; rightMargin: Style.pad; verticalCenter: parent.verticalCenter }
                    spacing: Style.gap
                    // One live item, whatever matters most right now: a call wins (the
                    // Discord widget, which also shows unread DMs), then food on its way,
                    // a VNC session, then what's playing. The rest is in the control center.
                    Discord { id: discord; screen: win.modelData }
                    Food { screen: win.modelData; visible: win.live === "food" }
                    Vnc { screen: win.modelData; visible: win.live === "vnc" }
                    Media {
                        screen: win.modelData
                        visible: win.live === "media"
                        // everything between the clock and the other items on the right
                        room: content.width / 2 - clock.width / 2 - Style.gap * 2 - Style.pad
                              - [discord, tray, layout, cc].reduce((w, i) => w + (i.visible ? i.width + Style.gap : 0), 0)
                    }
                    Tray { id: tray; window: win }
                    Layout { id: layout }
                    Item {                           // the side panel: a bell, with what came in since it was last open
                        readonly property bool open: Popup.open === "side" && Popup.screen === win.modelData
                        implicitWidth: bell.implicitWidth + (count.visible ? count.implicitWidth + 4 : 0) + 6
                        implicitHeight: Style.barHeight
                        Row {
                            anchors.centerIn: parent
                            spacing: 4
                            Glyph {
                                id: bell
                                anchors.verticalCenter: parent.verticalCenter
                                text: NotifStore.dnd ? "\u{F009B}" : "\u{F009A}"
                                color: parent.parent.open || NotifStore.unseen > 0 ? Theme.c.accent : Theme.c.text
                            }
                            Label {
                                id: count
                                visible: NotifStore.unseen > 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: NotifStore.unseen
                                color: Theme.c.accent
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Popup.toggle("side", win.modelData, -1)
                        }
                    }
                    Item {                           // control center: white, so it stands out
                        id: cc
                        readonly property bool open: Popup.open === "control" && Popup.screen === win.modelData
                        implicitWidth: ccGlyph.implicitWidth + 6
                        implicitHeight: Style.barHeight
                        Glyph {
                            id: ccGlyph
                            anchors.centerIn: parent
                            text: "\u{F062E}"
                            color: parent.open ? Theme.c.accent : Theme.c.text
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Popup.toggle("control", win.modelData, -1)
                        }
                    }
                }
            }

            function snapshot(prefix) {
                content.grabToImage(r => r.saveToFile(prefix + "-" + win.modelData.name + ".png"));
            }
        }
    }

    IpcHandler {
        target: "bar"
        function snapshot(prefix: string): void {
            for (let i = 0; i < bars.instances.length; i++) bars.instances[i].snapshot(prefix);
        }
        function status(): string {
            const out = [];
            for (let i = 0; i < bars.instances.length; i++) {
                const b = bars.instances[i];
                out.push(b.modelData.name + "   " + b.mode + "   windows " + b.windows.length);
            }
            return out.join("\n");
        }
    }
}
