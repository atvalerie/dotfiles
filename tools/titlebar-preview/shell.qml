// Title bar colour candidates (hyprbars: one bar colour for all windows,
// only the title text colour differs per focus). Frosted over a stand-in backdrop.
// Run: quickshell -p ~/dotfiles/tools/titlebar-preview/shell.qml   (PREVIEW_SHOT=file.png to capture)
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root
    FileView { id: fv; path: Quickshell.env("HOME") + "/dotfiles/theme/current.json"; blockLoading: true }
    readonly property var c: JSON.parse(fv.text()).colors
    readonly property var sky: JSON.parse(fv.text()).sky

    // name, bar colour, alpha, active title, inactive title
    readonly property var variants: [
        { name: "current   clay",      bar: "#603a28", a: 0.88, on: c.text,  off: c.textMute },
        { name: "espresso",            bar: "#22160f", a: 0.92, on: c.text,  off: c.textMute },
        { name: "rust",                bar: "#7c3a1c", a: 0.92, on: "#fff1e4", off: "#c99a80" },
        { name: "burnt orange",        bar: "#a84d1f", a: 0.94, on: "#fff4ea", off: "#e8b597" },
        { name: "tan   dark text",     bar: "#c08a62", a: 0.94, on: "#1a110c", off: "#5e3d2a" },
        { name: "cocoa   orange text", bar: "#2e1c13", a: 0.92, on: c.accent, off: c.textMute },
    ]

    FloatingWindow {
        title: "titlebar-preview"
        implicitWidth: 1500; implicitHeight: 820
        color: "#000000"

        Timer {
            interval: 1500; running: Quickshell.env("PREVIEW_SHOT") !== ""
            onTriggered: content.grabToImage(r => r.saveToFile(Quickshell.env("PREVIEW_SHOT")))
        }

        Item {
            id: content
            anchors.fill: parent

            Item {
                id: backdrop
                anchors.fill: parent
                layer.enabled: true
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0; color: root.sky.top }
                        GradientStop { position: 1; color: root.sky.bottom }
                    }
                }
                Item {
                    anchors.fill: parent
                    layer.enabled: true
                    layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 64 }
                    Rectangle { x: 200;  y: 40;  width: 300; height: 300; radius: 150; color: root.sky.glow1; opacity: 0.5 }
                    Rectangle { x: 900;  y: 300; width: 360; height: 360; radius: 180; color: root.sky.glow2; opacity: 0.6 }
                    Rectangle { x: 1200; y: 20;  width: 220; height: 220; radius: 110; color: root.sky.glow1; opacity: 0.35 }
                }
            }

            GridLayout {
                anchors.fill: parent; anchors.margins: 24
                columns: 3; rowSpacing: 24; columnSpacing: 24
                Repeater {
                    model: root.variants
                    delegate: Item {
                        id: cell
                        required property var modelData
                        Layout.fillWidth: true; Layout.fillHeight: true
                        Text {
                            text: cell.modelData.name + "   " + cell.modelData.bar
                            color: root.c.text; font { family: "Fredoka"; pixelSize: 16; weight: 600 }
                        }
                        Win { x: 0;  y: 30; width: cell.width - 50; height: cell.height - 80; v: cell.modelData; active: false; title: "helium   Monitors   Hyprland Wiki" }
                        Win { x: 50; y: 76; width: cell.width - 50; height: cell.height - 80; v: cell.modelData; active: true;  title: "kitty   ~/dotfiles" }
                    }
                }
            }
        }
    }

    component Win: Item {
        id: w
        property var v
        property bool active
        property string title
        // frosted window body + bar
        ShaderEffectSource {
            id: src; anchors.fill: parent; visible: false; sourceItem: backdrop
            sourceRect: { const p = backdrop.mapFromItem(w, 0, 0); return Qt.rect(p.x, p.y, w.width, w.height); }
        }
        MultiEffect { anchors.fill: parent; source: src; autoPaddingEnabled: false; blurEnabled: true; blur: 1; blurMax: 48 }
        Rectangle { anchors.fill: parent; color: Qt.rgba(0.102, 0.067, 0.047, 0.80) }
        Rectangle {
            id: bar; x: 0; y: 0; width: parent.width; height: 28
            color: { const k = Qt.color(w.v.bar); return Qt.rgba(k.r, k.g, k.b, w.v.a); }
            Text {
                anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                text: w.title
                color: w.active ? w.v.on : w.v.off
                font { family: "Fredoka"; pixelSize: 15; weight: 500 }
            }
        }
        Column {
            x: 12; y: 40; spacing: 4
            Text { text: "~/dotfiles  main"; color: root.c.accent; font { family: "GoogleSansCode Nerd Font"; pixelSize: 13 } }
            Text { text: "❯ apply-theme"; color: root.c.text; font { family: "GoogleSansCode Nerd Font"; pixelSize: 13 } }
            Text { text: "scheme: Cinder"; color: root.c.textDim; font { family: "GoogleSansCode Nerd Font"; pixelSize: 13 } }
        }
        Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: w.active ? root.c.borderActive : root.c.border }
    }
}
