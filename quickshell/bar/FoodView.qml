// Food view, for the popup under the bar's food widget (FoodState, bin/pyszne): where the order is,
// when it lands, and the courier's distance when they share it.
import QtQuick
import Quickshell
import qs.theme

Item {
    id: root
    property bool want: true               // shown right now (live meters run only then)
    height: childrenRect.height
    readonly property var o: FoodState.o

    Column {
        width: parent.width
        spacing: 10

        Row {
            width: parent.width
            spacing: 10
            Image {
                width: 32; height: 32
                source: root.o?.thumbnail ?? ""
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(64, 64)
                asynchronous: true
            }
            PopupText {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 42
                text: root.o?.restaurant ?? ""
                weight: 600
                elide: Text.ElideRight
            }
        }

        Item {
            width: parent.width; height: 24
            PopupText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.o?.label ?? ""
                size: 17; weight: 600
                color: root.o?.delayed ? Theme.c.warn : Theme.c.accent
            }
            PopupText {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: root.o?.window ?? ""
                size: 17; weight: 600
            }
        }

        Row {
            visible: (root.o?.steps ?? 0) > 0
            spacing: 4
            Repeater {
                model: root.o?.steps ?? 0
                Rectangle {
                    required property int index
                    width: (root.width - 4 * ((root.o?.steps ?? 1) - 1)) / (root.o?.steps ?? 1); height: 3
                    color: index < (root.o?.step ?? 0) ? Theme.c.accent : Theme.c.border
                }
            }
        }

        PopupText {                                   // only when there is a courier to follow
            visible: FoodState.courier?.meters != null
            text: "Courier " + FoodState.far(FoodState.courier?.meters) + " away"
            size: 13; weight: 600; color: Theme.c.accent
        }
    }

}
