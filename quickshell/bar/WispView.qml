// Usage view, for the popup under the bar's Claude meters: each account's 5 hours, 7 days and Fable
// windows with the percent used and when each resets. Refresh asks the core to ask
// Claude Code again (it allows that once per 30 s per account).
import QtQuick
import Quickshell
import qs.theme

Item {
    id: root
    property bool want: true               // shown right now (live meters run only then)
    height: childrenRect.height
    readonly property var w: WispState

    function span(ms) {
        const m = Math.max(0, Math.round(ms / 60000));
        if (m < 1) return "now";
        if (m < 60) return m + " min";
        const h = Math.floor(m / 60);
        return h < 24 ? h + " h " + (m % 60) + " min" : Math.floor(h / 24) + " d " + (h % 24) + " h";
    }
    function tint(used) { return used >= 90 ? Theme.c.error : used >= 75 ? Theme.c.warn : Theme.c.accent; }

    Column {
        width: parent.width
        spacing: 12

        Item {
            width: parent.width; height: 18
            PopupText { text: "Claude usage"; size: 13; weight: 600; color: Theme.c.textMute }
        }

        Repeater {
            model: root.w.accounts
            Column {
                id: acc
                required property var modelData
                width: parent.width
                spacing: 6
                Item {
                    width: parent.width; height: 18
                    PopupText { text: acc.modelData.label; weight: 600 }
                    PopupText {
                        anchors.right: parent.right
                        text: acc.modelData.at ? root.span(Date.now() - acc.modelData.at) + " ago" : ""
                        size: 12; color: Theme.c.textMute
                    }
                }
                Repeater {
                    model: acc.modelData.windows.filter(x => x !== null)
                    Column {
                        id: win
                        required property var modelData
                        width: parent.width
                        spacing: 3
                        Item {
                            width: parent.width; height: 16
                            PopupText { text: win.modelData.label; size: 13; color: Theme.c.textDim }
                            PopupText {
                                anchors.right: parent.right
                                size: 13
                                color: root.tint(win.modelData.used)
                                text: Math.round(win.modelData.used) + "%"
                                      + (win.modelData.resetsAt ? "   resets in " + root.span(win.modelData.resetsAt - Date.now()) : "")
                            }
                        }
                        Rectangle {
                            width: parent.width; height: 4
                            color: Theme.c.overlay
                            Rectangle {
                                width: parent.width * Math.max(0, Math.min(1, win.modelData.used / 100))
                                height: parent.height
                                color: root.tint(win.modelData.used)
                            }
                        }
                    }
                }
            }
        }

        Row {
            width: parent.width
            PopupButton {
                fill: true
                glyph: "\u{F0450}"
                label: root.w.refreshing ? "Asking" : "Refresh"
                enabled: !root.w.refreshing
                onClicked: root.w.refresh()
            }
        }
    }
}
