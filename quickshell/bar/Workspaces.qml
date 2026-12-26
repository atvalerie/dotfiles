// This monitor's workspaces, each with its windows as tinted icons.
// Click a number to go to the workspace, an icon to focus that window.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.theme

Row {
    id: root
    required property var screen
    spacing: 0

    readonly property var workspaces: Hyprland.workspaces.values
        .filter(w => w.id > 0 && w.monitor?.name === screen.name)
        .sort((a, b) => a.id - b.id)

    Repeater {
        model: root.workspaces

        Rectangle {
            id: ws
            required property var modelData
            readonly property bool current: modelData.active
            readonly property bool focusedWs: modelData.focused
            height: Style.barHeight - 1
            width: inner.implicitWidth + Style.pad * 2
            color: current ? Qt.alpha(Theme.c.accentDim, 0.9) : "transparent"

            Rectangle {                              // marks the focused workspace
                visible: ws.focusedWs
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: 2
                color: Theme.c.accent
            }

            Row {
                id: inner
                anchors.centerIn: parent
                spacing: 8

                Label {
                    // VNC workspaces are 11-20 but answer to SUPER+1..0 (hypr/modules/vnc.lua)
                    text: root.screen.name.startsWith("HEADLESS-") && ws.modelData.id > 10 ? ws.modelData.id - 10 : ws.modelData.id
                    color: ws.current ? Theme.c.text : Theme.c.textMute
                    height: Style.barHeight - 1
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Hyprland.dispatch(`hl.dsp.focus({ workspace = ${ws.modelData.id} })`)
                    }
                }

                Repeater {
                    model: ws.modelData.toplevels.values

                    AppIcon {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        appId: modelData.wayland?.appId ?? modelData.lastIpcObject?.class ?? ""
                        tint: ForeignState.owner(modelData.address) !== ""
                            ? (modelData.activated ? Theme.foreign.active : Theme.foreign.inactive)
                            : modelData.activated ? Theme.c.accent2
                            : ws.current ? Theme.c.textDim : Theme.c.textMute
                        opacity: modelData.activated || ws.current ? 1 : 0.8

                        Rectangle {                  // underline on the focused window
                            visible: parent.modelData.activated
                            anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: 3 }
                            width: parent.width; height: 2
                            color: Theme.c.accent
                        }
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -3
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Hyprland.dispatch(
                                `hl.dsp.focus({ window = "address:0x${parent.modelData.address}" })`)
                        }
                    }
                }
            }
        }
    }
}
