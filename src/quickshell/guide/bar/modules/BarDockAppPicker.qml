import QtQuick
import Quickshell
import "../../../"
import "../../../reusables"

SearchableListPicker {
    id: appPicker
    required property var tab

    rootObj: tab.rootObj
    multiSelect: true
    maxRows: 6
    placeholderText: I18n.t("guide.dock.picker.search", "Search apps...")
    emptyText: I18n.t("guide.dock.picker.empty", "No matching applications")
    doneText: I18n.t("guide.dock.picker.done", "Done")

    property var allDesktopApps: []

    function loadAllDesktopApps() {
        let list = [];
        if (typeof DesktopEntries !== "undefined" && DesktopEntries.applications && DesktopEntries.applications.values) {
            let entries = DesktopEntries.applications.values;
            for (let i = 0; i < entries.length; i++) {
                let e = entries[i];
                if (!e || e.noDisplay) continue;
                list.push({
                    id: e.id || "",
                    name: e.name || "",
                    comment: e.comment || "",
                    icon: e.icon || ""
                });
            }
        }
        list.sort(function(a, b) {
            return (a.name || "").localeCompare(b.name || "");
        });
        appPicker.allDesktopApps = list;
    }

    function openAppsPicker() {
        loadAllDesktopApps();
        openPicker();
    }

    items: {
        let _apps = tab.dockApps;
        let src = appPicker.allDesktopApps || [];
        let out = [];
        for (let i = 0; i < src.length; i++) {
            let app = src[i];
            if (!app) continue;
            let ic = app.icon || "";
            out.push({
                id: app.id || "",
                name: app.name || "",
                title: app.name || app.id || "",
                comment: app.comment || "",
                subtitle: app.comment || app.id || "",
                icon: ic,
                iconSource: AppMatcher.iconSource(ic),
                selected: app.id ? tab.isAppInBarDock(app.id) : false
            });
        }
        return out;
    }

    Connections {
        target: (typeof DesktopEntries !== "undefined" && DesktopEntries.applications) ? DesktopEntries.applications : null
        function onValuesChanged() {
            if (appPicker.opened) appPicker.loadAllDesktopApps();
        }
    }

    onItemToggled: function(item) {
        if (!item || !item.id) return;
        if (tab.isAppInBarDock(item.id)) {
            tab.removeBarDockAppById(item.id);
        } else {
            tab.addBarDockApp(item);
        }
    }

    onClosed: {
        appPicker.allDesktopApps = [];
    }
}
