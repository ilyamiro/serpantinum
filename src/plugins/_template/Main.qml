import QtQuick
import qs.sdk

PluginMain {
    id: root

    readonly property int count: plugin ? plugin.setting("count", 0) : 0

    function add() {
        plugin.setSetting("count", count + plugin.setting("step"));
    }

    function reset() {
        plugin.setSetting("count", 0);
    }

    Ipc {
        function add() {
            root.add();
        }

        function reset() {
            root.reset();
        }

        function status(): string {
            return String(root.count);
        }
    }
}
