import QtQuick
import Quickshell
import Quickshell.Io
import "../../"
import ".."

Scope {
    id: root

    property bool isActive: false
    property bool classic: false
    property string targetMonitorName: ""
    property string targetSelectedWidgetId: ""
    readonly property var activeWidgetsModel: (redactorWindowLoader.item && redactorWindowLoader.item.activeWidgetsModel) ? redactorWindowLoader.item.activeWidgetsModel : null

    function open(mon, widgetId) {
        if (redactorWindowLoader.item && redactorWindowLoader.item.isClosing) root.close();
        let target = (mon && typeof mon === "string") ? mon.trim() : "";
        if (target === "" && root.isActive) {
            target = root.targetMonitorName;
        } else if (target === "" && String(Quickshell.env("QS_WIDGET_MONITOR") || "").trim() === "") {
            let focused = Compositor.focusedScreen();
            target = focused ? focused.name : "";
        }
        if (!root.isActive) root.classic = Config.rawSettings?.widgets?.editorStyle === "classic";
        root.targetMonitorName = target;
        root.targetSelectedWidgetId = (widgetId && typeof widgetId === "string") ? widgetId.trim() : "";

        if (redactorWindowLoader.item) {
            let win = redactorWindowLoader.item;
            if (win.redactorMode) {
                win.redactorMode.selectedId = root.targetSelectedWidgetId;
            }
        }

        root.isActive = true;
    }

    function close() {
        if (redactorWindowLoader.item && redactorWindowLoader.item.redactorMode) {
            let rm = redactorWindowLoader.item.redactorMode;
            if (typeof rm.finishNudge === "function") rm.finishNudge();
            if (typeof rm.saveConfig === "function") rm.saveConfig();
            rm.selectedId = "";
        }
        root.targetSelectedWidgetId = "";
        root.isActive = false;
        Qt.callLater(gc);
    }

    function leave() {
        if (redactorWindowLoader.item) redactorWindowLoader.item.exitRedactor();
    }

    function toggle(mon, widgetId) {
        if (root.isActive) {
            root.leave();
        } else {
            root.open(mon, widgetId);
        }
    }

    component RedactorIpc: IpcHandler {
        function activate(): void {
            root.open("", "");
        }

        function open(mon: string, widgetId: string): void {
            root.open(mon, widgetId);
        }

        function toggle(): void {
            root.toggle("", "");
        }

        function close(): void {
            root.leave();
        }
    }

    Connections {
        target: WidgetSync
        function onRedactorOpenRequested(monitor, widgetId) {
            root.open(monitor, widgetId);
        }
    }

    RedactorIpc { target: "redactor" }
    RedactorIpc { target: "widget-redactor" }

    Loader {
        id: redactorWindowLoader
        active: root.isActive

        sourceComponent: Component {
            RedactorWindow {
                host: root
            }
        }
    }
}
