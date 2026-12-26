// VNC view, for the popup under the bar's VNC widget: who's connected and since when, which IPs the
// gate lets in, and two buttons. Disconnect kicks the client but keeps the session (TOTP
// gets you back in). End session closes everything: gate shut, unused passwords burned.
import QtQuick
import Quickshell
import qs.theme

Item {
    id: root
    property bool want: true               // shown right now (live meters run only then)
    height: childrenRect.height
    readonly property var v: VncState

    function since(t) {
        if (!t) return "";
        const m = Math.floor((Date.now() / 1000 - t) / 60);
        return m < 1 ? "just now" : m < 60 ? m + " min" : Math.floor(m / 60) + " h " + (m % 60) + " min";
    }

    Column {
        width: parent.width
        spacing: 10

        Item {
            width: parent.width; height: 18
            PopupText { text: "Remote desktop"; size: 13; weight: 600; color: Theme.c.textMute }
            PopupText { anchors.right: parent.right; text: root.v.state?.size ?? ""; size: 13; color: Theme.c.textMute }
        }

        PopupText {
            visible: !root.v.connected
            text: "Nobody connected"
            color: Theme.c.textDim
        }
        Repeater {
            model: root.v.clients
            Item {
                required property var modelData
                width: parent.width; height: 20
                PopupText { text: modelData.address; weight: 600; color: Theme.c.accent }
                PopupText { anchors.right: parent.right; text: root.since(modelData.since); color: Theme.c.textDim; size: 13 }
            }
        }

        PopupText { text: "Gate"; size: 13; weight: 600; color: Theme.c.textMute }
        PopupText {
            visible: root.v.gate.length === 0
            text: "Closed (LAN only)"
            color: Theme.c.textDim
            size: 13
        }
        Repeater {
            model: root.v.gate
            Item {
                required property var modelData
                width: parent.width; height: 18
                PopupText { text: modelData.ip; size: 13 }
                PopupText { anchors.right: parent.right; text: modelData.minutes + " min left"; size: 13; color: Theme.c.textDim }
            }
        }

        Row {
            width: parent.width
            spacing: 8
            PopupButton {
                fill: true
                glyph: "\u{F0343}"
                label: "Disconnect"
                enabled: root.v.connected
                onClicked: root.v.run("kick")
            }
            PopupButton {
                fill: true
                glyph: "\u{F0425}"
                label: "End session"
                onColor: Theme.c.error
                on: true
                onClicked: { root.v.run("close"); Popup.close(); }
            }
        }
    }
}
