import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../reusables"
import "../../../"
import "../../"

BarFaceBase {
    id: root

    readonly property color moduleAccent: themeAccent("dock")
    readonly property string barPosition: (barWindow && barWindow.barPosition) ? String(barWindow.barPosition) : (isVertical ? "left" : "top")
    readonly property string myOutput: (barWindow && barWindow.screen && barWindow.screen.name)
        ? barWindow.screen.name
        : ((barWindow && barWindow.modelData && barWindow.modelData.name) ? barWindow.modelData.name : "")

    readonly property var defaultApps: [
        { "name": "Kitty", "comment": "Fast, feature-rich, GPU based terminal", "desktop_id": "kitty.desktop", "icon": "kitty" },
        { "name": "Files", "comment": "Access and organize files", "desktop_id": "ski.desktop", "icon": "ski" }
    ]

    readonly property var dockAppsList: {
        let val = readSetting("dockApps", "", null);
        return Array.isArray(val) ? val : defaultApps;
    }
    readonly property bool distinctPills: (module && module.distinctPills !== undefined)
        ? Boolean(module.distinctPills)
        : Boolean(readSetting("distinctPills", "", false))
    readonly property bool dockIconsOnly: Boolean(readSetting("dockIconsOnly", "", false))
    readonly property bool showButtonBox: distinctPills && !dockIconsOnly
    readonly property bool dockEnableScrolling: Boolean(readSetting("dockEnableScrolling", "", false))
    readonly property int dockVisibleElements: {
        let v = parseInt(readSetting("dockVisibleElements", "", 7));
        return (!isNaN(v) && v > 0) ? v : 7;
    }
    readonly property bool dockFocusRunning: Boolean(readSetting("dockFocusRunning", "", true))
    readonly property bool dockShowRunningIndicators: Boolean(readSetting("dockShowRunningIndicators", "", true))
    readonly property bool dockShowRunningApps: Boolean(readSetting("dockShowRunningApps", "", true))
    readonly property string dockRunningScope: {
        let v = String(readSetting("dockRunningScope", "", "auto"));
        return v !== "" ? v : "auto";
    }
    readonly property string effectiveRunningScope: dockRunningScope === "auto" ? "all" : dockRunningScope

    readonly property bool showLayout: (barWindow && !isPreview) ? Boolean(barWindow.isStartupReady) : true

    readonly property int activeIndex: {
        if (root.isPreview) return -1;
        let rev = Compositor.workspacesRevision;
        if (rev < 0) return -1;
        return Compositor.activeWorkspaceIndexFor(myOutput);
    }

    SubscriptionGate {
        target: Compositor
        wanted: !root.isPreview && root.moduleActive
    }

    SubscriptionGate {
        target: typeof WindowTracker !== "undefined" ? WindowTracker : null
        wanted: !root.isPreview && root.moduleActive
    }

    property var runningInfoMap: ({})
    property int runningInfoRevision: 0

    ListModel { id: dockAppsModel }
    ListModel { id: runningAppsModel }

    function _recomputeRunningInfo() {
        if (root.isPreview) return;
        let groups = (typeof WindowTracker !== "undefined" && WindowTracker.groups) ? WindowTracker.groups : {};
        let newMap = {};
        let currentOutput = root.myOutput;
        let currentWs = root.activeIndex;
        let scope = root.effectiveRunningScope;

        for (let gKey in groups) {
            let grp = groups[gKey];
            if (!grp || !grp.windows) continue;

            let here = [];
            let elsewhere = [];

            for (let i = 0; i < grp.windows.length; i++) {
                let w = grp.windows[i];
                let match = false;

                if (scope === "all") {
                    match = true;
                } else if (scope === "output") {
                    match = (w.output === "" || w.output === currentOutput);
                } else if (scope === "workspace") {
                    let outMatch = (w.output === "" || w.output === currentOutput);
                    let wsMatch = (w.workspace < 0 || w.workspace === currentWs);
                    match = outMatch && wsMatch;
                }

                if (match) here.push(w);
                else elsewhere.push(w);
            }

            let isFoc = here.some(function(w) { return w.focused; });
            let isFocElse = elsewhere.some(function(w) { return w.focused; });
            let activeWin = here.length > 0 ? here[0] : (elsewhere.length > 0 ? elsewhere[0] : null);

            let grpInfo = {
                groupKey: gKey,
                desktopId: grp.desktopId,
                appId: grp.appId,
                count: here.length,
                totalCount: grp.count,
                hasWindows: (here.length > 0 || elsewhere.length > 0),
                here: here,
                elsewhere: elsewhere,
                isFocused: isFoc,
                isFocusedElsewhere: isFocElse,
                activeWindow: activeWin
            };

            newMap[gKey] = grpInfo;
            if (grp.desktopId) {
                newMap[grp.desktopId] = grpInfo;
                if (typeof AppMatcher !== "undefined") {
                    newMap[AppMatcher.canonicalId(grp.desktopId)] = grpInfo;
                }
            }
            if (grp.appId) {
                newMap[grp.appId] = grpInfo;
                if (typeof AppMatcher !== "undefined") {
                    newMap[AppMatcher.canonicalId(grp.appId)] = grpInfo;
                }
                newMap["app:" + String(grp.appId).toLowerCase()] = grpInfo;
            }
            if (typeof AppMatcher !== "undefined") {
                let resolved = AppMatcher.resolve(grp.appId || grp.desktopId);
                if (resolved) {
                    newMap[resolved] = grpInfo;
                    newMap[AppMatcher.canonicalId(resolved)] = grpInfo;
                }
            }
        }

        root.runningInfoMap = newMap;
        root.runningInfoRevision++;
    }

    function getRunningInfoForApp(desktopId) {
        if (root.isPreview || !desktopId || !runningInfoMap) return null;
        let raw = String(desktopId).trim();
        let lower = raw.toLowerCase();
        let cid = lower.endsWith(".desktop") ? lower.slice(0, -8) : lower;
        return runningInfoMap[raw]
            || runningInfoMap[cid]
            || runningInfoMap["app:" + cid]
            || (typeof AppMatcher !== "undefined" ? runningInfoMap[AppMatcher.canonicalId(desktopId)] : null)
            || null;
    }

    function isAppInDock(desktopId) {
        if (!desktopId) return false;
        let target = String(desktopId).trim();
        let targetLower = target.toLowerCase();
        let targetNoExt = targetLower.endsWith(".desktop") ? targetLower.slice(0, -8) : targetLower;
        let targetCid = (typeof AppMatcher !== "undefined") ? AppMatcher.canonicalId(target) : targetNoExt;

        for (let i = 0; i < dockAppsModel.count; i++) {
            let it = dockAppsModel.get(i);
            if (!it || !it.desktop_id) continue;
            let cur = String(it.desktop_id).trim();
            if (cur === target) return true;
            let curLower = cur.toLowerCase();
            if (curLower === targetLower) return true;
            let curNoExt = curLower.endsWith(".desktop") ? curLower.slice(0, -8) : curLower;
            if (curNoExt === targetNoExt) return true;
            if (typeof AppMatcher !== "undefined") {
                let curCid = AppMatcher.canonicalId(cur);
                if (curCid && curCid === targetCid) return true;
            }
        }

        if (typeof AppMatcher !== "undefined") {
            let targetRes = AppMatcher.resolve(target);
            let targetResCid = targetRes ? AppMatcher.canonicalId(targetRes) : "";
            for (let i = 0; i < dockAppsModel.count; i++) {
                let it = dockAppsModel.get(i);
                if (!it || !it.desktop_id) continue;
                let cur = String(it.desktop_id).trim();
                let curCid = AppMatcher.canonicalId(cur);
                if (targetResCid && curCid && curCid === targetResCid) return true;
                let curRes = AppMatcher.resolve(cur);
                let curResCid = curRes ? AppMatcher.canonicalId(curRes) : "";
                if (curResCid && (curResCid === targetCid || (targetResCid && curResCid === targetResCid))) return true;
            }
        }
        return false;
    }

    function _inPinnedSet(pinnedSet, rawId) {
        if (!rawId) return false;
        let id = String(rawId).trim();
        if (!id) return false;
        if (pinnedSet[id]) return true;
        let lower = id.toLowerCase();
        if (pinnedSet[lower]) return true;
        let noExt = lower.endsWith(".desktop") ? lower.slice(0, -8) : lower;
        if (pinnedSet[noExt] || pinnedSet[noExt + ".desktop"]) return true;
        if (typeof AppMatcher !== "undefined") {
            let cid = AppMatcher.canonicalId(id);
            if (cid && (pinnedSet[cid] || pinnedSet[cid + ".desktop"])) return true;
            let res = AppMatcher.resolve(id);
            if (res) {
                if (pinnedSet[res] || pinnedSet[res.toLowerCase()]) return true;
                let resCid = AppMatcher.canonicalId(res);
                if (resCid && (pinnedSet[resCid] || pinnedSet[resCid + ".desktop"])) return true;
            }
        }
        return false;
    }

    function _syncRunningApps() {
        if (root.isPreview || !root.dockShowRunningApps || !root.moduleActive) {
            if (runningAppsModel.count > 0) runningAppsModel.clear();
            return;
        }

        let groups = (typeof WindowTracker !== "undefined" && WindowTracker.groups) ? WindowTracker.groups : {};
        let pinnedSet = {};
        for (let p = 0; p < dockAppsModel.count; p++) {
            let item = dockAppsModel.get(p);
            if (item && item.desktop_id) {
                let did = String(item.desktop_id).trim();
                pinnedSet[did] = true;
                let lower = did.toLowerCase();
                pinnedSet[lower] = true;
                let noExt = lower.endsWith(".desktop") ? lower.slice(0, -8) : lower;
                pinnedSet[noExt] = true;
                pinnedSet[noExt + ".desktop"] = true;
                if (typeof AppMatcher !== "undefined") {
                    let cid = AppMatcher.canonicalId(did);
                    if (cid) {
                        pinnedSet[cid] = true;
                        pinnedSet[cid + ".desktop"] = true;
                    }
                    let res = AppMatcher.resolve(did);
                    if (res) {
                        pinnedSet[res] = true;
                        pinnedSet[res.toLowerCase()] = true;
                        let resCid = AppMatcher.canonicalId(res);
                        if (resCid) {
                            pinnedSet[resCid] = true;
                            pinnedSet[resCid + ".desktop"] = true;
                        }
                    }
                }
            }
        }

        let candidates = [];
        let seenCids = {};
        for (let gKey in groups) {
            let grp = groups[gKey];
            if (!grp || !grp.windows || grp.windows.length === 0) continue;

            let dId = grp.desktopId || "";
            let rawApp = grp.appId || "";
            if (!dId && !rawApp) continue;
            let cid = dId !== ""
                ? ((typeof AppMatcher !== "undefined") ? AppMatcher.canonicalId(dId) : dId.toLowerCase())
                : ((typeof AppMatcher !== "undefined") ? AppMatcher.canonicalId(rawApp) : rawApp.toLowerCase());
            if (!cid) cid = gKey;

            let isPinned = false;
            if (gKey && pinnedSet[gKey]) isPinned = true;
            if (!isPinned && cid && (pinnedSet[cid] || pinnedSet[cid.toLowerCase()])) isPinned = true;
            if (!isPinned && root._inPinnedSet(pinnedSet, dId)) isPinned = true;
            if (!isPinned && root._inPinnedSet(pinnedSet, rawApp)) isPinned = true;
            if (isPinned) continue;

            if (seenCids[cid]) continue;
            seenCids[cid] = true;

            let ent = (typeof AppMatcher !== "undefined" && dId !== "") ? AppMatcher.entry(dId) : null;
            if (!ent && typeof AppMatcher !== "undefined" && rawApp !== "") ent = AppMatcher.entry(rawApp);
            let appName = ent ? (ent.name || "") : (rawApp || "App");
            let appIcon = ent ? (ent.icon || "") : (rawApp || "");
            let appComment = ent ? (ent.comment || "") : "";

            candidates.push({
                name: appName,
                comment: appComment,
                desktop_id: dId !== "" ? (dId.endsWith(".desktop") ? dId : (dId + ".desktop")) : (rawApp ? (rawApp + ".desktop") : cid),
                icon: appIcon,
                canonical_id: cid,
                is_pinned: false
            });
        }

        for (let r = runningAppsModel.count - 1; r >= 0; r--) {
            let rItem = runningAppsModel.get(r);
            if (!rItem) continue;
            let exists = false;
            for (let c = 0; c < candidates.length; c++) {
                if (candidates[c].canonical_id === rItem.canonical_id || candidates[c].desktop_id === rItem.desktop_id) {
                    exists = true;
                    break;
                }
            }
            if (!exists) runningAppsModel.remove(r);
        }

        for (let c = 0; c < candidates.length; c++) {
            let cand = candidates[c];
            let idx = -1;
            for (let r = c; r < runningAppsModel.count; r++) {
                let rItem = runningAppsModel.get(r);
                if (rItem && (rItem.canonical_id === cand.canonical_id || rItem.desktop_id === cand.desktop_id)) {
                    idx = r;
                    break;
                }
            }
            if (idx === -1) runningAppsModel.insert(c, cand);
            else if (idx !== c) runningAppsModel.move(idx, c, 1);
        }
    }

    function syncPinnedApps() {
        let customApps = root.dockAppsList;
        if (!Array.isArray(customApps)) customApps = [];
        if (dockAppsModel.count === customApps.length) {
            let matches = true;
            for (let i = 0; i < customApps.length; i++) {
                let cur = dockAppsModel.get(i);
                let app = customApps[i];
                let id = app.desktop_id || app.id || "";
                if (!cur || cur.desktop_id !== id || cur.name !== (app.name || "") || cur.icon !== (app.icon || "")) {
                    matches = false;
                    break;
                }
            }
            if (matches) {
                root._syncRunningApps();
                return;
            }
        }
        dockAppsModel.clear();
        for (let k = 0; k < customApps.length; k++) {
            let app = customApps[k];
            dockAppsModel.append({
                name: app.name || "",
                comment: app.comment || "",
                desktop_id: app.desktop_id || app.id || "",
                icon: app.icon || ""
            });
        }
        root._syncRunningApps();
    }

    function savePinnedApps() {
        if (root.isPreview || typeof Config === "undefined" || typeof Config.setSetting !== "function") return;
        let arr = [];
        for (let i = 0; i < dockAppsModel.count; i++) {
            let item = dockAppsModel.get(i);
            if (item) {
                arr.push({
                    "name": item.name || "",
                    "comment": item.comment || "",
                    "desktop_id": item.desktop_id || "",
                    "icon": item.icon || ""
                });
            }
        }
        let barObj = Config.getSetting("bar", {});
        barObj.dockApps = arr;
        Config.setSetting("bar", barObj);
    }

    function launchApp(desktopId) {
        if (typeof DesktopEntries !== "undefined") {
            let entry = DesktopEntries.byId(desktopId) || DesktopEntries.byId(String(desktopId).replace(/\.desktop$/, ""));
            if (entry) AppMatcher.launch(entry);
        }
    }

    function activateOrLaunch(desktopId, modifiers) {
        if (!desktopId) return;
        let forceNew = modifiers && (modifiers & Qt.ShiftModifier || modifiers & Qt.ControlModifier);
        if (forceNew || !root.dockFocusRunning) {
            root.launchApp(desktopId);
            return;
        }

        let info = root.getRunningInfoForApp(desktopId);
        if (!info || !info.hasWindows) {
            root.launchApp(desktopId);
            return;
        }

        let targetWin = null;
        if (info.here && info.here.length > 0) {
            if (info.here.length === 1) {
                targetWin = info.here[0];
            } else {
                let curIdx = -1;
                for (let i = 0; i < info.here.length; i++) {
                    if (info.here[i].focused) {
                        curIdx = i;
                        break;
                    }
                }
                let targetIdx = curIdx >= 0 ? (curIdx + 1) % info.here.length : 0;
                targetWin = info.here[targetIdx];
            }
        } else if (info.elsewhere && info.elsewhere.length > 0) {
            targetWin = info.elsewhere[0];
        }

        if (targetWin && typeof WindowTracker !== "undefined") {
            WindowTracker.focusWindow(targetWin);
        } else {
            root.launchApp(desktopId);
        }
    }

    function openBarDockSettings() {
        if (root.isPreview) return;
        if (typeof DockAppMenuController !== "undefined" && DockAppMenuController.isVisible) {
            DockAppMenuController.hide();
        }
        if (typeof Sounds !== "undefined") {
            Sounds.playSfx("guide/barconfig/out.wav");
        }
        if (typeof ShellRouter !== "undefined" && ShellRouter) {
            ShellRouter.open("guide", "bar:bar_modules:dock", barWindow ? barWindow.screen : null);
        }
    }

    function hideOwnMenu() {
        if (root.isPreview || typeof DockAppMenuController === "undefined") return;
        if (DockAppMenuController.isVisible && DockAppMenuController.source === "bardock") {
            if (!DockAppMenuController.screen || !barWindow || !barWindow.screen || DockAppMenuController.screen.name === barWindow.screen.name) {
                DockAppMenuController.hide();
            }
        }
    }

    onDockAppsListChanged: syncPinnedApps()
    onRunningInfoRevisionChanged: _syncRunningApps()
    onDockShowRunningAppsChanged: _syncRunningApps()
    onEffectiveRunningScopeChanged: _recomputeRunningInfo()
    onActiveIndexChanged: {
        hideOwnMenu();
        if (root.effectiveRunningScope === "workspace") {
            _recomputeRunningInfo();
        }
    }
    onVisibleChanged: {
        if (!visible) hideOwnMenu();
    }

    Component.onCompleted: {
        syncPinnedApps();
        _recomputeRunningInfo();
    }

    Component.onDestruction: hideOwnMenu()

    Connections {
        target: (!root.isPreview && typeof WindowTracker !== "undefined") ? WindowTracker : null
        function onUpdated() { root._recomputeRunningInfo(); }
    }

    Connections {
        target: (!root.isPreview && typeof DockAppMenuController !== "undefined") ? DockAppMenuController : null
        function onRequestPin(dId, name, icon) {
            if (!root.moduleActive || DockAppMenuController.source !== "bardock") return;
            if (DockAppMenuController.screen && barWindow && barWindow.screen && DockAppMenuController.screen.name !== barWindow.screen.name) return;
            let cid = (typeof AppMatcher !== "undefined") ? AppMatcher.canonicalId(dId) : String(dId).toLowerCase().replace(/\.desktop$/, "");
            for (let r = runningAppsModel.count - 1; r >= 0; r--) {
                let rItem = runningAppsModel.get(r);
                if (!rItem) continue;
                let rCid = rItem.canonical_id || ((typeof AppMatcher !== "undefined") ? AppMatcher.canonicalId(rItem.desktop_id) : "");
                if (rItem.desktop_id === dId || (cid && rCid === cid) || root.isAppInDock(rItem.desktop_id)) {
                    runningAppsModel.remove(r);
                }
            }
            if (root.isAppInDock(dId)) {
                root._syncRunningApps();
                return;
            }
            let ent = (typeof AppMatcher !== "undefined") ? AppMatcher.entry(dId) : null;
            dockAppsModel.append({
                name: name || (ent ? ent.name : dId),
                comment: ent ? (ent.comment || "") : "",
                desktop_id: dId,
                icon: icon || (ent ? ent.icon : dId)
            });
            root.savePinnedApps();
            root._syncRunningApps();
        }
        function onRequestUnpin(dId) {
            if (!root.moduleActive || DockAppMenuController.source !== "bardock") return;
            if (DockAppMenuController.screen && barWindow && barWindow.screen && DockAppMenuController.screen.name !== barWindow.screen.name) return;
            let cid = (typeof AppMatcher !== "undefined") ? AppMatcher.canonicalId(dId) : String(dId).toLowerCase();
            for (let i = 0; i < dockAppsModel.count; i++) {
                let it = dockAppsModel.get(i);
                if (it && (it.desktop_id === dId || ((typeof AppMatcher !== "undefined") && AppMatcher.canonicalId(it.desktop_id) === cid))) {
                    dockAppsModel.remove(i, 1);
                    root.savePinnedApps();
                    root._syncRunningApps();
                    break;
                }
            }
        }
    }

    Connections {
        target: module || null
        function onModuleActiveChanged() {
            if (module && !module.moduleActive) root.hideOwnMenu();
            else {
                root._recomputeRunningInfo();
                root._syncRunningApps();
            }
        }
    }

    Connections {
        target: (barWindow && !root.isPreview) ? barWindow : null
        function onPositionChangingChanged() {
            if (barWindow && barWindow.positionChanging) root.hideOwnMenu();
        }
        function onBarPositionChanged() {
            root.hideOwnMenu();
            root.scrollIndex = 0;
        }
    }

    readonly property real btnSize: s(isCompact ? 28 : 30)
    readonly property real itemSpacing: s(isCompact ? 3 : 4)
    readonly property real edgePadding: s(isCompact ? 4 : 6)
    readonly property real sepThickness: Math.max(1, s(1))

    readonly property int pinnedCount: dockAppsModel.count
    readonly property int runningCount: (!isPreview && dockShowRunningApps) ? runningAppsModel.count : 0
    readonly property bool hasSeparator: pinnedCount > 0 && runningCount > 0
    readonly property int appCount: pinnedCount + runningCount
    readonly property int totalSlotCount: appCount + (hasSeparator ? 1 : 0)
    readonly property int effectiveVisibleCount: (dockEnableScrolling && appCount > 0) ? Math.min(appCount, dockVisibleElements) : appCount

    readonly property real fullContentLength: {
        if (appCount <= 0) return 0;
        return appCount * btnSize + (hasSeparator ? sepThickness : 0) + Math.max(0, totalSlotCount - 1) * itemSpacing;
    }
    readonly property real viewportLength: {
        if (appCount <= 0) return 0;
        if (dockEnableScrolling && appCount > dockVisibleElements) {
            return Math.min(fullContentLength, effectiveVisibleCount * btnSize + Math.max(0, effectiveVisibleCount - 1) * itemSpacing);
        }
        return fullContentLength;
    }

    property int scrollIndex: 0
    readonly property int maxScrollIndex: Math.max(0, appCount - effectiveVisibleCount)
    readonly property real maxScrollOffset: Math.max(0, fullContentLength - viewportLength)
    readonly property real scrollOffset: (dockEnableScrolling && maxScrollOffset > 0)
        ? Math.min(maxScrollOffset, scrollIndex * (btnSize + itemSpacing))
        : 0

    onMaxScrollIndexChanged: {
        if (scrollIndex > maxScrollIndex) scrollIndex = maxScrollIndex;
    }
    onDockEnableScrollingChanged: {
        if (!dockEnableScrolling) scrollIndex = 0;
    }

    property real targetLength: (moduleActive && viewportLength > 0) ? Math.round(viewportLength + edgePadding * 2) : 0
    property bool isFaceVisible: targetLength > 0

    readonly property real crossSize: module ? module.thickness : Math.round(btnSize + s(6))
    implicitWidth: isVertical ? crossSize : targetLength
    implicitHeight: isVertical ? targetLength : crossSize

    WheelHandler {
        target: null
        enabled: !root.isPreview && root.dockEnableScrolling && root.maxScrollIndex > 0
        orientation: Qt.Vertical | Qt.Horizontal
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: function(event) {
            let dy = (event.angleDelta && event.angleDelta.y !== 0) ? event.angleDelta.y : (event.pixelDelta ? event.pixelDelta.y : 0);
            let dx = (event.angleDelta && event.angleDelta.x !== 0) ? event.angleDelta.x : (event.pixelDelta ? event.pixelDelta.x : 0);
            let delta = Math.abs(dy) >= Math.abs(dx) ? dy : dx;
            if (delta < 0 && root.scrollIndex < root.maxScrollIndex) {
                root.scrollIndex++;
            } else if (delta > 0 && root.scrollIndex > 0) {
                root.scrollIndex--;
            }
            event.accepted = true;
        }
    }

    Item {
        id: dockViewport
        anchors.centerIn: parent
        width: root.isVertical ? parent.width : root.viewportLength
        height: root.isVertical ? root.viewportLength : parent.height
        clip: root.dockEnableScrolling && root.maxScrollOffset > 0
        opacity: (root.isVertical || root.showLayout) ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }

        GridLayout {
            id: dockLayout
            columns: root.isVertical ? 1 : Math.max(1, root.totalSlotCount)
            rows: root.isVertical ? Math.max(1, root.totalSlotCount) : 1
            columnSpacing: root.itemSpacing
            rowSpacing: root.itemSpacing
            width: implicitWidth
            height: implicitHeight

            x: root.isVertical
                ? Math.round((dockViewport.width - width) / 2)
                : ((root.dockEnableScrolling && root.maxScrollOffset > 0) ? Math.round(-root.scrollOffset) : Math.round((dockViewport.width - width) / 2))

            y: !root.isVertical
                ? Math.round((dockViewport.height - height) / 2)
                : ((root.dockEnableScrolling && root.maxScrollOffset > 0) ? Math.round(-root.scrollOffset) : Math.round((dockViewport.height - height) / 2))

            Behavior on x {
                enabled: !root.isVertical && root.dockEnableScrolling && (!barWindow || (barWindow.startupCascadeFinished && !barWindow.positionChanging))
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
            Behavior on y {
                enabled: root.isVertical && root.dockEnableScrolling && (!barWindow || (barWindow.startupCascadeFinished && !barWindow.positionChanging))
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }

            Repeater {
                model: dockAppsModel
                delegate: BarDockButton {
                    face: root
                    pinned: true
                }
            }

            Item {
                id: dockSeparator
                visible: root.hasSeparator
                Layout.preferredWidth: visible ? (root.isVertical ? root.btnSize : root.sepThickness) : 0
                Layout.preferredHeight: visible ? (root.isVertical ? root.sepThickness : root.btnSize) : 0
                Layout.maximumWidth: visible ? -1 : 0
                Layout.maximumHeight: visible ? -1 : 0
                Layout.alignment: Qt.AlignCenter

                Rectangle {
                    anchors.centerIn: parent
                    width: root.isVertical ? Math.round(root.btnSize * 0.5) : root.sepThickness
                    height: root.isVertical ? root.sepThickness : Math.round(root.btnSize * 0.5)
                    radius: 1
                    color: Qt.alpha(ThemeBackend.surface2, 0.7)
                }
            }

            Repeater {
                model: (!root.isPreview && root.dockShowRunningApps) ? runningAppsModel : null
                delegate: BarDockButton {
                    face: root
                    pinned: false
                }
            }
        }
    }
}
