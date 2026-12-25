import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    default property alias content: contentArea.data

    property var plugin: null
    property string windowId: ""
    property string layer: "top"
    property bool keyboardFocus: false

    function close() {
        if (plugin) plugin.windows.close(windowId);
    }

    color: "transparent"
    exclusiveZone: 0

    WlrLayershell.namespace: "serpantinum-plugin-" + (plugin ? plugin.id : "")
    WlrLayershell.layer: {
        switch (root.layer) {
        case "background": return WlrLayer.Background;
        case "bottom": return WlrLayer.Bottom;
        case "overlay": return WlrLayer.Overlay;
        default: return WlrLayer.Top;
        }
    }
    WlrLayershell.keyboardFocus: root.keyboardFocus ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Item {
        id: contentArea
        property var plugin: root.plugin
        anchors.fill: parent
    }
}
