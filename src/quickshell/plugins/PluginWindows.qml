import QtQuick
import Quickshell
import "../"

Scope {
    id: root

    property var openMap: ({})

    function keyOf(pluginId, windowId) {
        return pluginId + "\u0000" + windowId;
    }

    function setPlugin(pluginId, defs) {
        removePlugin(pluginId);
        let map = Object.assign({}, openMap);
        for (let i = 0; i < defs.length; i++) {
            let d = defs[i];
            windowsModel.append({ "pluginId": pluginId, "windowId": d.windowId, "url": d.url, "perScreen": d.perScreen });
            if (d.autostart) map[keyOf(pluginId, d.windowId)] = true;
        }
        openMap = map;
    }

    function removePlugin(pluginId) {
        for (let i = windowsModel.count - 1; i >= 0; i--) {
            if (windowsModel.get(i).pluginId === pluginId) windowsModel.remove(i);
        }
        let map = Object.assign({}, openMap);
        for (let key in map) {
            if (key.indexOf(pluginId + "\u0000") === 0) delete map[key];
        }
        openMap = map;
    }

    function hasWindow(pluginId, windowId) {
        for (let i = 0; i < windowsModel.count; i++) {
            let w = windowsModel.get(i);
            if (w.pluginId === pluginId && w.windowId === windowId) return true;
        }
        return false;
    }

    function isOpen(pluginId, windowId) {
        return openMap[keyOf(pluginId, windowId)] === true;
    }

    function setOpen(pluginId, windowId, open) {
        if (!hasWindow(pluginId, windowId)) return;
        let map = Object.assign({}, openMap);
        if (open) map[keyOf(pluginId, windowId)] = true;
        else delete map[keyOf(pluginId, windowId)];
        openMap = map;
    }

    function open(pluginId, windowId) {
        setOpen(pluginId, windowId, true);
    }

    function close(pluginId, windowId) {
        setOpen(pluginId, windowId, false);
    }

    function toggle(pluginId, windowId) {
        setOpen(pluginId, windowId, !isOpen(pluginId, windowId));
    }

    ListModel {
        id: windowsModel
    }

    Instantiator {
        model: windowsModel
        delegate: Scope {
            id: entry
            required property string pluginId
            required property string windowId
            required property string url
            required property bool perScreen
            readonly property bool shown: root.openMap[root.keyOf(pluginId, windowId)] === true

            Variants {
                model: entry.shown ? (entry.perScreen ? Quickshell.screens : [true]) : []
                delegate: Loader {
                    id: windowLoader
                    required property var modelData
                    Component.onCompleted: {
                        let ctx = PluginManager.contextFor(entry.pluginId);
                        if (!ctx) return;
                        let props = { "plugin": ctx, "windowId": entry.windowId };
                        if (entry.perScreen) props.screen = windowLoader.modelData;
                        windowLoader.setSource(entry.url, props);
                    }
                }
            }
        }
    }

    Component.onCompleted: PluginManager.windowsHost = root
    Component.onDestruction: {
        if (PluginManager.windowsHost === root) PluginManager.windowsHost = null;
    }
}
