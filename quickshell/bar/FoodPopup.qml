// The food popup under its bar widget: FoodView in a BarPopup.
import QtQuick

BarPopup {
    id: root
    name: "food"
    panelWidth: 300
    available: FoodState.o !== null
    FoodView { width: parent.width; want: root.want }
}
