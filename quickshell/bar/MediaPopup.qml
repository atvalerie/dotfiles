// The media popup under its bar widget: MediaView in a BarPopup.
import QtQuick

BarPopup {
    id: root
    name: "media"
    panelWidth: 340
    available: MediaState.player !== null
    MediaView { width: parent.width; want: root.want }
}
