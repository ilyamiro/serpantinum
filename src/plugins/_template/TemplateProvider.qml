import QtQuick
import qs.sdk

LauncherProvider {
    id: root

    readonly property var entries: [
        { id: "one", key: "item_one", fallback: "Template item one" },
        { id: "two", key: "item_two", fallback: "Template item two" },
        { id: "three", key: "item_three", fallback: "Template item three" }
    ]

    function query(text) {
        const needle = text.trim().toLowerCase();
        return entries.map(function(entry) {
            return {
                id: entry.id,
                title: plugin.t(entry.key, entry.fallback),
                subtitle: plugin.t("item_subtitle", "Sends a notification"),
                icon: "󰎞"
            };
        }).filter(function(item) {
            return needle === "" || item.title.toLowerCase().indexOf(needle) >= 0;
        });
    }

    function activate(item) {
        plugin.notify(item.title, plugin.t("item_notified", "Picked from the launcher"));
        return true;
    }
}
