import QtQuick
import qs.sdk

PluginMain {
    id: root

    property int count: 0

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.count++
    }

    Ipc {
        function toggle() {
            plugin.windows.toggle("panel");
        }

        function increment(by: int) {
            root.count += by;
        }

        function status(): string {
            return plugin.t("status", "Count") + ": " + root.count;
        }
    }
}
