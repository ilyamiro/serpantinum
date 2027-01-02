pragma Singleton
import QtQuick
import Quickshell
import "../../"

CompositorStateBase {
    id: root

    property var windows: []
    property string focusedOutput: ""
    signal windowsUpdated()

    property string keyboardLayout: ""
    property bool keyboardReady: false
    readonly property string shortKeyboardLayout: keyboardLayout ? keyboardLayout.substring(0, 2).toUpperCase() : "US"

    watching: Compositor.name === "sway" && active

    function focusWorkspace(index) {
        Quickshell.execDetached(["swaymsg", "workspace", "number", String(index + 1)]);
    }

    onCoreState: json => {
        let state = JSON.parse(json);
        let ws = state.workspaces || {};
        root.applyWorkspaces(ws);
        let focused = ws.focusedOutput || "";
        if (root.focusedOutput !== focused) root.focusedOutput = focused;
        if (root.assign("windows", Array.isArray(state.windows) ? state.windows : [])) root.windowsUpdated();
        if (state.keyboard) {
            if (root.keyboardLayout !== state.keyboard.layout) root.keyboardLayout = state.keyboard.layout;
            root.keyboardReady = true;
        }
    }
}
