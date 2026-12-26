// The focused window: "App   title", on the monitor it is on. The app is in full
// colour, the title dimmer.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.theme

Item {
    id: root
    required property var screen
    implicitHeight: Style.barHeight

    readonly property var win: Screens.focusedWindow(screen)
    readonly property bool here: win !== null
    // another Linux user's window: a red pill with their name
    readonly property string user: ForeignState.owner(win?.address)
    readonly property string appId: win?.wayland?.appId ?? win?.lastIpcObject?.class ?? ""
    readonly property string app: {
        const e = appId ? DesktopEntries.heuristicLookup(appId) : null;
        return e?.name ?? appId;
    }
    // a trailing title segment that just names the app ("... - Helium")
    function isAppName(seg) {
        const s = seg.trim().toLowerCase();
        const a = app.toLowerCase(), i = appId.toLowerCase();
        return s !== "" && (s === a || s === i || a.startsWith(s + " ") || i.endsWith("." + s));
    }
    // separators in titles become 3 spaces (no dashes or dots in the UI)
    readonly property string titleText: {
        if (!win) return "";
        let t = win.title ?? "";
        for (const sep of [" - ", " — ", " – ", " | ", " · "]) {
            const parts = t.split(sep);
            if (parts.length > 1 && isAppName(parts[parts.length - 1]))
                parts.pop();
            t = parts.join("   ");
        }
        return t;
    }

    Row {
        visible: root.here
        anchors.verticalCenter: parent.verticalCenter
        width: root.width
        Rectangle {
            visible: root.user !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: pillText.implicitWidth + 12
            height: Style.barHeight - 12
            color: Theme.foreign.active
            Label {
                id: pillText
                anchors.centerIn: parent
                text: root.user
                textFormat: Text.PlainText
                color: "#ffffff"
                font.weight: Font.Bold
            }
        }
        Item { visible: root.user !== ""; width: 10; height: 1 }
        Label {
            id: appLabel
            text: root.app ? root.app + "   " : ""
            textFormat: Text.PlainText
            color: Theme.c.text
            width: Math.min(implicitWidth, root.width - (root.user !== "" ? pillText.implicitWidth + 22 : 0))
        }
        Label {
            text: root.titleText === root.app ? "" : root.titleText
            textFormat: Text.PlainText
            color: Theme.c.textDim
            width: Math.max(0, root.width - appLabel.width - (root.user !== "" ? pillText.implicitWidth + 22 : 0))
        }
    }
}
