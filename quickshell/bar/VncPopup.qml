// The vnc popup under its bar widget: VncView in a BarPopup.
import QtQuick

BarPopup {
    id: root
    name: "vnc"
    panelWidth: 300
    available: VncState.active
    VncView { width: parent.width; want: root.want }
}
