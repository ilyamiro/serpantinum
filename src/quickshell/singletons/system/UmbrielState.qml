pragma Singleton
import QtQuick
import Quickshell
import "../../"

CompositorStateBase {
    id: root

    property var countByOutput: ({})
    property int workspaceCount: 0
    property var occupiedByOutput: ({})
    property string focusedOutput: ""
    property var windows: []
    signal windowsUpdated()

    property string keyboardLayout: ""
    property var keyboardLayouts: []
    property bool keyboardReady: false

    watching: Compositor.name === "umbriel" && active

    function isOccupied(outputName, index) {
        let perOutput = (outputName && occupiedByOutput) ? occupiedByOutput[outputName] : null;
        if (perOutput) return Boolean(perOutput[index]);
        return Boolean(occupiedMap[index]);
    }

    function countFor(outputName) {
        let count = (outputName && countByOutput) ? countByOutput[outputName] : undefined;
        return count !== undefined ? count : workspaceCount;
    }

    function dispatch(action, args) {
        let list = args || [];
        Quickshell.execDetached(["bash", "-c", 'umbriel msg "$@" 2>/dev/null || umbriel msg "$1:$2"', "_", action].concat(list));
    }

    function focusWorkspace(wsId, outputName) {
        let out = outputName ? ["--output", outputName] : [];
        Quickshell.execDetached(["bash", "-c", 'n=$1; shift; umbriel msg workspace-switch --index "$n" "$@" 2>/dev/null || umbriel msg workspace-switch "$n" "$@" 2>/dev/null || umbriel msg "workspace-switch:$n"', "_", String(wsId)].concat(out));
    }

    onCoreState: json => {
        let state = JSON.parse(json);
        let ws = state.workspaces || {};
        root.applyWorkspaces(ws);
        root.assign("occupiedByOutput", ws.occupiedByOutput || {});
        root.assign("countByOutput", ws.countByOutput || {});
        if (ws.workspaceCount !== undefined && root.workspaceCount !== ws.workspaceCount) root.workspaceCount = ws.workspaceCount;
        let focused = ws.focusedOutput || "";
        if (root.focusedOutput !== focused) root.focusedOutput = focused;
        if (root.assign("windows", Array.isArray(state.windows) ? state.windows : [])) root.windowsUpdated();
        if (state.keyboard) {
            if (root.keyboardLayout !== state.keyboard.layout) root.keyboardLayout = state.keyboard.layout;
            root.assign("keyboardLayouts", state.keyboard.layouts || []);
            root.keyboardReady = true;
        }
    }
}
