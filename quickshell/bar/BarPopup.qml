// A dropdown under a bar widget, in the bar's glass: centred under the widget that
// opened it (Popup.toggle(name, screen, x)), kept on screen, grows with its content.
// Closes on Esc or a click outside.
//   BarPopup { name: "media"; panelWidth: 320
//       Column { width: parent.width; ... } }
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.theme

Scope {
    id: root
    required property string name
    property int panelWidth: 300
    property int padding: 16
    property bool available: true
    default property alias content: inner.data
    readonly property bool want: Popup.open === name && available

    PanelWindow {
        id: win
        screen: Popup.screen ?? Quickshell.screens[0]
        visible: root.want || panel.opacity > 0
        anchors { top: true; left: true }
        margins {
            top: Style.barHeight + 6
            left: {
                const sw = win.screen?.width ?? 1920;
                const x = Popup.at >= 0 ? Popup.at - win.implicitWidth / 2 : sw - win.implicitWidth - Style.pad;
                return Math.max(Style.pad, Math.min(x, sw - win.implicitWidth - Style.pad));
            }
        }
        implicitWidth: root.panelWidth
        implicitHeight: Math.min(inner.height + root.padding * 2, 760)
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-popup"
        WlrLayershell.keyboardFocus: root.want ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        Timer {                 // grab only once the window is mapped, or it clears at once
            id: armed
            property bool done: false
            interval: 120
            onTriggered: done = true
        }
        Connections {
            target: root
            function onWantChanged() { armed.done = false; if (root.want) armed.restart(); }
        }
        Binding {                                     // tell the notifications where we are
            target: Popup
            property: "panel"
            value: Qt.rect(win.margins.left, win.margins.top, win.implicitWidth, win.implicitHeight)
            when: root.want
            restoreMode: Binding.RestoreValue
        }
        HyprlandFocusGrab {
            windows: [win]
            active: root.want && armed.done && !Popup.hold
            onCleared: if (!Popup.hold) Popup.close()
        }

        Rectangle {
            id: panel
            width: parent.width
            height: parent.height
            y: root.want ? 0 : -14
            opacity: root.want ? 1 : 0
            Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 180 } }
            // while it moves, draw it from one cached texture instead of every item each frame
            layer.enabled: y !== 0 || opacity < 1
            color: Qt.alpha(Theme.c.surface, Theme.glass.popup ?? 0.85)
            border.width: 1
            border.color: Theme.c.border
            focus: root.want
            Keys.onEscapePressed: Popup.close()
            clip: true

            Timer {             // Popup.snapshot: save once it has settled
                running: root.want && Popup.shot !== ""
                interval: 500
                onTriggered: {
                    const f = Popup.shot;
                    Popup.shot = "";
                    panel.grabToImage(r => { r.saveToFile(f); Popup.close(); });
                }
            }

            Item {
                id: inner
                x: root.padding; y: root.padding
                width: parent.width - root.padding * 2
                height: childrenRect.height
            }
        }
    }
}
