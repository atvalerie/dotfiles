// The Discord popup under its bar widget: DiscordView in a BarPopup.
import QtQuick

BarPopup {
    id: root
    name: "discord"
    panelWidth: 300
    available: DiscordState.online
    DiscordView { width: parent.width; want: root.want }
}
