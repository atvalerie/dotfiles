// One notification popup. Left click: run its default action (if any) and dismiss;
// right click: dismiss. Hover pauses the timeout (the thin line at the bottom).
// The newest card with actions gets hotkeys (Super+Alt+1-4, R to reply, X to
// dismiss, see Notifications.qml), shown as small key chips on its buttons.
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets
import qs.theme
import qs.bar

Item {
    id: card
    property var notification: null
    readonly property var n: notification
    signal expired()
    signal replyRequested()
    signal replyFinished()
    property bool hotkeys: false                      // this card answers the Super+Alt keys
    property bool replying: false
    property bool held: false                         // the stack is hovered: every timer waits

    readonly property bool critical: n?.urgency === NotificationUrgency.Critical
    readonly property var actions: (n?.actions ?? []).filter(a => a.identifier !== "default")
    readonly property var defaultAction: (n?.actions ?? []).find(a => a.identifier === "default") ?? null
    // spec says milliseconds; some senders/libraries hand over seconds
    readonly property int duration: {
        if (!n || critical) return 0;
        const t = n.expireTimeout;
        if (t > 0) return t < 100 ? t * 1000 : t;
        return n.urgency === NotificationUrgency.Low ? 4000 : 6500;
    }
    readonly property date arrived: new Date()
    property real remaining: 1

    implicitHeight: body.implicitHeight + 28
    height: implicitHeight

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Theme.c.surface, Theme.glass.popup ?? 0.8)
        border.width: 1
        border.color: card.critical ? Theme.c.error : mouse.containsMouse ? Theme.c.borderActive : Theme.c.border
    }
    Rectangle {                                       // critical: a red edge
        visible: card.critical
        width: 2; height: parent.height
        color: Theme.c.error
    }

    Row {
        id: body
        x: 14; y: 14
        width: parent.width - 28
        spacing: 12

        Item {                                        // image (album art, avatar) or app icon
            id: pic
            width: 40; height: 40
            // a real picture (album art, avatar) stays in colour; theme icons get tinted
            readonly property string picture: {
                if (Privacy.active) return "";              // screenshots, avatars: private
                const i = card.n?.image ?? "";
                return i.startsWith("image://icon/") ? "" : i;
            }
            readonly property string iconSrc: {
                const im = card.n?.image ?? "";
                if (im.startsWith("image://icon/")) return im;
                const icon = card.n?.appIcon ?? "";
                const isPath = icon.startsWith("/") || icon.startsWith("file:");
                // prefer the app's themed icon; then a file it sent; then a named icon
                const entry = DesktopEntries.heuristicLookup(card.n?.desktopEntry || card.n?.appName || "")?.icon || "";
                const themed = entry ? Quickshell.iconPath(entry, true) : "";
                if (themed && (isPath || !icon)) return themed;
                if (isPath) return icon.startsWith("/") ? "file://" + icon : icon;
                return icon ? Quickshell.iconPath(icon, true) : themed;
            }
            Image {
                id: img
                anchors.fill: parent
                visible: pic.picture !== ""
                source: pic.picture
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(80, 80)
                asynchronous: true
            }
            TintedIcon {
                visible: !img.visible && pic.iconSrc !== ""
                anchors.centerIn: parent
                width: 28; height: 28
                source: pic.iconSrc
            }
            Glyph {
                visible: !img.visible && pic.iconSrc === ""
                anchors.centerIn: parent
                text: "󰂚"
                font.pointSize: 18
                color: Theme.c.textMute
            }
        }

        Column {
            width: body.width - pic.width - body.spacing
            spacing: 3

            Item {                                    // app   time
                width: parent.width; height: appLabel.implicitHeight
                Text {
                    id: appLabel
                    width: parent.width - when.width - 8
                    text: card.n?.appName || "Notification"
                    color: Theme.c.textMute
                    font { family: Style.font; pixelSize: 12; weight: 500 }
                    elide: Text.ElideRight
                }
                Text {
                    id: when
                    anchors.right: parent.right
                    text: ago.text
                    color: Theme.c.textMute
                    font { family: Style.font; pixelSize: 12; weight: 500 }
                }
            }
            Text {
                width: parent.width
                text: card.n?.summary ?? ""
                color: Theme.c.text
                font { family: Style.font; pixelSize: 15; weight: 600 }
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            Text {
                width: parent.width
                visible: text !== ""
                // privacy mode (VNC, streaming): say there is a message, not what it says
                readonly property bool hidden: Privacy.active && (card.n?.body ?? "") !== ""
                text: hidden ? "Message hidden" : (card.n?.body ?? "")
                color: hidden ? Theme.c.textMute : Theme.c.textDim
                font.italic: hidden
                font { family: Style.font; pixelSize: 13; weight: 500 }
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight
                // plain text keeps its spacing; markup only when there is some
                textFormat: /<[a-zA-Z\/][^>]*>|&(#x?[0-9a-f]+|[a-z]+);/i.test(text) ? Text.StyledText : Text.PlainText
                linkColor: Theme.c.accent
                onLinkActivated: l => Qt.openUrlExternally(l)
            }
            Item { width: 1; height: card.actions.length || card.n?.hasInlineReply ? 6 : 0 }
            Flow {                                    // action buttons
                width: parent.width
                spacing: 8
                visible: (card.actions.length > 0 || card.n?.hasInlineReply) && !card.replying
                Repeater {
                    model: card.actions
                    Rectangle {
                        required property var modelData
                        required property int index
                        width: row.implicitWidth + 20; height: 26
                        color: am.containsMouse ? Theme.c.overlay : "transparent"
                        border.width: 1
                        border.color: am.containsMouse ? Theme.c.accent : Theme.c.border
                        Row {
                            id: row
                            anchors.centerIn: parent
                            spacing: 6
                            KeyChip { key: String(index + 1); visible: card.hotkeys && index < 4 }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.text
                                color: Theme.c.text
                                font { family: Style.font; pixelSize: 12; weight: 600 }
                            }
                        }
                        MouseArea {
                            id: am
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: card.run(index)
                        }
                    }
                }
                Rectangle {                           // inline reply (the app asked for one)
                    visible: card.n?.hasInlineReply ?? false
                    width: replyRow.implicitWidth + 20; height: 26
                    color: rm.containsMouse ? Theme.c.overlay : "transparent"
                    border.width: 1
                    border.color: rm.containsMouse ? Theme.c.accent : Theme.c.border
                    Row {
                        id: replyRow
                        anchors.centerIn: parent
                        spacing: 6
                        KeyChip { key: "R"; visible: card.hotkeys }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Type a reply"
                            color: Theme.c.text
                            font { family: Style.font; pixelSize: 12; weight: 600 }
                        }
                    }
                    MouseArea {
                        id: rm
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: card.replyRequested()
                    }
                }
            }
            Rectangle {                               // the reply being typed
                visible: card.replying
                width: parent.width; height: 30
                color: Theme.c.overlay
                border.width: 1
                border.color: Theme.c.accent
                TextInput {
                    id: replyInput
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.c.text
                    selectionColor: Theme.c.accent
                    font { family: Style.font; pixelSize: 13; weight: 500 }
                    clip: true
                    Keys.onReturnPressed: card.sendReply()
                    Keys.onEnterPressed: card.sendReply()
                    Keys.onEscapePressed: { text = ""; card.replyFinished(); }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: replyInput.text === ""
                        text: (card.n?.inlineReplyPlaceholder || "Reply") + "   Enter sends, Esc cancels"
                        color: Theme.c.textMute
                        font: replyInput.font
                    }
                }
            }
            Text {                                    // where the chips come from
                visible: card.hotkeys && !card.replying
                width: parent.width
                horizontalAlignment: Text.AlignRight
                text: "Super + Alt + key, X dismisses"
                color: Theme.c.textMute
                font { family: Style.font; pixelSize: 11; weight: 500 }
            }
        }
    }

    Rectangle {                                       // time left
        visible: card.duration > 0
        anchors.bottom: parent.bottom
        x: 1; height: 2
        width: (parent.width - 2) * card.remaining
        color: Theme.c.accent
        opacity: 0.7
    }
    NumberAnimation {
        target: card; property: "remaining"
        from: 1; to: 0
        duration: card.duration
        running: card.duration > 0 && card.n !== null
        paused: running && (mouse.containsMouse || card.replying || card.held)
        onFinished: card.timeout()
    }
    onReplyingChanged: if (replying) replyInput.forceActiveFocus()
    function run(i) {                                 // the i-th action button
        const a = actions[i];
        if (!a) return false;
        a.invoke();
        if (!n?.resident) n?.dismiss();
        else expired();                               // resident: off screen, still in history
        return true;
    }
    function sendReply() {
        const t = replyInput.text.trim();
        replyInput.text = "";
        if (t) n?.sendInlineReply(t);
        replyFinished();
        if (t) expired();
    }

    function timeout() {
        if (n?.transient) n.expire();
        else expired();
    }

    Timer {                                           // "now", "2m", ...
        id: ago
        property string text: "now"
        interval: 30000; repeat: true; running: true
        onTriggered: {
            const m = Math.floor((Date.now() - card.arrived.getTime()) / 60000);
            text = m < 1 ? "now" : m < 60 ? m + "m" : Math.floor(m / 60) + "h";
        }
    }

    MouseArea {
        id: mouse
        z: -1
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => {
            if (m.button === Qt.LeftButton && card.defaultAction) card.defaultAction.invoke();
            card.n?.dismiss();
        }
    }
}
