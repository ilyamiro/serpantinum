import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../../"

QtObject {
    id: root

    readonly property string name: Compositor.name
    readonly property var windows: (WindowTracker.windows || []).map(w => ({
        id: w.id,
        appId: w.appId,
        title: w.title,
        workspace: w.workspace,
        workspaceLabel: w.workspaceLabel,
        output: w.output,
        focused: w.focused
    }))
    readonly property var focusedWindow: windows.find(w => w.focused) || null
    readonly property int activeWorkspace: focusedWindow ? focusedWindow.workspace : -1
    readonly property var workspaces: {
        let map = {};
        for (let w of windows) {
            if (w.workspace < 0) continue;
            if (!map[w.workspace]) map[w.workspace] = { id: w.workspace, label: w.workspaceLabel || String(w.workspace + 1), windows: 0 };
            map[w.workspace].windows++;
        }
        return Object.keys(map).map(k => map[k]).sort((a, b) => a.id - b.id);
    }
    readonly property string keyboardLayout: KeyboardLayout.layout

    function focusWorkspace(id) {
        let wsId = Number(id) + 1;
        if (Compositor.name === "niri") {
            Quickshell.execDetached(["niri", "msg", "action", "focus-workspace", String(wsId)]);
        } else if (Compositor.name === "sway") {
            SwayState.focusWorkspace(Number(id));
        } else if (Compositor.name === "mango") {
            Quickshell.execDetached(["mmsg", "dispatch", "view," + wsId]);
        } else if (Compositor.name === "umbriel") {
            UmbrielState.dispatch("workspace-switch", [String(wsId)]);
        } else if (Compositor.name === "hyprland") {
            Hyprland.dispatch("hl.dsp.focus({ workspace = " + wsId + " })");
        }
    }

    function focusWindow(id) {
        let list = WindowTracker.windows || [];
        let win = list.find(w => w.id === id);
        if (win) WindowTracker.focusWindow(win);
    }

    Component.onCompleted: {
        WindowTracker.subscribe();
        KeyboardLayout.subscribe();
    }

    Component.onDestruction: {
        WindowTracker.unsubscribe();
        KeyboardLayout.unsubscribe();
    }
}
