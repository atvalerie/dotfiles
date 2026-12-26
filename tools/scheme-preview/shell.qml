// Scheme preview: renders schemes from ~/dotfiles/theme/schemes side by side
// as a mock desktop: stand-in "shader" backdrop (sky gradient + glows),
// frosted-glass bar and windows, swatches, type.
// Run: quickshell -p ~/dotfiles/tools/scheme-preview/shell.qml
// Schemes/fonts are live-reloaded when their files change.
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root
    readonly property string themeDir: Quickshell.env("HOME") + "/dotfiles/theme"
    property var schemeNames: ["cinder"]

    FileView {
        id: fontsFile
        path: root.themeDir + "/fonts.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }
    readonly property var fonts: JSON.parse(fontsFile.text())

    FloatingWindow {
        title: "scheme-preview"
        implicitWidth: 1500
        implicitHeight: 860
        color: "#000000"

        // PREVIEW_SHOT=/path.png -> save a render of the window after load.
        Timer {
            interval: 1500; running: Quickshell.env("PREVIEW_SHOT") !== ""; repeat: false
            onTriggered: panels.grabToImage(r => r.saveToFile(Quickshell.env("PREVIEW_SHOT")))
        }

        RowLayout {
            id: panels
            anchors.fill: parent
            spacing: 1
            Repeater {
                model: root.schemeNames
                delegate: SchemePanel {
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    file: root.themeDir + "/schemes/" + modelData + ".json"
                    fonts: root.fonts
                }
            }
        }
    }

    // Frosted glass: blurred copy of the backdrop under this item + tint.
    component Glass: Item {
        id: g
        property Item backdrop
        property color tint
        property real alpha: 0.7
        ShaderEffectSource {
            id: src
            anchors.fill: parent
            visible: false
            sourceItem: g.backdrop
            sourceRect: {
                const p = g.backdrop.mapFromItem(g, 0, 0);
                return Qt.rect(p.x, p.y, g.width, g.height);
            }
        }
        MultiEffect {
            anchors.fill: parent
            source: src
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1.0
            blurMax: 48
            saturation: 0.15
        }
        Rectangle { anchors.fill: parent; color: Qt.rgba(g.tint.r, g.tint.g, g.tint.b, g.alpha) }
    }

    component SchemePanel: Item {
        id: panel
        property string file
        property var fonts
        FileView { id: fv; path: panel.file; blockLoading: true; watchChanges: true; onFileChanged: reload() }
        readonly property var s: JSON.parse(fv.text())
        readonly property var c: s.colors
        readonly property var glass: s.glass
        readonly property var sky: s.sky
        readonly property string ui: fonts.ui.family
        readonly property string mono: fonts.mono.family
        clip: true

        // ---- stand-in for the shader background ----
        Item {
            id: backdrop
            anchors.fill: parent
            layer.enabled: true
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: panel.sky.top }
                    GradientStop { position: 1.0; color: panel.sky.bottom }
                }
            }
            Item {
                anchors.fill: parent
                layer.enabled: true
                layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 64 }
                Rectangle { x: parent.width * 0.55; y: 60;  width: 220; height: 220; radius: 110; color: panel.sky.glow1; opacity: 0.55 }
                Rectangle { x: -60;                 y: 250; width: 260; height: 260; radius: 130; color: panel.sky.glow2; opacity: 0.6 }
                Rectangle { x: parent.width * 0.3;  y: 600; width: 200; height: 200; radius: 100; color: panel.sky.glow1; opacity: 0.35 }
                // a few hard shapes so the frost is visible
                Rectangle { x: 30;  y: 90;  width: 120; height: 6; color: panel.c.accent2; opacity: 0.8 }
                Rectangle { x: 300; y: 300; width: 6;   height: 120; color: panel.c.accent; opacity: 0.8 }
            }
        }

        // ---- bar ----
        // Layout: [workspaces with their windows] [focused title]   [clock]   [media] [status] [tray]
        // Glyphs are Nerd Font placeholders; the real bar uses app icons.
        Glass {
            id: bar
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 32
            backdrop: backdrop
            tint: panel.c.bar ?? panel.c.surface
            alpha: panel.glass.bar
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: panel.c.barBorder ?? panel.c.border }

            Row {
                id: wsRow
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                spacing: 0
                Repeater {
                    model: [
                        { id: 1, wins: [0xF269, 0xF1B6], focused: -1 },
                        { id: 2, wins: [0xE795, 0xF0A1E, 0xF07B], focused: 0, active: true },
                        { id: 3, wins: [0xF066F, 0xF04C7], focused: -1 },
                        { id: 5, wins: [], focused: -1 },
                    ]
                    delegate: Rectangle {
                        id: ws
                        required property var modelData
                        readonly property bool active: modelData.active === true
                        height: wsRow.height - 1
                        width: wsInner.width + 20
                        color: active ? (panel.c.titleActive ?? panel.c.overlay) : "transparent"
                        Rectangle { // right separator line
                            anchors { right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: 8; bottomMargin: 8 }
                            width: 1; color: panel.c.barBorder ?? panel.c.border
                            visible: !ws.active
                        }
                        Rectangle { // accent strip under the active workspace
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                            height: 2; color: panel.c.accent; visible: ws.active
                        }
                        Row {
                            id: wsInner
                            anchors.centerIn: parent
                            spacing: 9
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: ws.modelData.id
                                font { family: panel.ui; pixelSize: 14; weight: 600 }
                                color: ws.active ? panel.c.accent : panel.c.textDim
                            }
                            Repeater {
                                model: ws.modelData.wins
                                delegate: Item {
                                    id: win
                                    required property int modelData
                                    required property int index
                                    readonly property bool focused: ws.active && index === ws.modelData.focused
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 18; height: 22
                                    Text {
                                        anchors.centerIn: parent
                                        text: String.fromCodePoint(win.modelData)
                                        font { family: panel.mono; pixelSize: 15 }
                                        color: win.focused ? panel.c.text : (ws.active ? panel.c.textDim : panel.c.textMute)
                                    }
                                    Rectangle { // focused window marker
                                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                                        width: 12; height: 2; color: panel.c.accent2; visible: win.focused
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Text {
                anchors { left: wsRow.right; leftMargin: 14; verticalCenter: parent.verticalCenter }
                text: "~/dotfiles"
                font { family: panel.ui; pixelSize: 13; weight: 500 }
                color: panel.c.text
            }

            Text {
                anchors.centerIn: parent
                text: "15:42"
                font { family: panel.ui; pixelSize: 16; weight: 600 }
                color: panel.c.text
            }

            Row {
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                spacing: 18
                Row { // media
                    spacing: 8
                    anchors.verticalCenter: parent.verticalCenter
                    Text { text: String.fromCodePoint(0xF04C7); color: panel.c.accent; font { family: panel.mono; pixelSize: 14 } anchors.verticalCenter: parent.verticalCenter }
                    Text { text: "Song Title"; color: panel.c.text; font { family: panel.ui; pixelSize: 13; weight: 500 } }
                    Text { text: "Artist"; color: panel.c.textDim; font { family: panel.ui; pixelSize: 13 } }
                }
                Rectangle { width: 1; height: 16; color: panel.c.barBorder ?? panel.c.border; anchors.verticalCenter: parent.verticalCenter }
                Row { // status
                    spacing: 12
                    anchors.verticalCenter: parent.verticalCenter
                    Text { text: String.fromCodePoint(0xF057E) + "  62"; color: panel.c.textDim; font { family: panel.mono; pixelSize: 13 } }
                    Text { text: String.fromCodePoint(0xF0200); color: panel.c.textDim; font { family: panel.mono; pixelSize: 14 } }
                }
                Rectangle { width: 1; height: 16; color: panel.c.barBorder ?? panel.c.border; anchors.verticalCenter: parent.verticalCenter }
                Row { // tray
                    spacing: 10
                    anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: [0xF1B6, 0xF066F, 0xF00AF]
                        Text { required property int modelData; text: String.fromCodePoint(modelData); color: panel.c.textDim; font { family: panel.mono; pixelSize: 14 } }
                    }
                }
            }
        }

        // ---- windows ----
        MockWindow {
            x: 18; y: 58; width: parent.width - 80; height: 210
            active: false; title: "Firefox   Some page"
            p: panel; backdrop: backdrop
        }
        MockWindow {
            x: 56; y: 144; width: parent.width - 80; height: 230
            active: true; title: "kitty   ~/dotfiles"
            p: panel; backdrop: backdrop
        }

        // ---- name + swatches on a glass card ----
        Glass {
            x: 18; y: 392; width: parent.width - 36; height: 450
            backdrop: backdrop
            tint: panel.c.bg
            alpha: panel.glass.popup
            Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: panel.c.border }

            Column {
                x: 14; y: 10; spacing: 2
                Text { text: panel.s.name; color: panel.c.accent; font { family: panel.ui; pixelSize: 30; weight: 600 } }
                Text { text: panel.s.description; color: panel.c.textDim; font { family: panel.ui; pixelSize: 14 } width: panel.width - 64; wrapMode: Text.WordWrap }
            }
            Grid {
                x: 14; y: 96; columns: 4; columnSpacing: 6; rowSpacing: 6
                Repeater {
                    model: Object.keys(panel.c)
                    Column {
                        required property string modelData
                        spacing: 2
                        Rectangle {
                            width: (panel.width - 64 - 18) / 4; height: 28
                            color: panel.c[modelData]
                            border.width: 1; border.color: panel.c.border
                        }
                        Text {
                            text: modelData + "  " + panel.c[modelData]
                            color: panel.c.textDim
                            font { family: panel.mono; pixelSize: 10 }
                        }
                    }
                }
            }
            Column {
                x: 14; y: 370; spacing: 4
                Text { text: "Fredoka   Quick brown fox, 0123456789"; color: panel.c.text; font { family: panel.ui; pixelSize: 16; weight: 500 } }
                Text { text: "mono   fn main() { let x = 42; } // ->  !="; color: panel.c.textDim; font { family: panel.mono; pixelSize: 13 } }
                Row {
                    spacing: 8
                    Rectangle { width: 90; height: 24; color: panel.c.accentDim
                        Text { anchors.centerIn: parent; text: "Message"; color: panel.c.textDim; font { family: panel.ui; pixelSize: 13; weight: 500 } } }
                    Rectangle { width: 90; height: 24; color: panel.c.accent
                        Text { anchors.centerIn: parent; text: "Primary"; color: panel.c.onAccent; font { family: panel.ui; pixelSize: 13; weight: 600 } } }
                }
            }
        }
    }

    component MockWindow: Item {
        id: w
        property bool active
        property string title
        property var p
        property Item backdrop
        readonly property var c: p.c

        Glass {
            anchors.fill: parent
            backdrop: w.backdrop
            tint: w.c.bg
            alpha: w.p.glass.window
        }
        Rectangle { // title bar (hyprbars)
            id: tb
            x: 1; y: 1; width: parent.width - 2; height: 24
            color: w.active ? (w.c.titleActive ?? w.c.overlay) : (w.c.titleInactive ?? w.c.surface)
            opacity: 0.9
        }
        Text {
            anchors { left: tb.left; leftMargin: 10; verticalCenter: tb.verticalCenter }
            text: w.title
            font { family: w.p.ui; pixelSize: 12; weight: 500 }
            color: w.active ? w.c.text : w.c.textMute
        }
        Column {
            x: 12; y: tb.height + 10; spacing: 3
            Text { text: "~/dotfiles  main"; color: w.c.accent; font { family: w.p.mono; pixelSize: 13 } }
            Text { text: "❯ git status"; color: w.c.text; font { family: w.p.mono; pixelSize: 13 } }
            Text { text: "  modified:   hypr/modules/binds.lua"; color: w.c.warn; font { family: w.p.mono; pixelSize: 13 } }
            Text { text: "  new file:   theme/schemes/cinder.json"; color: w.c.success; font { family: w.p.mono; pixelSize: 13 } }
            Text { text: "error: something broke"; color: w.c.error; font { family: w.p.mono; pixelSize: 13 } }
            Text { text: "info: see ~/.cache/log"; color: w.c.info; font { family: w.p.mono; pixelSize: 13 } }
            Text { text: "❯ █"; color: w.c.accent2; font { family: w.p.mono; pixelSize: 13 } }
        }
        Rectangle { // 1px border on top of everything
            anchors.fill: parent
            color: "transparent"
            border.width: 1
            border.color: w.active ? w.c.borderActive : w.c.border
        }
    }
}
