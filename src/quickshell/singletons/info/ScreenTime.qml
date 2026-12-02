pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

RefCountedService {
    id: root

    property int totalSeconds: 0
    property int averageSeconds: 0

    readonly property var wellbeingSettings: (Config.rawSettings && Config.rawSettings.wellbeing) ? Config.rawSettings.wellbeing : ({})
    readonly property int dailyLimitSeconds: Number(wellbeingSettings.overallDailyLimit) || 0

    function isoToday() {
        let d = new Date();
        return new Date(d - d.getTimezoneOffset() * 60000).toISOString().slice(0, 10);
    }

    function clear() {
        root.totalSeconds = 0;
        root.averageSeconds = 0;
    }

    function parse(raw) {
        let data;
        try {
            data = JSON.parse(raw);
        } catch (e) {
            return;
        }
        if (!data || data.selected_date !== root.isoToday()) {
            root.clear();
            return;
        }
        root.totalSeconds = Number(data.total) || 0;
        root.averageSeconds = Number(data.average) || 0;
    }

    FileView {
        id: stateFile
        path: root.active ? Caching.getRunDir("focustime") + "/focustime_state.json" : ""
        printErrors: false
        onLoaded: root.parse(stateFile.text())
        onLoadFailed: root.clear()
    }

    Timer {
        interval: 5000
        repeat: true
        running: root.active
        triggeredOnStart: true
        onTriggered: stateFile.reload()
    }
}
