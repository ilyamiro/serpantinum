import QtQuick
import Quickshell.Io
import Quickshell.Services.UPower
import "../../"
import "../../../"
import "../../../reusables"
import "../../../bar"

GuideTab {
    id: barModulesRoot

    property real cardRadius: ThemeBackend.clampedBorderRadius
    property bool isDesktop: (UPower.displayDevice && UPower.displayDevice.ready) ? !UPower.displayDevice.isLaptopBattery : SystemInfo.isDesktop

    ConfigSection {
        id: barCfg
        section: "bar"
        defaults: ({
            "position": "top",
            "workspacesStyle": "pills",
            "focusStyle": "default",
            "workspaceCount": 8,
            "hideEmptyWorkspaces": false,
            "timeStyle": "classic",
            "timeShowDate": true,
            "visBarCount": 16,
            "visAlignment": "center",
            "visContinuous": false,
            "sysmonStyle": "wave",
            "sysmonLineThickness": 2,
            "wellbeingStyle": "pill",
            "wellbeingShowTime": true,
            "wellbeingLineThickness": 2,
            "menuStyle": "button",
            "wifiStyle": "button",
            "wifiShowIcon": true,
            "wifiShowName": true,
            "btStyle": "button",
            "btShowIcon": true,
            "btShowName": true,
            "volStyle": "button",
            "volShowIcon": true,
            "volShowPercent": true,
            "volLineThickness": 2,
            "micStyle": "button",
            "micShowIcon": true,
            "micShowPercent": true,
            "micLineThickness": 2,
            "privacyStyle": "icon",
            "kbStyle": "button",
            "kbShowIcon": true,
            "mediaInfoMode": "duration",
            "mediaWidth": 120,
            "mediaShowIcon": true,
            "mediaShowControls": true,
            "mediaHideWhenIdle": false,
            "mediaStyle": "classic",
            "mediaTimeMode": "elapsed",
            "mediaShowTime": true,
            "batStyle": "classic",
            "batShowPercent": true,
            "batShowIcon": true,
            "weatherStyle": "default",
            "weatherShowIcon": true,
            "prayerStyle": "default",
            "trayStyle": "default",
            "dockApps": [
                { "name": "Kitty", "comment": "Fast, feature-rich, GPU based terminal", "desktop_id": "kitty.desktop", "icon": "kitty" },
                { "name": "Files", "comment": "Access and organize files", "desktop_id": "ski.desktop", "icon": "ski" }
            ],
            "dockIconsOnly": false,
            "dockEnableScrolling": false,
            "dockVisibleElements": 7,
            "dockFocusRunning": true,
            "dockShowRunningIndicators": true,
            "dockShowRunningApps": true,
            "dockRunningScope": "auto"
        })
    }

    readonly property var fallbackStyleKeys: ({
        "left": "menuStyle",
        "workspaces": "workspacesStyle",
        "focus": "focusStyle",
        "timedate": "timeStyle",
        "sysmon": "sysmonStyle",
        "wellbeing": "wellbeingStyle",
        "bat": "batStyle",
        "wifi": "wifiStyle",
        "bt": "btStyle",
        "vol": "volStyle",
        "mic": "micStyle",
        "privacy": "privacyStyle",
        "kb": "kbStyle",
        "media": "mediaStyle",
        "weather": "weatherStyle",
        "prayer": "prayerStyle",
        "tray": "trayStyle"
    })

    function styleKeyFor(moduleId) {
        if (typeof BarModuleRegistry.styleKeyFor === "function") {
            let k = BarModuleRegistry.styleKeyFor(moduleId);
            if (k) return k;
        }
        let t = BarModuleRegistry.types ? BarModuleRegistry.types[moduleId] : null;
        if (t && t.styleKey) return t.styleKey;
        return fallbackStyleKeys[moduleId] || "";
    }

    readonly property var barValues: barCfg.values
    readonly property string barPosition: String(barValues.position !== undefined ? barValues.position : "top")
    readonly property bool isSideBar: barPosition === "left" || barPosition === "right"
    readonly property bool distinctPills: Boolean(barValues.distinctPills)

    readonly property string workspacesStyle: String(barValues.workspacesStyle || "pills")
    readonly property int workspaceCount: Number(barValues.workspaceCount !== undefined ? barValues.workspaceCount : 8)
    readonly property bool hideEmptyWorkspaces: Boolean(barValues.hideEmptyWorkspaces)
    readonly property bool perMonitorNumbering: Boolean(barValues.workspaces && barValues.workspaces.perMonitorNumbering === true)
    property var workspaceMonitorNames: []
    readonly property var workspaceMonitorCounts: (barValues.workspaces && barValues.workspaces.monitors) ? barValues.workspaces.monitors : ({})

    Process {
        id: workspaceMonitorDetector
        running: false
        command: ["serpantinum-core", "monitors"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    barModulesRoot.workspaceMonitorNames = JSON.parse(this.text).map(m => m.name);
                } catch (e) {
                    barModulesRoot.workspaceMonitorNames = [];
                }
            }
        }
    }

    function reloadWorkspaceMonitors() {
        workspaceMonitorDetector.running = false;
        workspaceMonitorDetector.running = true;
    }

    readonly property string timeStyle: String(barValues.timeStyle || "classic")
    readonly property bool timeShowDate: barValues.timeShowDate !== undefined ? Boolean(barValues.timeShowDate) : (barValues.showDate !== undefined ? Boolean(barValues.showDate) : true)
    readonly property int visBarCount: Number(barValues.visBarCount !== undefined ? barValues.visBarCount : 16)
    readonly property string visAlignment: String(barValues.visAlignment || "center")
    readonly property bool visContinuous: Boolean(barValues.visContinuous)

    readonly property string sysmonStyle: String(barValues.sysmonStyle || (barValues.sysmon && barValues.sysmon.style) || "wave")
    readonly property real sysmonLineThickness: Number(barValues.sysmonLineThickness !== undefined ? barValues.sysmonLineThickness : 2)
    readonly property var sysmonStats: {
        if (Array.isArray(barValues.sysmonStats)) return barValues.sysmonStats;
        if (barValues.sysmon && Array.isArray(barValues.sysmon.stats)) return barValues.sysmon.stats;
        if (barValues.sysmonShowCpu !== undefined || barValues.sysmonShowRam !== undefined || barValues.sysmonShowTemp !== undefined || barValues.sysmonShowDisk !== undefined) {
            let stats = [];
            if (barValues.sysmonShowCpu !== false) stats.push("cpu");
            if (barValues.sysmonShowRam !== false) stats.push("ram");
            if (barValues.sysmonShowTemp !== false) stats.push("temp");
            if (barValues.sysmonShowDisk === true) stats.push("disk");
            return stats;
        }
        return ["cpu", "ram", "temp"];
    }

    readonly property string wellbeingStyle: String(barValues.wellbeingStyle || "pill")
    readonly property real wellbeingLineThickness: Number(barValues.wellbeingLineThickness !== undefined ? barValues.wellbeingLineThickness : 2)
    readonly property bool wellbeingShowTime: Boolean(barValues.wellbeingShowTime !== undefined ? barValues.wellbeingShowTime : true)

    readonly property var menuStyles: BarModuleRegistry.variantList("left")
    readonly property var workspaceStyles: BarModuleRegistry.variantList("workspaces")
    readonly property var focusStyles: BarModuleRegistry.variantList("focus")
    readonly property var timeStyles: BarModuleRegistry.variantList("timedate")
    readonly property var batStyles: BarModuleRegistry.variantList("bat")
    readonly property var wifiStyles: BarModuleRegistry.variantList("wifi")
    readonly property var btStyles: BarModuleRegistry.variantList("bt")
    readonly property var volStyles: BarModuleRegistry.variantList("vol")
    readonly property var micStyles: BarModuleRegistry.variantList("mic")
    readonly property var kbStyles: BarModuleRegistry.variantList("kb")
    readonly property var sysmonStyles: BarModuleRegistry.variantList("sysmon")
    readonly property var wellbeingStyles: BarModuleRegistry.variantList("wellbeing")
    readonly property var mediaStyles: BarModuleRegistry.variantList("media")
    readonly property var weatherStyles: BarModuleRegistry.variantList("weather")
    readonly property var prayerStyles: BarModuleRegistry.variantList("prayer")

    readonly property string menuStyle: String(barValues.menuStyle || "button")
    readonly property var menuItems: BarModuleRegistry.menuItemsFromSettings(barValues)

    readonly property string wifiStyle: String(barValues.wifiStyle || "button")
    readonly property bool wifiShowName: Boolean(barValues.wifiShowName !== undefined ? barValues.wifiShowName : true)
    readonly property bool wifiShowIcon: (!wifiShowName) ? true : Boolean(barValues.wifiShowIcon !== undefined ? barValues.wifiShowIcon : true)

    readonly property string btStyle: String(barValues.btStyle || "button")
    readonly property bool btShowName: Boolean(barValues.btShowName !== undefined ? barValues.btShowName : true)
    readonly property bool btShowIcon: (!btShowName) ? true : Boolean(barValues.btShowIcon !== undefined ? barValues.btShowIcon : true)

    readonly property string volStyle: String(barValues.volStyle || "button")
    readonly property bool volShowPercent: Boolean(barValues.volShowPercent !== undefined ? barValues.volShowPercent : true)
    readonly property real volLineThickness: Number(barValues.volLineThickness !== undefined ? barValues.volLineThickness : 2)
    readonly property bool volShowIcon: (!volShowPercent) ? true : Boolean(barValues.volShowIcon !== undefined ? barValues.volShowIcon : true)

    readonly property string micStyle: String(barValues.micStyle || "button")
    readonly property bool micShowPercent: Boolean(barValues.micShowPercent !== undefined ? barValues.micShowPercent : true)
    readonly property real micLineThickness: Number(barValues.micLineThickness !== undefined ? barValues.micLineThickness : 2)
    readonly property bool micShowIcon: (!micShowPercent) ? true : Boolean(barValues.micShowIcon !== undefined ? barValues.micShowIcon : true)

    readonly property string privacyStyle: String(barValues.privacyStyle || "icon")

    readonly property string kbStyle: String(barValues.kbStyle || "button")
    readonly property bool kbShowIcon: Boolean(barValues.kbShowIcon !== undefined ? barValues.kbShowIcon : true)

    readonly property string mediaInfoMode: String(barValues.mediaInfoMode || "duration")
    readonly property int mediaWidth: Math.round(Number(barValues.mediaWidth !== undefined ? barValues.mediaWidth : 120))
    readonly property bool mediaShowIcon: Boolean(barValues.mediaShowIcon !== undefined ? barValues.mediaShowIcon : true)
    readonly property bool mediaShowControls: Boolean(barValues.mediaShowControls !== undefined ? barValues.mediaShowControls : true)
    readonly property bool mediaHideWhenIdle: Boolean(barValues.mediaHideWhenIdle)
    readonly property string mediaStyle: String(barValues.mediaStyle || "classic")
    readonly property string mediaTimeMode: String(barValues.mediaTimeMode || "elapsed")
    readonly property bool mediaShowTime: Boolean(barValues.mediaShowTime !== undefined ? barValues.mediaShowTime : true)

    readonly property string batStyle: String(barValues.batStyle || "classic")
    readonly property bool batShowPercent: Boolean(barValues.batShowPercent !== undefined ? barValues.batShowPercent : true)
    readonly property bool batShowIcon: (!batShowPercent) ? true : Boolean(barValues.batShowIcon !== undefined ? barValues.batShowIcon : true)

    readonly property string weatherStyle: String(barValues.weatherStyle || "default")
    readonly property bool weatherShowIcon: Boolean(barValues.weatherShowIcon !== undefined ? barValues.weatherShowIcon : true)
    readonly property string prayerStyle: String(barValues.prayerStyle || "default")
    readonly property string trayStyle: String(barValues.trayStyle || "default")
    readonly property string focusStyle: String(barValues.focusStyle || "default")

    readonly property var dockApps: Array.isArray(barValues.dockApps) ? barValues.dockApps : []
    readonly property bool dockIconsOnly: Boolean(barValues.dockIconsOnly)
    readonly property bool dockEnableScrolling: Boolean(barValues.dockEnableScrolling)
    readonly property int dockVisibleElements: (!isNaN(parseInt(barValues.dockVisibleElements)) && parseInt(barValues.dockVisibleElements) > 0) ? parseInt(barValues.dockVisibleElements) : 7
    readonly property bool dockFocusRunning: Boolean(barValues.dockFocusRunning !== undefined ? barValues.dockFocusRunning : true)
    readonly property bool dockShowRunningIndicators: Boolean(barValues.dockShowRunningIndicators !== undefined ? barValues.dockShowRunningIndicators : true)
    readonly property bool dockShowRunningApps: Boolean(barValues.dockShowRunningApps !== undefined ? barValues.dockShowRunningApps : true)
    readonly property string dockRunningScope: barValues.dockRunningScope ? String(barValues.dockRunningScope) : "auto"

    property real barOpacity: ThemeBackend.elementOpacity

    function setBarProp(key, value) {
        barCfg.set(key, value);
    }

    function setBarPropDebounced(key, value) {
        barCfg.setDebounced(key, value, 100);
    }

    function setModuleStyle(moduleId, styleName) {
        let k = styleKeyFor(moduleId);
        if (k) barCfg.set(k, styleName);
    }

    function setPluginModuleStyle(moduleId, styleName) {
        let styles = Object.assign({}, barValues.moduleStyles || {});
        styles[moduleId] = styleName;
        barCfg.set("moduleStyles", styles);
    }

    function accentFor(moduleId) {
        let name = String(barValues[moduleId + "Accent"] || "");
        return ThemeBackend.isAccentValue(name) ? name : BarModuleRegistry.defaultAccent(moduleId);
    }

    function setModuleAccent(moduleId, name) {
        barCfg.set(moduleId + "Accent", name);
    }

    function setPairedToggle(key, peerKey, val) {
        if (!val && peerKey && !Boolean(barModulesRoot[peerKey])) return;
        barCfg.set(key, val);
    }

    function setWorkspacesStyle(styleName) { barCfg.set("workspacesStyle", styleName); }
    function setFocusStyle(styleName) { barCfg.set("focusStyle", styleName); }
    function setWorkspaceCount(count) { barCfg.set("workspaceCount", count); }
    function setHideEmptyWorkspaces(val) { barCfg.set("hideEmptyWorkspaces", val); }

    function setPerMonitorNumbering(val) {
        let ws = Object.assign({}, barValues.workspaces || {}, { perMonitorNumbering: val });
        barCfg.set("workspaces", ws);
        let names = barModulesRoot.workspaceMonitorNames;
        if (val && names.length > 0 && !barModulesRoot.workspaceMonitorCounts[names[0]]) {
            barModulesRoot.setMonitorWorkspaceCount(names[0], barModulesRoot.workspaceCountFor(names[0]));
        }
    }

    function workspaceCountFor(name) {
        let entry = barModulesRoot.workspaceMonitorCounts[name];
        let n = entry ? Math.floor(Number(entry.count)) : 0;
        return n >= 1 ? n : 10;
    }

    function setMonitorWorkspaceCount(name, count) {
        let monitors = {};
        let first = 1;
        for (let i = 0; i < barModulesRoot.workspaceMonitorNames.length; i++) {
            let mon = barModulesRoot.workspaceMonitorNames[i];
            let n = mon === name ? count : barModulesRoot.workspaceCountFor(mon);
            monitors[mon] = { "first": first, "count": n };
            first += n;
        }
        let ws = Object.assign({}, barValues.workspaces || {}, { monitors: monitors });
        barCfg.set("workspaces", ws);
    }

    function setTimeStyle(styleName) { barCfg.set("timeStyle", styleName); }
    function setTimeShowDate(show) { barCfg.set("timeShowDate", show); }
    function setVisBarCount(count) { barCfg.set("visBarCount", count); }
    function setVisAlignment(align) { barCfg.set("visAlignment", align); }
    function setVisContinuous(val) { barCfg.set("visContinuous", val); }
    function setSysmonStyle(styleName) { barCfg.set("sysmonStyle", styleName); }
    function setSysmonStats(list) { barCfg.set("sysmonStats", Array.from(list)); }
    function setWellbeingStyle(styleName) { barCfg.set("wellbeingStyle", styleName); }
    function setMenuStyle(styleName) { barCfg.set("menuStyle", styleName); }
    function setMenuItems(list) {
        if (list && list.length > 0) barCfg.set("menuItems", Array.from(list));
    }
    function setMediaInfoMode(val) { barCfg.set("mediaInfoMode", val); }
    function setMediaWidth(val) { barCfg.set("mediaWidth", val); }
    function setMediaShowIcon(val) { barCfg.set("mediaShowIcon", val); }
    function setMediaShowControls(val) { barCfg.set("mediaShowControls", val); }
    function setMediaHideWhenIdle(val) { barCfg.set("mediaHideWhenIdle", val); }
    function setMediaStyle(styleName) { barCfg.set("mediaStyle", styleName); }
    function setMediaTimeMode(val) { barCfg.set("mediaTimeMode", val); }

    function isAppInBarDock(desktopId) {
        if (!desktopId) return false;
        let target = String(desktopId).trim();
        let targetLower = target.toLowerCase();
        let targetNoExt = targetLower.endsWith(".desktop") ? targetLower.slice(0, -8) : targetLower;
        let targetCid = AppMatcher.canonicalId(target);
        let list = dockApps || [];
        for (let i = 0; i < list.length; i++) {
            let it = list[i];
            if (!it) continue;
            let raw = String(it.desktop_id || it.id || "").trim();
            if (!raw) continue;
            if (raw === target) return true;
            let rawLower = raw.toLowerCase();
            if (rawLower === targetLower) return true;
            let rawNoExt = rawLower.endsWith(".desktop") ? rawLower.slice(0, -8) : rawLower;
            if (rawNoExt === targetNoExt) return true;
            let rawCid = AppMatcher.canonicalId(raw);
            if (rawCid && rawCid === targetCid) return true;
        }
        let targetRes = AppMatcher.resolve(target);
        let targetResCid = targetRes ? AppMatcher.canonicalId(targetRes) : "";
        for (let i = 0; i < list.length; i++) {
            let it = list[i];
            if (!it) continue;
            let raw = String(it.desktop_id || it.id || "").trim();
            if (!raw) continue;
            let rawCid = AppMatcher.canonicalId(raw);
            if (targetResCid && rawCid && rawCid === targetResCid) return true;
            let rawRes = AppMatcher.resolve(raw);
            let rawResCid = rawRes ? AppMatcher.canonicalId(rawRes) : "";
            if (rawResCid && (rawResCid === targetCid || (targetResCid && rawResCid === targetResCid))) return true;
        }
        return false;
    }

    function addBarDockApp(entry) {
        if (!entry) return;
        let id = String(entry.id || entry.desktop_id || "").trim();
        if (!id || isAppInBarDock(id)) return;
        let list = dockApps ? dockApps.slice() : [];
        list.push({
            "name": entry.name || entry.title || id,
            "comment": entry.comment || "",
            "desktop_id": id,
            "icon": entry.icon || ""
        });
        barCfg.set("dockApps", list);
    }

    function removeBarDockAppById(desktopId) {
        if (!desktopId) return;
        let target = String(desktopId).trim();
        let targetLower = target.toLowerCase();
        let targetNoExt = targetLower.endsWith(".desktop") ? targetLower.slice(0, -8) : targetLower;
        let targetCid = AppMatcher.canonicalId(target);
        let list = dockApps ? dockApps.slice() : [];
        for (let i = 0; i < list.length; i++) {
            let it = list[i];
            if (!it) continue;
            let raw = String(it.desktop_id || it.id || "").trim();
            let rawLower = raw.toLowerCase();
            let rawNoExt = rawLower.endsWith(".desktop") ? rawLower.slice(0, -8) : rawLower;
            let match = raw === target || rawLower === targetLower || rawNoExt === targetNoExt
                || (AppMatcher.canonicalId(raw) === targetCid);
            if (match) {
                list.splice(i, 1);
                barCfg.set("dockApps", list);
                return;
            }
        }
    }

    function moveBarDockApp(from, to) {
        let list = dockApps ? dockApps.slice() : [];
        if (from < 0 || from >= list.length || to < 0 || to >= list.length || from === to) return;
        let moved = list.splice(from, 1)[0];
        list.splice(to, 0, moved);
        barCfg.set("dockApps", list);
    }

    function removeBarDockAppAt(idx) {
        let list = dockApps ? dockApps.slice() : [];
        if (idx >= 0 && idx < list.length) {
            list.splice(idx, 1);
            barCfg.set("dockApps", list);
        }
    }

    onVisibleChanged: {
        if (!visible) barCfg.flush();
    }

    Component.onCompleted: {
        if (Compositor.supportsPerMonitorWorkspaceNumbering) {
            reloadWorkspaceMonitors();
        }
    }
}
