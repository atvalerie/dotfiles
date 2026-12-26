// Control center: drops down under the right end of the bar (bar button or Super+A).
// Modules sit on a 4 column grid in 1x1, 2x1, 2x2 and 4xN sizes, packed in order:
//   toggles (Do Not Disturb, mic, night light, privacy), keyboard, screenshot, LED strip
//   (click: its page with colours, scroll: brightness)
//   sound, display
//   live cards while they have something to show: media, Discord call, food, VNC, Claude
// A chevron or a click on a card opens its page (the same view as its bar popup);
// the arrow at the top goes back.
//   qs ipc call controlcenter toggle | open <page> | snapshot <file> [page]
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.theme
import qs.bar
import qs.background
import qs.notifications
import qs.widgets

BarPopup {
    id: root
    name: "control"
    padding: 14
    panelWidth: cols * cell + (cols - 1) * gap + padding * 2

    readonly property int cols: 4
    readonly property int cell: 72
    readonly property int gap: 10
    property string page: ""                          // "" is the grid, else a module's page
    onWantChanged: if (!want) resetPage.restart()
    Connections {
        target: Popup
        function onPageChanged() { if (Popup.page !== "") { root.page = Popup.page; Popup.page = ""; } }
    }
    Timer { id: resetPage; interval: 250; onTriggered: if (!root.want) root.page = "" }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [root.sink, root.source] }

    // ------------------------------------------------------------------ layout
    // id, size in cells, and whether it's there right now
    readonly property var modules: [
        { id: "toggles",    w: 2, h: 2, on: true },
        { id: "keyboard",   w: 1, h: 1, on: true },
        { id: "screenshot", w: 1, h: 1, on: true },
        { id: "light",      w: 2, h: 1, on: true },
        { id: "sound",      w: 4, h: 1, on: true },
        { id: "display",    w: 4, h: 1, on: true },
        { id: "media",      w: 4, h: 1, on: MediaState.hasTrack },
        { id: "discord",    w: 4, h: 1, on: DiscordState.online && DiscordState.voice !== null },
        { id: "food",       w: 4, h: 1, on: FoodState.o !== null },
        { id: "vnc",        w: 4, h: 1, on: VncState.active },
        { id: "wisp",       w: 4, h: WispState.accounts.length > 2 ? 2 : 1, on: WispState.active }
    ]
    // first fit, row by row
    readonly property var placed: {
        const taken = [], out = [];
        const free = (x, y, w, h) => {
            if (x + w > cols) return false;
            for (let j = y; j < y + h; j++) for (let i = x; i < x + w; i++) if (taken[j]?.[i]) return false;
            return true;
        };
        for (const m of modules.filter(m => m.on)) {
            let y = 0, x = 0;
            for (;; y++) { x = [...Array(cols).keys()].find(i => free(i, y, m.w, m.h)); if (x !== undefined) break; }
            for (let j = y; j < y + m.h; j++) { taken[j] = taken[j] ?? []; for (let i = x; i < x + m.w; i++) taken[j][i] = true; }
            out.push(Object.assign({ x: x, y: y }, m));
        }
        return out;
    }
    readonly property int rows: placed.reduce((r, m) => Math.max(r, m.y + m.h), 0)
    function px(n) { return n * cell + (n - 1) * gap; }

    // pages: a title and the bar popup's view
    readonly property var pages: ({
        sound: "Sound", light: "LED Strip", media: "Now Playing", discord: "Discord",
        food: "Food", vnc: "Remote Desktop", wisp: "Claude"
    })

    Item {
        width: parent.width
        // the window follows this height: it snaps (resizing a layer surface every
        // frame of an animation is what made the pages crawl), the content fades
        height: root.page === "" ? grid.height : detail.height
        clip: true

        // ---------------------------------------------------------------- grid
        Item {
            id: grid
            width: parent.width
            height: root.px(root.rows)
            // pages cross-fade in place, with a slight zoom like going into a folder
            visible: opacity > 0
            opacity: root.page === "" ? 1 : 0
            scale: root.page === "" ? 1 : 0.97
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            Repeater {
                model: root.placed
                Loader {
                    required property var modelData
                    x: modelData.x * (root.cell + root.gap)
                    y: modelData.y * (root.cell + root.gap)
                    width: root.px(modelData.w)
                    height: root.px(modelData.h)
                    sourceComponent: ({
                        toggles: togglesC, keyboard: keyboardC, screenshot: screenshotC, light: lightC,
                        sound: soundC, display: displayC, media: mediaC, discord: discordC,
                        food: foodC, vnc: vncC, wisp: wispC
                    })[modelData.id]
                }
            }
        }

        // ---------------------------------------------------------------- page
        Column {
            id: detail
            width: parent.width
            visible: opacity > 0
            opacity: root.page === "" ? 0 : 1
            scale: root.page === "" ? 1.03 : 1
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            spacing: 12

            Item {
                width: parent.width; height: 26
                Row {
                    spacing: 8
                    anchors.verticalCenter: parent.verticalCenter
                    InkGlyph { text: "\u{F0141}"; color: back.containsMouse ? Theme.c.text : Theme.c.textDim
                               anchors.verticalCenter: parent.verticalCenter }
                    PopupText { text: root.pages[root.page] ?? ""; size: 15; weight: 600
                                anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea {
                    id: back
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.page = ""
                }
            }
            Loader {
                id: view
                width: parent.width
                height: item?.height ?? 0
                active: root.page !== ""
                sourceComponent: ({
                    sound: volumeV, light: lightV, media: mediaV, discord: discordV,
                    food: foodV, vnc: vncV, wisp: wispV
                })[root.page] ?? null
            }
        }
    }

    Component { id: volumeV; VolumeView { want: root.want } }
    Component { id: lightV; LightWidget { size: "m"; height: 112 } }
    Component { id: mediaV; MediaView { want: root.want } }
    Component { id: discordV; DiscordView { want: root.want } }
    Component { id: foodV; FoodView { want: root.want } }
    Component { id: vncV; VncView { want: root.want } }
    Component { id: wispV; WispView { want: root.want } }

    // ------------------------------------------------------------------ modules
    Component {
        id: togglesC
        Tile {
            clickable: false
            Column {
                anchors { fill: parent; margins: 10 }
                spacing: (height - 4 * 30) / 3
                Toggle {
                    glyph: NotifStore.dnd ? "\u{F009B}" : "\u{F009A}"
                    label: "Do Not Disturb"
                    on: NotifStore.dnd
                    onClicked: NotifStore.setDnd(!NotifStore.dnd)
                }
                Toggle {
                    readonly property bool muted: root.source?.audio?.muted ?? false
                    glyph: muted ? "\u{F036D}" : "\u{F036C}"
                    label: muted ? "Mic muted" : "Mic"
                    on: muted
                    onColor: Theme.c.error
                    onClicked: if (root.source?.audio) root.source.audio.muted = !muted
                }
                Toggle {
                    glyph: "\u{F0594}"
                    label: "Night Light"
                    on: NightState.enabled
                    onClicked: NightState.enabled = !NightState.enabled
                }
                Toggle {
                    readonly property var others: Privacy.reasons.filter(r => r !== "manual")
                    glyph: Privacy.active ? "\u{F0209}" : "\u{F0208}"
                    label: others.length ? "Private (" + others.join(", ") + ")" : "Private"
                    on: Privacy.active
                    onClicked: {
                        privacy.command = [Quickshell.env("HOME") + "/dotfiles/bin/privacy",
                                           Privacy.reasons.includes("manual") ? "off" : "on", "manual"];
                        privacy.running = true;
                    }
                }
            }
        }
    }
    Process { id: privacy }

    Component {
        id: keyboardC
        Tile {
            onClicked: KeyboardState.next()
            Column {
                anchors.centerIn: parent
                spacing: 4
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: KeyboardState.flag || KeyboardState.short
                    font { family: "Twemoji"; pixelSize: 22 }
                    color: Theme.c.text
                }
                Detail { anchors.horizontalCenter: parent.horizontalCenter; text: KeyboardState.long }
            }
        }
    }

    Component {
        id: screenshotC
        Tile {
            onClicked: { Popup.close(); shot.start(); }
            Column {
                anchors.centerIn: parent
                spacing: 6
                InkGlyph { anchors.horizontalCenter: parent.horizontalCenter; text: "\u{F0100}"; size: 20 }
                Detail { anchors.horizontalCenter: parent.horizontalCenter; text: "Screenshot" }
            }
        }
    }
    Timer {                                           // once the panel has faded out
        id: shot
        interval: 300
        onTriggered: shotCmd.running = true
    }
    Process { id: shotCmd; command: [Quickshell.env("HOME") + "/dotfiles/bin/screenshot"] }

    Component {
        id: lightC
        Tile {
            readonly property var l: LightState
            onClicked: root.page = "light"
            onWheel: up => l.setBright(Math.max(1, Math.min(100, l.bright + (up ? 5 : -5))))
            Square {
                id: sw
                anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                fill: l.power ? l.shown : "transparent"
                glyph: l.power ? "\u{F06E8}" : "\u{F06E9}"
                ink: l.power ? Qt.rgba(0, 0, 0, 0.55) : Theme.c.textDim
                border.width: l.power ? 0 : 1
            }
            Column {
                anchors { left: sw.right; leftMargin: 10; right: chev.left; verticalCenter: parent.verticalCenter }
                Head { width: parent.width; text: "LED Strip" }
                Detail { width: parent.width; text: !l.st ? "Looking" : l.power ? l.bright + "%" : "Off" }
            }
            InkGlyph { id: chev; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                       text: "\u{F0142}"; size: 14; color: Theme.c.textDim }
        }
    }

    Component {
        id: soundC
        SliderTile {
            onOpenPage: p => root.page = p
            readonly property bool muted: root.sink?.audio?.muted ?? false
            title: "Sound"
            sub: root.sink?.nickname || root.sink?.description || ""
            value: muted ? "muted" : Math.round((root.sink?.audio?.volume ?? 0) * 100) + "%"
            page: "sound"
            glyph: muted ? "\u{F0581}" : "\u{F057E}"
            glyphColor: muted ? Theme.c.error : Theme.c.textDim
            level: root.sink?.audio?.volume ?? 0
            dim: muted
            onGlyphClicked: if (root.sink?.audio) root.sink.audio.muted = !muted
            onMoved: v => { if (root.sink?.audio) root.sink.audio.volume = v; }
        }
    }

    Component {
        id: displayC
        SliderTile {
            title: "Brightness"
            value: BrightnessState.shown + "%"
            glyph: "\u{F00DF}"
            level: BrightnessState.shown / 100
            onMoved: v => BrightnessState.set(v * 100)
        }
    }

    Component {
        id: mediaC
        Tile {
            readonly property var p: MediaState.player
            onClicked: root.page = "media"
            Rectangle {
                id: art
                x: 10; anchors.verticalCenter: parent.verticalCenter
                width: 52; height: 52
                color: Theme.c.overlay
                Image {
                    anchors.fill: parent
                    source: p?.trackArtUrl ?? ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize { width: 104; height: 104 }
                }
            }
            Column {
                anchors { left: art.right; leftMargin: 10; right: ctl.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                Head { width: parent.width; text: p?.trackTitle ?? "" }
                Detail { width: parent.width; text: p?.trackArtist ?? "" }
            }
            Row {
                id: ctl
                anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                Icon { glyph: "\u{F04AE}"; enabled: p?.canGoPrevious ?? false; onClicked: p.previous() }
                Icon { glyph: p?.isPlaying ? "\u{F03E4}" : "\u{F040A}"; onClicked: p.togglePlaying() }
                Icon { glyph: "\u{F04AD}"; enabled: p?.canGoNext ?? false; onClicked: p.next() }
            }
        }
    }

    Component {
        id: discordC
        DiscordCard { onClicked: root.page = "discord" }
    }

    Component {
        id: foodC
        FoodCard { onClicked: root.page = "food" }
    }

    Component {
        id: vncC
        VncCard { onClicked: root.page = "vnc" }
    }

    Component {
        id: wispC
        Tile {
            // a row per account: its name, then the three windows as meters
            onClicked: root.page = "wisp"
            function tint(used) { return used >= 90 ? Theme.c.error : used >= 75 ? Theme.c.warn : Theme.c.accent; }
            readonly property int nameW: 74
            Column {
                anchors { left: parent.left; right: parent.right; margins: 10; verticalCenter: parent.verticalCenter }
                spacing: 4
                Row {                                     // window names over the meters
                    width: parent.width
                    Head { width: nameW; text: "Claude" }
                    Repeater {
                        model: WispState.shown
                        Item {
                            required property var modelData
                            width: (parent.width - nameW) / 3; height: 16
                            Detail { anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.label }
                        }
                    }
                }
                Repeater {
                    model: WispState.accounts
                    Row {
                        required property var modelData
                        width: parent.width; height: 16
                        Detail { width: nameW; text: modelData.label; anchors.verticalCenter: parent.verticalCenter }
                        Repeater {
                            model: modelData.windows
                            Item {
                                required property var modelData
                                readonly property real used: modelData?.used ?? 0
                                width: (parent.width - nameW) / 3; height: 16
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 42; height: 3
                                    color: Theme.c.overlay
                                    Rectangle {
                                        width: parent.width * Math.max(0, Math.min(1, parent.parent.used / 100))
                                        height: parent.height
                                        color: tint(parent.parent.used)
                                    }
                                }
                                Detail { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                      text: parent.modelData ? Math.round(parent.used) + "%" : "" }
                            }
                        }
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------------ ipc
    function focusedScreen() {
        const n = Hyprland.focusedMonitor?.name;
        return Quickshell.screens.find(s => s.name === n) ?? Quickshell.screens[0];
    }
    GlobalShortcut {                                  // Super+A (hypr binds.lua: global)
        name: "controlcenter"
        description: "Open or close the control center"
        onPressed: Popup.toggle("control", root.focusedScreen(), -1)
    }
    IpcHandler {
        target: "controlcenter"
        function toggle(): void { Popup.toggle("control", root.focusedScreen(), -1); }
        function open(page: string): void {
            if (Popup.open !== "control") Popup.toggle("control", root.focusedScreen(), -1);
            root.page = root.pages[page] ? page : "";
        }
        // render to a PNG (optionally on a page), like `qs ipc call popups snapshot`
        function snapshot(file: string, page: string): void {
            Popup.close(); Popup.closedAt = 0;
            Popup.shot = file;
            Popup.toggle("control", Quickshell.screens[0], -1);
            root.page = root.pages[page] ? page : "";
        }
    }
}
