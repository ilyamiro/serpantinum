pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

RefCountedService {
    id: root

    property int totalSeconds: 0
    property int averageSeconds: 0
    property int weekTotalSeconds: 0
    property real maxWeekTotal: 1
    property string weekRange: ""
    property string currentApp: ""
    property var topApps: []
    property var weekData: []
    property var hourlyData: []
    property real maxHourlyTotal: 1
    property int peakHourIndex: -1

    property string _lastRaw: ""

    readonly property var wellbeingSettings: (Config.rawSettings && Config.rawSettings.wellbeing) ? Config.rawSettings.wellbeing : ({})
    readonly property int dailyLimitSeconds: Number(wellbeingSettings.overallDailyLimit) || 0
    readonly property bool hasDailyLimit: dailyLimitSeconds > 0
    readonly property real progressRatio: {
        if (hasDailyLimit) return totalSeconds / dailyLimitSeconds;
        return averageSeconds > 0 ? totalSeconds / averageSeconds : 0;
    }
    readonly property real clampedProgress: Math.max(0, Math.min(1, isNaN(progressRatio) ? 0 : progressRatio))

    readonly property var shortDayLabels: [
        I18n.t("calendar.days.mo"),
        I18n.t("calendar.days.tu"),
        I18n.t("calendar.days.we"),
        I18n.t("calendar.days.th"),
        I18n.t("calendar.days.fr"),
        I18n.t("calendar.days.sa"),
        I18n.t("calendar.days.su")
    ]

    function isoToday() {
        let d = new Date();
        return new Date(d - d.getTimezoneOffset() * 60000).toISOString().slice(0, 10);
    }

    function formatTime(secs) {
        let s = Math.max(0, Math.floor(Number(secs) || 0));
        let h = Math.floor(s / 3600);
        let m = Math.floor((s % 3600) / 60);
        if (h > 0) return I18n.t("guide.wellbeing.time_hm", { "h": h, "m": m });
        return I18n.t("guide.wellbeing.time_m", { "m": m });
    }

    function formatTimePadded(secs) {
        let s = Math.max(0, Math.floor(Number(secs) || 0));
        let h = Math.floor(s / 3600);
        let m = Math.floor((s % 3600) / 60);
        if (h > 0) return I18n.t("guide.wellbeing.time_hm", { "h": h, "m": String(m).padStart(2, "0") });
        return I18n.t("guide.wellbeing.time_m", { "m": m });
    }

    function formatHour(hour) {
        let h = ((hour % 24) + 24) % 24;
        if (DateTime.is12Hour) {
            let ampm = h >= 12 ? I18n.t("guide.wellbeing.pm") : I18n.t("guide.wellbeing.am");
            let h12 = h % 12;
            return (h12 ? h12 : 12) + " " + ampm;
        }
        return String(h).padStart(2, "0") + ":00";
    }

    function formatPeakHour() {
        if (root.peakHourIndex < 0) return I18n.t("guide.wellbeing.not_available");
        return root.formatHour(root.peakHourIndex) + " - " + root.formatHour(root.peakHourIndex + 1);
    }

    function dayLabelFor(entry, fallbackIndex) {
        if (entry && entry.date) {
            let parts = String(entry.date).split("-");
            if (parts.length === 3) {
                let d = new Date(parseInt(parts[0], 10), parseInt(parts[1], 10) - 1, parseInt(parts[2], 10));
                if (!isNaN(d.getTime())) {
                    return root.shortDayLabels[(d.getDay() + 6) % 7];
                }
            }
        }
        let idx = Math.max(0, Math.min(6, fallbackIndex || 0));
        return root.shortDayLabels[idx];
    }

    function resolveApp(appClass, fallbackName) {
        if (!appClass) return { class: appClass || "", name: fallbackName || "", icon: "" };
        let entry = DesktopEntries.heuristicLookup(appClass);
        if (entry) {
            return {
                class: appClass,
                name: entry.name || fallbackName || appClass,
                icon: entry.icon || ""
            };
        }
        return { class: appClass, name: fallbackName || appClass, icon: "" };
    }

    function enrichApps(list) {
        if (!Array.isArray(list)) return [];
        return list.map(function(a) {
            let r = root.resolveApp(a.class, a.name);
            return {
                class: a.class || "",
                name: r.name,
                icon: r.icon,
                seconds: Number(a.seconds) || 0,
                percent: Number(a.percent) || 0
            };
        });
    }

    function clear() {
        root._lastRaw = "";
        root.totalSeconds = 0;
        root.averageSeconds = 0;
        root.weekTotalSeconds = 0;
        root.maxWeekTotal = 1;
        root.weekRange = "";
        root.currentApp = "";
        root.topApps = [];
        root.weekData = [];
        root.hourlyData = [];
        root.maxHourlyTotal = 1;
        root.peakHourIndex = -1;
    }

    function parse(raw) {
        let trimmed = raw ? raw.trim() : "";
        if (trimmed === "") return;
        if (trimmed === root._lastRaw) return;
        let data;
        try {
            data = JSON.parse(trimmed);
        } catch (e) {
            return;
        }
        if (!data || data.selected_date !== root.isoToday()) {
            root.clear();
            return;
        }
        root._lastRaw = trimmed;
        root.totalSeconds = Number(data.total) || 0;
        root.averageSeconds = Number(data.average) || 0;
        root.weekRange = data.week_range ? String(data.week_range) : "";
        root.currentApp = data.current ? String(data.current) : "";
        root.topApps = root.enrichApps(data.apps);

        let wkList = Array.isArray(data.week) ? data.week : [];
        let wkMax = 1;
        let wkSum = 0;
        for (let i = 0; i < wkList.length; i++) {
            let t = Number(wkList[i].total) || 0;
            wkSum += t;
            if (t > wkMax) wkMax = t;
        }
        root.weekData = wkList;
        root.maxWeekTotal = wkMax;
        root.weekTotalSeconds = wkSum;

        let hrList = Array.isArray(data.hourly) ? data.hourly : [];
        let hrMax = 1;
        for (let i = 0; i < hrList.length; i++) {
            let v = Number(hrList[i]) || 0;
            if (v > hrMax) hrMax = v;
        }
        root.hourlyData = hrList;
        root.maxHourlyTotal = hrMax;

        let bestHour = -1;
        let bestVal = 0;
        for (let h = 0; h < 24; h++) {
            let v = (Number(hrList[h * 2]) || 0) + (Number(hrList[h * 2 + 1]) || 0);
            if (v > bestVal) {
                bestVal = v;
                bestHour = h;
            }
        }
        root.peakHourIndex = bestHour;
    }

    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() {
            if (root.active) {
                root._lastRaw = "";
                stateFile.reload();
            }
        }
    }

    FileView {
        id: stateFile
        path: root.active ? Caching.getRunDir("focustime") + "/focustime_state.json" : ""
        watchChanges: root.active
        printErrors: false
        onFileChanged: {
            if (root.active) stateFile.reload();
        }
        onLoaded: {
            retryTimer.stop();
            root.parse(stateFile.text());
        }
        onLoadFailed: {
            root.clear();
            if (root.active) retryTimer.restart();
        }
    }

    Timer {
        id: retryTimer
        interval: 2000
        onTriggered: if (root.active) stateFile.reload()
    }
}
