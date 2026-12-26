// One monitor's lock screen: the desktop's flowing sky, a clock, the password
// squares. On the main monitor, below them, what came in while you were away.
// Typing goes to whichever monitor has the keyboard; the password is shared.
import QtQuick
import Quickshell
import qs.theme
import qs.bar
import qs.background

Item {
    id: view
    required property var lock
    required property var screen
    property bool main: false

    // ---------------------------------------------------------------- sky
    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../background/shaders/flow.frag.qsb")
        // wall-clock time, so every monitor's sky lines up
        property real time: 0
        property real calib: 0
        property real fade: 1
        property vector2d originMm: Calibration.origin(view.screen)
        property vector2d sizeMm: Calibration.sizeMm(view.screen)
        property vector2d canvasMm: Calibration.canvas
        property real scaleMm: Sky.config.waveScaleMm ?? 160
        property real energy: 0
        property color c0: Sky.c0
        property color c1: Sky.c1
        property color c2: Sky.c2
        property color c3: Sky.c3
        property color accent: Theme.c.accent
        Timer {
            interval: 33; repeat: true; running: view.visible
            triggeredOnStart: true
            onTriggered: parent.time = (Date.now() / 1000) % 100000
        }
    }
    Rectangle { anchors.fill: parent; color: "black"; opacity: 0.28 }

    // fade in
    opacity: 0
    Component.onCompleted: opacity = 1
    Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

    component T: Text {
        property int size: 14
        property int weight: 500
        font.family: Style.font
        font.pixelSize: size
        font.weight: weight
        color: Theme.c.text
    }
    // notification bodies may carry markup and entities (&#39; for an apostrophe):
    // drop the tags and decode the entities so the lock screen shows plain text
    function plain(s) {
        return String(s ?? "").replace(/<[^>]*>/g, "")
            .replace(/&#x([0-9a-f]+);/gi, (m, h) => String.fromCodePoint(parseInt(h, 16)))
            .replace(/&#(\d+);/g, (m, d) => String.fromCodePoint(parseInt(d, 10)))
            .replace(/&(apos|quot|lt|gt|nbsp|amp);/g, (m, n) =>
                ({ apos: "'", quot: '"', lt: "<", gt: ">", nbsp: " ", amp: "&" })[n]);
    }
    component G: Text {
        font.family: Style.mono
        font.pixelSize: 16
        color: Theme.c.textDim
    }

    // ---------------------------------------------------------------- keys
    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => {
            const L = view.lock;
            L.keyed();
            if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) L.submit();
            else if (L.checking) { /* wait */ }
            else if (e.key === Qt.Key_Escape) { L.password = ""; L.error = ""; }
            else if (e.key === Qt.Key_Backspace) {
                L.password = (e.modifiers & Qt.ControlModifier) ? "" : L.password.slice(0, -1);
            }
            else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_U) L.password = "";
            else if (e.text.length > 0 && e.text.charCodeAt(0) >= 32 && !(e.modifiers & Qt.ControlModifier)) {
                L.password += e.text;
                L.error = "";
            }
            e.accepted = true;
        }
    }
    MouseArea { anchors.fill: parent; onPressed: keys.forceActiveFocus() }

    // ---------------------------------------------------------------- clock
    SystemClock { id: clock; precision: SystemClock.Minutes }

    Column {
        id: centre
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * (view.main ? 0.24 : 0.34))
        spacing: 0

        T {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "HH:mm")
            size: 132; weight: 600
            style: Text.Normal
        }
        T {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
            size: 21; color: Qt.alpha(Theme.c.text, 0.78)
        }
        Item { width: 1; height: 40 }

        // ------------------------------------------------------------ password
        Rectangle {
            id: box
            anchors.horizontalCenter: parent.horizontalCenter
            width: 360; height: 50
            color: Qt.alpha(Theme.c.surface, Theme.glass.popup ?? 0.72)
            border.width: 1
            border.color: view.lock.error !== "" ? Theme.c.error
                        : keys.activeFocus ? Theme.c.accent : Theme.c.barBorder

            G {
                id: lockGlyph
                anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                text: view.lock.checking ? "\u{F051F}" : "\u{F033E}"
                color: keys.activeFocus ? Theme.c.accent : Theme.c.textMute
                font.pixelSize: 18
            }
            // one square per character
            Row {
                anchors { left: lockGlyph.right; leftMargin: 14; verticalCenter: parent.verticalCenter }
                spacing: 6
                visible: view.lock.password.length > 0
                Repeater {
                    model: Math.min(view.lock.password.length, 26)
                    Rectangle {
                        width: 9; height: 9
                        color: view.lock.checking ? Theme.c.textMute : Theme.c.accent2
                    }
                }
            }
            T {
                anchors { left: lockGlyph.right; leftMargin: 14; verticalCenter: parent.verticalCenter }
                visible: view.lock.password.length === 0
                text: "Password"
                color: Theme.c.textMute
            }
            T {
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                visible: view.lock.caps
                text: "Caps Lock"
                size: 12
                color: Theme.c.warn
            }

            // shake on a wrong password
            transform: Translate { id: shakeT }
            SequentialAnimation {
                id: shake
                NumberAnimation { target: shakeT; property: "x"; to: -10; duration: 45 }
                NumberAnimation { target: shakeT; property: "x"; to: 9; duration: 70 }
                NumberAnimation { target: shakeT; property: "x"; to: -6; duration: 60 }
                NumberAnimation { target: shakeT; property: "x"; to: 0; duration: 50 }
            }
            Connections {
                target: view.lock
                function onFailsChanged() { if (view.lock.fails > 0) shake.restart(); }
            }
        }
        Item { width: 1; height: 10 }
        T {
            anchors.horizontalCenter: parent.horizontalCenter
            height: 18
            size: 13
            text: view.lock.error !== "" ? view.lock.error
                : view.lock.checking ? "Checking"
                : view.lock.hint !== undefined ? view.lock.hint
                : "Locked " + Qt.formatDateTime(view.lock.lockedAt, "HH:mm")
            color: view.lock.error !== "" ? Theme.c.error : Qt.alpha(Theme.c.text, 0.56)
        }
    }

    // ---------------------------------------------------------------- while you were away
    Column {
        id: away
        visible: view.main && (dms.count > 0 || notifs.count > 0 || MediaState.hasTrack)
        anchors { horizontalCenter: parent.horizontalCenter; top: centre.bottom; topMargin: 44 }
        width: 420
        spacing: 10

        // what's playing, with controls
        Rectangle {
            visible: MediaState.hasTrack
            width: parent.width; height: 58
            color: Qt.alpha(Theme.c.surface, Theme.glass.popup ?? 0.72)
            border.width: 1; border.color: Theme.c.barBorder
            Rectangle {
                id: art
                x: 10; anchors.verticalCenter: parent.verticalCenter
                width: 38; height: 38
                color: Theme.c.overlay
                Image {
                    anchors.fill: parent
                    source: MediaState.player?.trackArtUrl ?? ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }
            Column {
                anchors { left: art.right; leftMargin: 12; right: ctl.left; rightMargin: 10
                          verticalCenter: parent.verticalCenter }
                T { width: parent.width; elide: Text.ElideRight; text: MediaState.player?.trackTitle ?? "" }
                T { width: parent.width; elide: Text.ElideRight; size: 12; color: Theme.c.textMute
                    text: MediaState.player?.trackArtist ?? "" }
            }
            Row {
                id: ctl
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                spacing: 2
                Repeater {
                    model: [
                        { g: "\u{F04AE}", f: () => MediaState.player?.previous() },
                        { g: MediaState.player?.isPlaying ? "\u{F03E4}" : "\u{F040A}", f: () => MediaState.player?.togglePlaying() },
                        { g: "\u{F04AD}", f: () => MediaState.player?.next() }
                    ]
                    Rectangle {
                        required property var modelData
                        width: 32; height: 32
                        color: btn.containsMouse ? Qt.alpha(Theme.c.text, 0.08) : "transparent"
                        G { anchors.centerIn: parent; text: modelData.g; font.pixelSize: 18
                            color: btn.containsMouse ? Theme.c.accent : Theme.c.textDim }
                        MouseArea { id: btn; anchors.fill: parent; hoverEnabled: true
                                    onClicked: parent.modelData.f() }
                    }
                }
            }
        }

        // unread DMs, then new notifications, stacked
        Column {
            width: parent.width
            spacing: 10
            visible: dms.count > 0 || notifs.count > 0

            Rectangle {
                visible: dms.count > 0
                width: parent.width
                height: dmCol.height + 24
                color: Qt.alpha(Theme.c.surface, Theme.glass.popup ?? 0.72)
                border.width: 1; border.color: Theme.c.barBorder
                Column {
                    id: dmCol
                    x: 12; y: 12; width: parent.width - 24
                    spacing: 6
                    T { text: "Unread Messages"; size: 13; weight: 600; color: Theme.c.accent }
                    Repeater {
                        id: dms
                        model: DiscordState.dms.slice(0, 5)
                        Item {
                            required property var modelData
                            width: dmCol.width; height: 24
                            Rectangle {
                                id: av
                                width: 24; height: 24
                                color: Theme.c.overlay
                                Image { anchors.fill: parent; source: modelData.avatar
                                        fillMode: Image.PreserveAspectCrop; asynchronous: true }
                            }
                            T { anchors { left: av.right; leftMargin: 9; right: n.left; rightMargin: 6
                                          verticalCenter: parent.verticalCenter }
                                elide: Text.ElideRight; text: modelData.name; size: 13 }
                            T { id: n; anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                text: String(modelData.count); size: 13; color: Theme.c.accent }
                        }
                    }
                }
            }
            Rectangle {
                visible: notifs.count > 0
                width: parent.width
                height: nCol.height + 24
                color: Qt.alpha(Theme.c.surface, Theme.glass.popup ?? 0.72)
                border.width: 1; border.color: Theme.c.barBorder
                Column {
                    id: nCol
                    x: 12; y: 12; width: parent.width - 24
                    spacing: 9
                    T { text: "Notifications"; size: 13; weight: 600; color: Theme.c.accent }
                    Repeater {
                        id: notifs
                        model: view.lock.newNotifs.slice(0, 5)
                        Column {
                            required property var modelData
                            width: nCol.width
                            spacing: 1
                            T { width: parent.width; elide: Text.ElideRight; size: 13; text: view.plain(modelData.summary) }
                            T { width: parent.width; visible: modelData.body !== ""
                                wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                                textFormat: Text.PlainText
                                size: 12; color: Theme.c.textDim
                                text: Privacy.active ? "Message hidden" : view.plain(modelData.body) }
                            T { width: parent.width; elide: Text.ElideRight; size: 11; color: Theme.c.textMute
                                text: modelData.app }
                        }
                    }
                }
            }
        }
    }
}
