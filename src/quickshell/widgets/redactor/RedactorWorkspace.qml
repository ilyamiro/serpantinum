import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../../"
import ".."
import "../../lock"
import "../../reusables"
import "../../reusables/canvas"
import "../../reusables/canvas/CanvasGeometry.js" as CanvasGeometry

Item {
    id: redactorMode
    anchors.fill: parent

    required property var host
    required property var redactorWindow

    function s(val) { return Scaler.s(val); }

    readonly property Item glassWallpaperProvider: wallpaperProvider

    WallpaperLayerProvider {
        id: wallpaperProvider
        hostScreen: redactorWindow.targetScreen
        active: redactorWindow.visible
        onReadyChanged: {
            if (ready) redactorMode.tryRevealPreviews();
        }
    }

    ListModel {
        id: activeWidgetsModel
        dynamicRoles: true
        onCountChanged: {
            if (redactorMode.isInitializing) return;
            historyStore.scheduleCommit();
        }
    }

    property alias activeWidgetsModel: activeWidgetsModel
    property alias workspaceArea: workspaceArea

    readonly property bool classic: host.classic
    readonly property RedactorToolbar toolbar: toolbarLoader.item ? toolbarLoader.item.toolbar : null
    readonly property real toolbarLimitY: toolbar && toolbar.targetOpacity > 0 && !toolbarObscured ? toolbar.y : height
    readonly property bool toolbarObscured: {
        if (!toolbar) return false;
        let margin = s(50);
        for (let i = 0; i < widgetRepeater.count; i++) {
            let proxy = widgetRepeater.itemAt(i);
            if (!proxy) continue;
            let gap = proxy.isSelected ? s(20) : 0;
            let chromeH = proxy.isSelected ? s(90) : 0;
            if (proxy.x - gap < toolbar.x + toolbar.width + margin && proxy.x + proxy.width + gap > toolbar.x - margin
                && proxy.y - gap < height && proxy.y + proxy.height + gap + chromeH > toolbar.y - margin) return true;
        }
        return false;
    }

    property string selectedId: host.targetSelectedWidgetId
    property bool gridEnabled: false
    property string nudgeTargetId: ""
    readonly property bool imagePickerOpen: imagePickerHost.isOpen
    readonly property bool canNudge: selectedId !== "" && !imagePickerHost.isOpen && !(toolbar && toolbar.panelOpen)
    property bool _suppressSyncEcho: false
    property bool _destroyed: false
    Component.onDestruction: _destroyed = true
    property bool isReady: false
    property bool isInitializing: true
    property bool previewsRevealed: false
    property bool waitingForWarmUp: false
    property bool waitingForHide: false
    property int warmUpFrames: 0
    property int hideDelayFrames: 0
    property string redactedMonitor: ""
    readonly property bool redactModeActive: redactedMonitor === redactorWindow.safeMonitorName && redactedMonitor !== ""
    property int settledPreviewCount: 0
    property int expectedPreviewCount: 0
    property real openProgress: 0.0
    property real zoom: 0.0
    readonly property real controlsOpacity: classic ? openProgress : zoom
    readonly property bool empty: isReady && activeWidgetsModel.count === 0

    readonly property real sidebarSpace: classic ? 0 : sidebar.width + s(24)
    readonly property real fitScale: Math.max(0.05, Math.min(1 - (sidebarSpace + s(64)) / Math.max(1, width), 1 - s(64) / Math.max(1, height)))
    readonly property real stageScale: 1 - (1 - fitScale) * zoom
    readonly property real unit: 1 / stageScale

    readonly property string wallpaperPath: Wallpaper.getWallpaperPath(redactorWindow.monitorName)
    readonly property bool wallpaperIsVideo: /\.(mp4|mkv|mov|webm)$/i.test(wallpaperPath)
    readonly property string wallpaperStill: wallpaperIsVideo ? Caching.getCacheDir("wallpaper") + "/current_wallpaper_" + redactorWindow.monitorName + ".png" : wallpaperPath

    SequentialAnimation {
        id: openAnim
        NumberAnimation { target: redactorMode; property: "openProgress"; to: 1; duration: redactorMode.classic ? 180 : 120; easing.type: redactorMode.classic ? Easing.OutCubic : Easing.OutQuad }
        NumberAnimation { target: redactorMode; property: "zoom"; to: redactorMode.classic ? 0 : 1; duration: redactorMode.classic ? 0 : 380; easing.type: Easing.OutCubic }
        ScriptAction { script: redactorMode.applyRedactMode() }
    }

    SequentialAnimation {
        id: closeAnim
        NumberAnimation { target: redactorMode; property: "zoom"; to: 0; duration: redactorMode.classic ? 0 : 280; easing.type: Easing.InOutCubic }
        NumberAnimation { target: redactorMode; property: "openProgress"; to: 0; duration: 100; easing.type: Easing.InQuad }
        ScriptAction { script: host.close() }
    }

    function leave() {
        previewRevealFallback.stop();
        redactorMode.waitingForWarmUp = false;
        redactorMode.waitingForHide = false;
        openAnim.stop();
        if (redactorMode.openProgress === 0) host.close();
        else closeAnim.start();
    }

    property int topZ: 1
    property int propsRevision: 0

    property var guideLines: []
    property var measureLines: []
    readonly property real gridStep: s(20)
    readonly property real snapThreshold: s(12) * unit
    readonly property bool showDistances: !(Config.rawSettings && Config.rawSettings.widgets && Config.rawSettings.widgets.showDistances === false)

    readonly property Item selectedProxy: {
        if (!selectedId) return null;
        let _rev = propsRevision;
        let count = widgetRepeater.count;
        for (let i = 0; i < count; i++) {
            let p = widgetRepeater.itemAt(i);
            if (p && String(p.wId) === String(selectedId)) return p.faceMissing ? null : p;
        }
        return null;
    }

    property Item shownProxy: null

    onSelectedProxyChanged: {
        if (selectedProxy) {
            shownProxy = selectedProxy;
        } else if (!chromeLoader.item || !chromeLoader.item.chromeVisible) {
            shownProxy = null;
        }
    }

    readonly property var selectedWidget: (selectedProxy && selectedProxy.preview && selectedProxy.preview.item) ? selectedProxy.preview.item : selectedProxy

    Timer {
        id: previewRevealFallback
        interval: 350
        repeat: false
        onTriggered: redactorMode.revealPreviewsNow()
    }

    FrameAnimation {
        id: revealPacer
        running: redactorMode.waitingForWarmUp || redactorMode.waitingForHide
        onTriggered: {
            if (redactorMode.waitingForWarmUp) {
                redactorMode.warmUpFrames += 1;
                if (redactorMode.warmUpFrames >= 2) redactorMode.revealPreviewsNow();
                return;
            }
            redactorMode.hideDelayFrames += 1;
            if (redactorMode.hideDelayFrames < 2) return;
            redactorMode.waitingForHide = false;
            redactorMode.applyRedactMode();
        }
    }

    function applyRedactMode() {
        if (redactorWindow.isClosing) return;
        if (redactorMode.redactedMonitor !== redactorWindow.safeMonitorName) {
            if (redactorMode.redactedMonitor !== "") {
                WidgetSync.setRedactMode(redactorMode.redactedMonitor, false);
            }
            redactorMode.redactedMonitor = redactorWindow.safeMonitorName;
            WidgetSync.setRedactMode(redactorWindow.safeMonitorName, true);
        }
    }

    function revealPreviewsNow() {
        previewRevealFallback.stop();
        redactorMode.waitingForWarmUp = false;
        redactorMode.previewsRevealed = true;
        if (redactorWindow.isClosing || redactorMode.redactModeActive || openAnim.running) return;
        openAnim.start();
        if (!redactorMode.classic) return;
        redactorMode.hideDelayFrames = 0;
        redactorMode.waitingForHide = true;
    }

    function tryRevealPreviews() {
        if (!redactorMode.isReady || redactorMode.previewsRevealed || redactorMode.waitingForWarmUp) return;
        if (redactorMode.settledPreviewCount < redactorMode.expectedPreviewCount || !wallpaperProvider.ready || wallpaperImage.status === Image.Loading) return;
        previewRevealFallback.stop();
        redactorMode.warmUpFrames = 0;
        redactorMode.waitingForWarmUp = true;
    }

    function notifyProxyPreviewSettled() {
        if (redactorMode.previewsRevealed) return;
        redactorMode.settledPreviewCount += 1;
        redactorMode.tryRevealPreviews();
    }

    readonly property var currentWidget: selectedWidget
    readonly property var activeWidget: selectedWidget

    Connections {
        target: host
        function onTargetSelectedWidgetIdChanged() {
            redactorMode.selectedId = host.targetSelectedWidgetId;
        }
    }

    property real safeMinX: 0
    property real safeMinY: 0
    property real safeWidth: redactorMode.width
    property real safeHeight: redactorMode.height

    function cloneProps(props) {
        let out = {};
        if (!props) return out;
        for (let k in props) {
            if (!k || typeof k !== "string" || k === "objectName" || k.endsWith("Changed") || k.startsWith("on") || typeof props[k] === "function" || props[k] === undefined) continue;
            out[k] = props[k];
        }
        return out;
    }

    function otherBoxes(excluded) {
        return CanvasGeometry.otherBoxesFromRepeater(widgetRepeater, excluded);
    }

    function presentOverlay(item, box, snap, cachedOthers) {
        let others = cachedOthers !== undefined ? cachedOthers : otherBoxes(item);
        let overlay = CanvasGeometry.buildOverlay(box, others, snap, safeWidth, safeHeight, s(1) * unit, showDistances);
        guideLines = overlay.guideLines;
        measureLines = overlay.measureLines;
    }

    function clearOverlay() {
        if (guideLines.length > 0) guideLines = [];
        if (measureLines.length > 0) measureLines = [];
    }

    function matchesSelfMonitor(monitor) {
        return WidgetSync.matchesMonitor(monitor, redactorWindow.safeMonitorName) || WidgetSync.matchesMonitor(monitor, redactorWindow.monitorName);
    }

    Connections {
        target: WidgetSync

        function onPresetApplied(monitor, widgetsList) {
            if (!redactorMode.matchesSelfMonitor(monitor)) return;
            redactorMode.loadLayoutFromText(JSON.stringify(widgetsList));
        }

        function onPositionChanged(monitor, widgetId, x, y) {
            if (!redactorMode.matchesSelfMonitor(monitor)) return;
            let target = String(widgetId).trim();
            for (let i = 0; i < activeWidgetsModel.count; i++) {
                let item = activeWidgetsModel.get(i);
                if (String(item.wId).trim() === target) {
                    activeWidgetsModel.setProperty(i, "wX", x);
                    activeWidgetsModel.setProperty(i, "wY", y);
                    break;
                }
            }
        }

        function onPropertyChanged(monitor, widgetId, propName, val) {
            if (redactorMode._suppressSyncEcho) return;
            if (monitor && !redactorMode.matchesSelfMonitor(monitor)) return;
            if (WidgetRegistry.isStandardKey(propName)) return;
            let target = String(widgetId).trim();
            for (let i = 0; i < activeWidgetsModel.count; i++) {
                let item = activeWidgetsModel.get(i);
                if (String(item.wId).trim() === target) {
                    let p = redactorMode.cloneProps(item.wProps);
                    if (p[propName] !== val) {
                        p[propName] = val;
                        activeWidgetsModel.setProperty(i, "wProps", p);
                    }
                    let proxy = widgetRepeater.itemAt(i);
                    if (proxy && proxy.preview && proxy.preview.item) {
                        try {
                            if (proxy.preview.item[propName] !== undefined && proxy.preview.item[propName] !== val) {
                                proxy.preview.item[propName] = val;
                            }
                        } catch (e) {}
                    }
                    redactorMode.propsRevision++;
                    break;
                }
            }
        }

        function onWidgetRemoved(monitor, widgetId) {
            if (redactorMode._suppressSyncEcho) return;
            if (!redactorMode.matchesSelfMonitor(monitor)) return;
            let rmId = String(widgetId).trim();
            if (redactorMode.selectedId === rmId) {
                redactorMode.selectedId = "";
                host.targetSelectedWidgetId = "";
            }
            for (let i = activeWidgetsModel.count - 1; i >= 0; i--) {
                if (String(activeWidgetsModel.get(i).wId).trim() === rmId) {
                    activeWidgetsModel.remove(i, 1);
                }
            }
        }

        function onWidgetsCleared(monitor) {
            if (!redactorMode.matchesSelfMonitor(monitor)) return;
            redactorMode.selectedId = "";
            host.targetSelectedWidgetId = "";
            redactorMode.shownProxy = null;
            activeWidgetsModel.clear();
        }
    }

    function snapshotModel() {
        let out = [];
        for (let i = 0; i < activeWidgetsModel.count; i++) {
            let row = activeWidgetsModel.get(i);
            out.push({
                wType: row.wType,
                wVariant: row.wVariant,
                wX: row.wX,
                wY: row.wY,
                wWidth: row.wWidth,
                wHeight: row.wHeight,
                wOpacity: row.wOpacity,
                wRotation: row.wRotation,
                wImagePath: row.wImagePath || "",
                wId: String(row.wId),
                wProps: redactorMode.cloneProps(row.wProps)
            });
        }
        return JSON.stringify(out);
    }

    function restoreSnapshot(text) {
        let target = JSON.parse(text);
        let current = JSON.parse(snapshotModel());
        let mon = redactorWindow.safeMonitorName;
        let currentById = {};
        let targetById = {};
        for (let i = 0; i < current.length; i++) currentById[String(current[i].wId)] = current[i];
        for (let i = 0; i < target.length; i++) targetById[String(target[i].wId)] = target[i];

        redactorMode.isInitializing = true;
        redactorMode._suppressSyncEcho = true;

        try {
            for (let id in currentById) {
                if (!targetById[id]) WidgetSync.removeWidget(mon, id);
            }

            for (let i = 0; i < target.length; i++) {
                let e = target[i];
                let id = String(e.wId);
                let old = currentById[id];
                let nextProps = e.wProps || {};
                if (!old) {
                    WidgetSync.addWidget(mon, id, e.wType, e.wX, e.wY, e.wWidth, e.wHeight, e.wOpacity, e.wImagePath || "", e.wRotation, e.wVariant);
                    for (let k in nextProps) WidgetSync.setProperty(mon, id, k, nextProps[k]);
                    continue;
                }
                if (old.wX !== e.wX || old.wY !== e.wY || old.wWidth !== e.wWidth || old.wHeight !== e.wHeight || old.wOpacity !== e.wOpacity || old.wRotation !== e.wRotation) {
                    WidgetSync.setGeometry(mon, id, e.wX, e.wY, e.wWidth, e.wHeight, e.wOpacity, e.wRotation);
                }
                if (old.wVariant !== e.wVariant) WidgetSync.setVariant(mon, id, e.wVariant);
                if ((old.wImagePath || "") !== (e.wImagePath || "")) WidgetSync.setImagePath(mon, id, e.wImagePath || "");
                let oldProps = old.wProps || {};
                for (let setting of WidgetRegistry.additionalSettings(e.wType)) {
                    let k = setting.property;
                    if (oldProps[k] !== undefined && nextProps[k] === undefined && setting.defaultValue !== undefined) nextProps[k] = setting.defaultValue;
                }
                for (let k in nextProps) {
                    if (JSON.stringify(oldProps[k]) !== JSON.stringify(nextProps[k])) WidgetSync.setProperty(mon, id, k, nextProps[k]);
                }
            }
        } finally {
            redactorMode._suppressSyncEcho = false;
        }

        if (redactorMode.selectedId !== "" && !targetById[redactorMode.selectedId]) {
            redactorMode.selectedId = "";
            host.targetSelectedWidgetId = "";
        }

        for (let i = activeWidgetsModel.count - 1; i >= 0; i--) {
            let rowId = String(activeWidgetsModel.get(i).wId);
            if (!targetById[rowId]) {
                activeWidgetsModel.remove(i, 1);
            }
        }

        for (let i = 0; i < target.length; i++) {
            let e = target[i];
            let id = String(e.wId);
            let existingIdx = -1;
            for (let j = i; j < activeWidgetsModel.count; j++) {
                if (String(activeWidgetsModel.get(j).wId) === id) {
                    existingIdx = j;
                    break;
                }
            }
            if (existingIdx < 0) {
                activeWidgetsModel.insert(i, e);
            } else {
                if (existingIdx !== i) activeWidgetsModel.move(existingIdx, i, 1);
                let row = activeWidgetsModel.get(i);
                if (row.wType !== e.wType) activeWidgetsModel.setProperty(i, "wType", e.wType);
                if (row.wVariant !== e.wVariant) activeWidgetsModel.setProperty(i, "wVariant", e.wVariant);
                if (row.wX !== e.wX) activeWidgetsModel.setProperty(i, "wX", e.wX);
                if (row.wY !== e.wY) activeWidgetsModel.setProperty(i, "wY", e.wY);
                if (row.wWidth !== e.wWidth) activeWidgetsModel.setProperty(i, "wWidth", e.wWidth);
                if (row.wHeight !== e.wHeight) activeWidgetsModel.setProperty(i, "wHeight", e.wHeight);
                if (row.wOpacity !== e.wOpacity) activeWidgetsModel.setProperty(i, "wOpacity", e.wOpacity);
                if (row.wRotation !== e.wRotation) activeWidgetsModel.setProperty(i, "wRotation", e.wRotation);
                if ((row.wImagePath || "") !== (e.wImagePath || "")) activeWidgetsModel.setProperty(i, "wImagePath", e.wImagePath || "");
                let nextProps = e.wProps || {};
                if (JSON.stringify(row.wProps || {}) !== JSON.stringify(nextProps)) {
                    activeWidgetsModel.setProperty(i, "wProps", nextProps);
                }
            }
        }
        redactorMode.propsRevision++;
        initTimer.restart();
        return snapshotModel();
    }

    HistoryStack {
        id: historyStore
        debounceMs: 400
        enabled: !redactorMode.isInitializing && redactorMode.isReady
        snapshotFn: () => redactorMode.snapshotModel()
        restoreFn: (text) => redactorMode.restoreSnapshot(text)
        beforeStepFn: () => redactorMode.saveConfig()
    }

    function removeWidget(widgetId) {
        let rmId = String(widgetId);
        if (!rmId) return;
        if (redactorMode.selectedId === rmId) {
            redactorMode.selectedId = "";
            host.targetSelectedWidgetId = "";
        }
        WidgetSync.removeWidget(redactorWindow.safeMonitorName, rmId);
    }

    function removeAllWidgets() {
        redactorMode.selectedId = "";
        host.targetSelectedWidgetId = "";
        WidgetSync.clearWidgets(redactorWindow.safeMonitorName);
    }

    function proxyFor(widgetId) {
        for (let i = 0; i < widgetRepeater.count; i++) {
            let p = widgetRepeater.itemAt(i);
            if (p && String(p.wId) === String(widgetId)) return p;
        }
        return null;
    }

    Timer {
        id: nudgeTimer
        interval: 600
        repeat: false
        onTriggered: redactorMode.finishNudge()
    }

    function finishNudge() {
        nudgeTimer.stop();
        let proxy = proxyFor(nudgeTargetId);
        nudgeTargetId = "";
        if (proxy) proxy.finalizeSync();
        else clearOverlay();
    }

    function nudgeSelected(dx, dy, large) {
        let proxy = proxyFor(selectedId);
        if (!proxy) return;
        if (nudgeTargetId !== "" && nudgeTargetId !== String(proxy.wId)) finishNudge();

        let x = proxy.x;
        let y = proxy.y;
        let step = large ? 10 : 1;
        if (gridEnabled) {
            step = gridStep * (large ? 5 : 1);
            x = Math.round(x / gridStep) * gridStep;
            y = Math.round(y / gridStep) * gridStep;
        }
        x = Math.max(0, Math.min(Math.max(0, safeWidth - proxy.width), x + dx * step));
        y = Math.max(0, Math.min(Math.max(0, safeHeight - proxy.height), y + dy * step));

        activeWidgetsModel.setProperty(proxy.wIndex, "wX", x);
        activeWidgetsModel.setProperty(proxy.wIndex, "wY", y);
        proxy.triggerSync();
        presentOverlay(proxy, { l: x, t: y, r: x + proxy.width, b: y + proxy.height }, null);
        nudgeTargetId = String(proxy.wId);
        nudgeTimer.restart();
    }

    function snapAllWidgetsToGrid() {
        for (let i = 0; i < widgetRepeater.count; i++) {
            let proxy = widgetRepeater.itemAt(i);
            if (!proxy || !proxy.preview || proxy.preview.status !== Loader.Ready) continue;

            let row = activeWidgetsModel.get(i);
            if (!row) continue;
            let res = CanvasGeometry.snapBoxToGrid(proxy.preview.item, row.wX, row.wY, row.wWidth, row.wHeight, safeWidth, safeHeight, gridStep);

            if (res.x !== row.wX || res.y !== row.wY || res.w !== row.wWidth || res.h !== row.wHeight) {
                activeWidgetsModel.setProperty(i, "wX", res.x);
                activeWidgetsModel.setProperty(i, "wY", res.y);
                activeWidgetsModel.setProperty(i, "wWidth", res.w);
                activeWidgetsModel.setProperty(i, "wHeight", res.h);
                proxy.finalizeSync();
            }
        }
    }

    function appendWidget(typeKey, imagePath) {
        let def = WidgetRegistry.defaultSize(typeKey);
        let defW = def.w;
        let defH = def.h;
        let spawnX = Math.max(0, (redactorMode.safeWidth - s(defW)) / 2);
        let spawnY = Math.max(0, (redactorMode.safeHeight - s(defH)) / 2);
        let newId = "w_" + Date.now() + "_" + Math.floor(Math.random() * 1000);

        if (redactorMode.gridEnabled) {
            let snapped = CanvasGeometry.snapBoxToGrid(null, spawnX, spawnY, defW, defH, safeWidth, safeHeight, gridStep);
            spawnX = snapped.x;
            spawnY = snapped.y;
            defW = snapped.w;
            defH = snapped.h;
        }

        let defVariant = WidgetRegistry.defaultVariant(typeKey);
        let img = imagePath || "";

        activeWidgetsModel.append({
            wType: typeKey,
            wVariant: defVariant,
            wX: spawnX,
            wY: spawnY,
            wWidth: defW,
            wHeight: defH,
            wOpacity: 1.0,
            wRotation: 0,
            wImagePath: img,
            wId: newId,
            wProps: {}
        });

        redactorMode.topZ += 1;
        redactorMode.selectedId = newId;
        host.targetSelectedWidgetId = newId;
        WidgetSync.addWidget(redactorWindow.safeMonitorName, newId, typeKey, spawnX, spawnY, defW, defH, 1.0, img, 0, defVariant);
        WidgetSync.bringToFront(redactorWindow.safeMonitorName, newId);
    }

    function duplicateWidget(widgetId) {
        let srcId = String(widgetId);
        let src = null;
        for (let i = 0; i < activeWidgetsModel.count; i++) {
            let row = activeWidgetsModel.get(i);
            if (String(row.wId) === srcId) {
                src = {
                    wType: row.wType,
                    wVariant: row.wVariant,
                    wX: row.wX,
                    wY: row.wY,
                    wWidth: row.wWidth,
                    wHeight: row.wHeight,
                    wOpacity: row.wOpacity,
                    wRotation: row.wRotation,
                    wImagePath: row.wImagePath || "",
                    wProps: redactorMode.cloneProps(row.wProps)
                };
                break;
            }
        }
        if (!src) return;

        let proxy = proxyFor(srcId);
        let boxW = proxy ? proxy.width : src.wWidth;
        let boxH = proxy ? proxy.height : src.wHeight;
        let step = redactorMode.gridEnabled ? redactorMode.gridStep : s(24);
        let x = src.wX + step;
        let y = src.wY + step;
        if (x + boxW > safeWidth) x = src.wX - step;
        if (y + boxH > safeHeight) y = src.wY - step;
        x = Math.max(0, x);
        y = Math.max(0, y);

        let newId = "w_" + Date.now() + "_" + Math.floor(Math.random() * 1000);
        activeWidgetsModel.append(Object.assign({}, src, { wX: x, wY: y, wId: newId }));

        redactorMode.topZ += 1;
        redactorMode.selectedId = newId;
        host.targetSelectedWidgetId = newId;

        let mon = redactorWindow.safeMonitorName;
        WidgetSync.addWidget(mon, newId, src.wType, x, y, src.wWidth, src.wHeight, src.wOpacity, src.wImagePath, src.wRotation, src.wVariant);
        for (let k in src.wProps) WidgetSync.setProperty(mon, newId, k, src.wProps[k]);
        WidgetSync.bringToFront(mon, newId);
    }

    function addWidget(typeKey) {
        let t = WidgetRegistry.types[typeKey];
        if (!t) return;
        let picker = WidgetRegistry.pickerFor(typeKey);
        if (picker || t.requiresFilePicker) {
            imagePickerHost.open(typeKey, "", "", false);
            return;
        }
        redactorMode.appendWidget(typeKey, "");
    }

    function setWidgetProperty(propName, val, targetId) {
        let tid = targetId || redactorMode.selectedId;
        if (!tid) return;
        for (let i = 0; i < activeWidgetsModel.count; i++) {
            let row = activeWidgetsModel.get(i);
            if (String(row.wId) === String(tid)) {
                let p = redactorMode.cloneProps(row.wProps);
                p[propName] = val;
                activeWidgetsModel.setProperty(i, "wProps", p);
                let proxy = widgetRepeater.itemAt(i);
                if (proxy && proxy.preview && proxy.preview.item) {
                    try {
                        if (proxy.preview.item[propName] !== undefined) {
                            proxy.preview.item[propName] = val;
                        }
                    } catch (e) {}
                }
                redactorMode._suppressSyncEcho = true;
                try {
                    WidgetSync.setProperty(redactorWindow.safeMonitorName, String(tid), propName, val);
                } finally {
                    redactorMode._suppressSyncEcho = false;
                }
                redactorMode.propsRevision++;
                historyStore.scheduleCommit();
                break;
            }
        }
    }

    function resetHistory() {
        historyStore.reset();
    }

    function commitHistory() {
        historyStore.commit();
    }

    function undo() {
        historyStore.undo();
    }

    function redo() {
        historyStore.redo();
    }

    function saveConfig() {
        for (let i = 0; i < widgetRepeater.count; i++) {
            let proxy = widgetRepeater.itemAt(i);
            if (proxy && proxy.hasUnsyncedChanges) proxy.finalizeSync();
        }
    }

    function handleAdditionalAction(action, itemIndex, itemId, proxy, extraArg) {
        if (!proxy || itemIndex < 0 || itemIndex >= activeWidgetsModel.count) return;
        let row = activeWidgetsModel.get(itemIndex);
        let isRot90 = (Math.abs(Math.round(proxy.wRotation || 0)) % 180) !== 0;
        CanvasGeometry.handleGeometryAction(action, {
            safeWidth: redactorMode.safeWidth,
            safeHeight: redactorMode.safeHeight,
            isRotated90: isRot90,
            gap: 50,
            extraArg: extraArg,
            pickImage: () => {
                let curImg = row ? (row.wImagePath || "") : "";
                let circleMask = WidgetRegistry.variantCircleMask(proxy.wType, proxy.wVariant);
                imagePickerHost.open(proxy.wType, itemId, curImg, circleMask);
            },
            setGeometry: (patch) => {
                if (patch.x !== undefined) activeWidgetsModel.setProperty(itemIndex, "wX", patch.x);
                if (patch.y !== undefined) activeWidgetsModel.setProperty(itemIndex, "wY", patch.y);
                if (patch.w !== undefined) activeWidgetsModel.setProperty(itemIndex, "wWidth", patch.w);
                if (patch.h !== undefined) activeWidgetsModel.setProperty(itemIndex, "wHeight", patch.h);
                proxy.finalizeSync();
            },
            setProperty: (prop, val) => redactorMode.setWidgetProperty(prop, val, itemId)
        });
    }

    Item {
        id: scene
        anchors.fill: parent
        opacity: redactorMode.classic ? (redactorMode.previewsRevealed ? 1 : 0.001) : Math.max(0.001, redactorMode.openProgress)
        layer.enabled: !redactorMode.classic && redactorMode.openProgress < 1

        Rectangle {
            anchors.fill: parent
            visible: redactorMode.classic
            color: Qt.alpha(ThemeBackend.crust, 0.55)
            opacity: redactorMode.openProgress
        }

        Image {
            id: backdropImage
            anchors.fill: parent
            source: redactorMode.classic ? "" : Caching.fileUrl(redactorMode.wallpaperStill)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: Qt.size(redactorMode.width / 2, redactorMode.height / 2)
            visible: redactorMode.zoom > 0
        }

        Rectangle {
            anchors.fill: parent
            visible: redactorMode.zoom > 0
            color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, backdropImage.status === Image.Ready ? 0.78 : 1)
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                redactorMode.selectedId = "";
                host.targetSelectedWidgetId = "";
            }
        }

        Item {
            id: desktopMask
            anchors.fill: parent
            visible: false
            layer.enabled: !redactorMode.classic

            Rectangle {
                x: stage.x
                y: stage.y
                width: stage.width * stage.scale
                height: stage.height * stage.scale
                radius: ThemeBackend.borderRadius * redactorMode.zoom
            }
        }

        Item {
            anchors.fill: parent
            layer.enabled: !redactorMode.classic
            layer.effect: MultiEffect {
                autoPaddingEnabled: false
                maskEnabled: true
                maskSource: desktopMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            Item {
                id: desktop
                readonly property Item glassCoordSpace: desktop
                readonly property point glassCoordOffset: Qt.point(0, 0)
                x: stage.x
                y: stage.y
                width: stage.width
                height: stage.height
                transformOrigin: Item.TopLeft
                scale: stage.scale
                clip: true

                Rectangle {
                    anchors.fill: parent
                    visible: !redactorMode.classic && wallpaperImage.status !== Image.Ready
                    color: ThemeBackend.crust
                }

                Image {
                    id: wallpaperImage
                    anchors.fill: parent
                    source: redactorMode.classic ? "" : Caching.fileUrl(redactorMode.wallpaperStill)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    mipmap: true
                    sourceSize: Qt.size(Math.ceil(width * Screen.devicePixelRatio), Math.ceil(height * Screen.devicePixelRatio))
                    onStatusChanged: redactorMode.tryRevealPreviews()
                }

                Loader {
                    anchors.fill: parent
                    active: redactorMode.wallpaperIsVideo && !redactorMode.classic
                    sourceComponent: VideoLock {
                        wallpaperPath: redactorMode.wallpaperPath
                    }
                }

                Rectangle {
                    property real shade: redactorMode.empty ? 1 : 0
                    Behavior on shade { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    anchors.fill: parent
                    color: Qt.alpha(ThemeBackend.crust, 0.55)
                    opacity: shade * redactorMode.zoom
                    visible: opacity > 0
                }

                GridOverlay {
                    anchors.fill: parent
                    gridActive: redactorMode.gridEnabled
                    stepSize: redactorMode.gridStep
                    lineWidth: redactorMode.unit
                }

                Item {
                    id: workspaceArea
                    readonly property var owner: redactorMode
                    anchors.fill: parent

                    Repeater {
                        id: widgetRepeater
                        model: redactorMode.activeWidgetsModel
                        delegate: WidgetProxy {}
                    }
                }

                Repeater {
                    model: redactorMode.classic ? [] : ["bars", "docks"]

                    Image {
                        required property string modelData
                        property var shot: null

                        Component.onCompleted: {
                            let win = SurfaceRegistry.windowOf(modelData, redactorWindow.monitorName);
                            if (!win || !win.visible || !win.snapshotItem || win.hideBarInRedactor || win.contentShown === false) return;
                            let origin = SurfaceRegistry.windowOrigin(win, redactorWindow.targetScreen);
                            x = origin.x;
                            y = origin.y;
                            width = win.snapshotItem.width;
                            height = win.snapshotItem.height;
                            win.snapshotItem.grabToImage(result => {
                                if (redactorMode._destroyed) return;
                                shot = result;
                                source = result.url;
                            }, Qt.size(Math.ceil(width * Screen.devicePixelRatio), Math.ceil(height * Screen.devicePixelRatio)));
                        }
                    }
                }
            }

        }

        Item {
            id: stage
            readonly property Item glassCoordSpace: stage
            readonly property point glassCoordOffset: Qt.point(0, 0)
            width: redactorMode.width
            height: redactorMode.height
            transformOrigin: Item.TopLeft
            scale: redactorMode.stageScale
            x: (redactorMode.width - redactorMode.sidebarSpace - width * redactorMode.fitScale) / 2 * redactorMode.zoom
            y: height * (1 - redactorMode.fitScale) / 2 * redactorMode.zoom

            Item {
                id: selectionLayer
                readonly property Item p: redactorMode.selectedProxy
                x: p ? p.x : 0
                y: p ? p.y : 0
                width: p ? p.width : 0
                height: p ? p.height : 0
                visible: p !== null && !redactorWindow.isClosing

                Item {
                    width: selectionLayer.p ? selectionLayer.p.wWidth : 0
                    height: selectionLayer.p ? selectionLayer.p.wHeight : 0
                    anchors.centerIn: parent
                    rotation: selectionLayer.p ? selectionLayer.p.wRotation : 0

                    SelectionFrame {
                        id: sharedSelectionFrame
                        anchors.fill: parent
                        anchors.margins: -(selectionLayer.p ? selectionLayer.p.selectionGap : redactorMode.s(8))
                        active: selectionLayer.p !== null && !redactorWindow.isClosing
                        handlesEnabled: selectionLayer.p !== null && selectionLayer.p.previewReady
                        aspectLocked: selectionLayer.p !== null && selectionLayer.p.isAspectLocked
                        rot90: selectionLayer.p !== null && selectionLayer.p.isRotated90
                        unit: Scaler.s(1) * redactorMode.unit
                        coordinateItem: redactorMode.workspaceArea

                        onResizeStarted: (ex, ey) => {
                            let sp = selectionLayer.p;
                            if (!sp) return;
                            redactorMode.revealPreviewsNow();
                            sp.startResize();
                        }

                        onResizeMoved: (ex, ey, dx, dy, modifiers) => {
                            let sp = selectionLayer.p;
                            if (!sp) return;
                            sp.applyResize(ex, ey, dx, dy, modifiers);
                        }

                        onResizeFinished: {
                            let sp = selectionLayer.p;
                            if (!sp) return;
                            sp.finishResize();
                        }
                    }
                }
            }

            SnapOverlay {
                guideLines: redactorMode.guideLines
                measureLines: redactorMode.measureLines
                unit: redactorMode.unit
            }
        }
    }

    Loader {
        id: chromeLoader
        anchors.fill: parent
        z: 60000
        opacity: redactorMode.controlsOpacity
        active: redactorMode.shownProxy !== null

        sourceComponent: Component {
            Item {
                anchors.fill: parent
                readonly property Item targetProxy: redactorMode.shownProxy
                readonly property bool chromeVisible: bottomChrome.visible

                WallpaperBlur {
                    id: chromeBackdrop
                    standalone: true
                    surfaceEnabled: ThemeBackend.liquidGlass && bottomChrome.visible
                    opacity: 0
                    x: bottomChrome.x
                    y: bottomChrome.y
                    width: bottomChrome.width
                    height: bottomChrome.height
                    radius: 0
                }

                EditorChrome {
                    id: bottomChrome
                    onVisibleChanged: {
                        if (!visible && redactorMode.selectedProxy === null) {
                            Qt.callLater(() => {
                                if (!redactorMode._destroyed && redactorMode.selectedProxy === null) {
                                    redactorMode.shownProxy = null;
                                }
                            });
                        }
                    }
                    active: redactorMode.selectedProxy !== null && !redactorWindow.isClosing && !(redactorMode.toolbar && redactorMode.toolbar.panelOpen)
                    dragging: redactorMode.selectedProxy !== null && redactorMode.selectedProxy.dragging
                    relativeToTarget: false
                    targetX: stage.x + (targetProxy ? targetProxy.x : 0) * redactorMode.stageScale
                    targetY: stage.y + (targetProxy ? targetProxy.y : 0) * redactorMode.stageScale
                    targetWidth: (targetProxy ? targetProxy.width : 0) * redactorMode.stageScale
                    targetHeight: (targetProxy ? targetProxy.height : 0) * redactorMode.stageScale
                    boundsWidth: redactorMode.width - redactorMode.sidebarSpace
                    boundsHeight: redactorMode.height
                    limitY: redactorMode.toolbarLimitY
                    selectionGap: redactorMode.s(8)
                    glassBackdropItem: chromeBackdrop

                    itemWidth: targetProxy ? targetProxy.wWidth : 0
                    itemHeight: targetProxy ? targetProxy.wHeight : 0
                    defaultWidth: targetProxy ? targetProxy.defaultWidth : 0
                    itemOpacity: targetProxy ? targetProxy.wOpacity : 1.0
                    showScale: true
                    showRotate: true
                    showReset: true
                    showDelete: true
                    showDuplicate: true
                    showBottomRow: true

                    topSettings: targetProxy ? WidgetRegistry.additionalSettings(targetProxy.wType, "top", targetProxy.wVariant) : []
                    bottomSettings: targetProxy ? WidgetRegistry.additionalSettings(targetProxy.wType, "bottom", targetProxy.wVariant) : []
                    variants: targetProxy ? WidgetRegistry.variantList(targetProxy.wType) : []
                    currentVariant: targetProxy ? targetProxy.wVariant : ""
                    targetItem: (targetProxy && targetProxy.preview) ? targetProxy.preview.item : null
                    targetData: targetProxy ? targetProxy.wProps : ({})
                    typeData: targetProxy ? WidgetRegistry.types[targetProxy.wType] : null
                    hostOwner: redactorMode
                    settingsRevision: redactorMode.propsRevision

                    onRotateClicked: { if (redactorMode.selectedProxy) redactorMode.selectedProxy.rotateWidget(); }
                    onResetClicked: { if (redactorMode.selectedProxy) redactorMode.selectedProxy.resetWidgetSize(); }
                    onDeleteClicked: { if (redactorMode.selectedProxy) redactorMode.removeWidget(redactorMode.selectedProxy.wId); }
                    onDuplicateClicked: { if (redactorMode.selectedProxy) redactorMode.duplicateWidget(redactorMode.selectedProxy.wId); }
                    onVariantSelected: (variantId) => { if (redactorMode.selectedProxy) redactorMode.selectedProxy.applyVariant(variantId); }
                    onOpacityMoved: (op) => { if (redactorMode.selectedProxy) redactorMode.selectedProxy.setOpacity(op); }
                    onOpacityFinished: { if (redactorMode.selectedProxy) redactorMode.selectedProxy.finalizeSync(); }
                    onSettingPropertyEdited: (propName, val) => { if (redactorMode.selectedProxy) redactorMode.setWidgetProperty(propName, val, redactorMode.selectedProxy.wId); }
                    onSettingActionTriggered: (actionName) => {
                        let sp = redactorMode.selectedProxy;
                        if (sp) redactorMode.handleAdditionalAction(actionName, sp.wIndex, sp.wId, sp);
                    }
                }
            }
        }
    }

    RedactorEmptyState {
        x: stage.x + (stage.width * redactorMode.stageScale - width) / 2
        y: stage.y + (stage.height * redactorMode.stageScale - height) / 2
        opacity: redactorMode.controlsOpacity
        visible: redactorMode.empty
        hint: redactorMode.classic
            ? I18n.t("widgets.redactor.click_to_add_toolbar", "Pick a category in the bottom toolbar to add a widget")
            : I18n.t("widgets.redactor.click_to_add", "Pick a widget in the sidebar to add it")
    }

    FileView {
        id: layoutFile
        path: (Caching.getStateDir && redactorWindow.safeMonitorName) ? (Caching.getStateDir("widgets/" + redactorWindow.safeMonitorName) + "/layout.json") : ""
        watchChanges: false
        onLoaded: redactorMode.loadLayoutFromText(text())
        onLoadFailed: redactorMode.loadLayoutFromText("[]")
    }

    function loadLayoutFromText(content) {
        let trimmed = (content || "").trim();
        redactorMode.isInitializing = true;
        redactorMode.isReady = false;
        redactorMode.shownProxy = null;
        if (!redactorMode.redactModeActive) {
            redactorMode.previewsRevealed = false;
            redactorMode.settledPreviewCount = 0;
            redactorMode.expectedPreviewCount = 0;
        }
        activeWidgetsModel.clear();
        if (trimmed !== "" && trimmed !== "[]") {
            try {
                let data = JSON.parse(trimmed);
                redactorMode.topZ = data.length + 10;
                for (let i = 0; i < data.length; i++) {
                    let item = data[i];
                    let type = item.wType || item.type || WidgetRegistry.defaultType;
                    let variant = item.wVariant || item.variant || WidgetRegistry.defaultVariant(type);
                    let sVal = item.wScale !== undefined ? parseFloat(item.wScale) : 1.0;
                    let defSize = WidgetRegistry.defaultSize(type);
                    let w = item.wWidth !== undefined ? parseFloat(item.wWidth) : defSize.w * sVal;
                    let h = item.wHeight !== undefined ? parseFloat(item.wHeight) : defSize.h * sVal;
                    let op = item.wOpacity !== undefined ? parseFloat(item.wOpacity) : 1.0;
                    let rot = (item.wRotation !== undefined) ? parseFloat(item.wRotation) : (item.rotation !== undefined ? parseFloat(item.rotation) : 0);
                    if (isNaN(rot)) rot = 0;
                    rot = ((Math.round(rot) % 360) + 360) % 360;
                    let imgPath = item.wImagePath || item.imagePath || item.path || "";

                    activeWidgetsModel.append({
                        wType: type,
                        wVariant: variant,
                        wX: item.wX !== undefined ? parseFloat(item.wX) : 100,
                        wY: item.wY !== undefined ? parseFloat(item.wY) : 100,
                        wWidth: w,
                        wHeight: h,
                        wOpacity: op,
                        wRotation: rot,
                        wImagePath: imgPath,
                        wId: String(item.wId || item.id || ("w_" + Date.now() + "_" + i)),
                        wProps: WidgetRegistry.extractProps(item)
                    });
                }
            } catch (e) { console.warn("RedactorWorkspace: loading widgets failed", e); }
        }
        redactorMode.expectedPreviewCount = activeWidgetsModel.count;
        redactorMode.isReady = true;
        redactorMode.propsRevision++;
        redactorMode.resetHistory();
        if (!redactorMode.redactModeActive) {
            redactorMode.tryRevealPreviews();
            if (!redactorMode.waitingForWarmUp) previewRevealFallback.restart();
        }
        initTimer.restart();
    }

    Timer {
        id: initTimer
        interval: 200
        repeat: false
        onTriggered: redactorMode.isInitializing = false
    }

    function reloadLayout() {
        layoutFile.reload();
    }

    Connections {
        target: redactorWindow
        function onSafeMonitorNameChanged() {
            redactorMode.reloadLayout();
        }
    }

    Component.onCompleted: {
        let envData = Quickshell.env("QS_WIDGET_DATA") || Quickshell.env("QS_LAYOUT_DATA") || Quickshell.env("QS_LAYOUT_JSON");
        if (envData && envData.trim() !== "") {
            redactorMode.loadLayoutFromText(envData);
        }
    }

    RedactorSidebar {
        id: sidebar
        title: I18n.t("guide.tabs.display_widgets", "Widgets")
        count: activeWidgetsModel.count
        hostScreen: redactorWindow.targetScreen
        wallpaper: redactorMode.wallpaperStill
        zoom: redactorMode.zoom
        gridEnabled: redactorMode.gridEnabled
        keysEnabled: !redactorMode.classic && !redactorMode.imagePickerOpen && !redactorWindow.textInputFocused
        clearVisible: activeWidgetsModel.count > 0
        x: redactorMode.width - redactorMode.sidebarSpace * redactorMode.zoom
        y: redactorMode.s(24)
        width: Math.min(redactorMode.s(326), redactorMode.width * 0.36)
        height: redactorMode.height - redactorMode.s(48)
        visible: redactorMode.zoom > 0
        enabled: !redactorWindow.isClosing
        onClearClicked: redactorMode.removeAllWidgets()
        onGridClicked: {
            redactorMode.gridEnabled = !redactorMode.gridEnabled;
            if (redactorMode.gridEnabled) redactorMode.snapAllWidgetsToGrid();
        }
        onDoneClicked: redactorWindow.exitRedactor()
        onPicked: (entry) => redactorMode.addWidget(entry.id)
    }

    Loader {
        id: toolbarLoader
        anchors.fill: parent
        z: 200000
        active: redactorMode.classic
        sourceComponent: Item {
            property alias toolbar: toolbarItem

            RedactorToolbar {
                id: toolbarItem
                redactor: redactorMode
                redactorWindow: redactorMode.redactorWindow
            }
        }
    }

    RedactorImagePickerHost {
        id: imagePickerHost
        rootObj: redactorMode
        onImagePicked: (targetType, targetId, filePath, fileName) => {
            if (targetId !== "") {
                for (let i = 0; i < activeWidgetsModel.count; i++) {
                    if (String(activeWidgetsModel.get(i).wId) === targetId) {
                        activeWidgetsModel.setProperty(i, "wImagePath", filePath);
                        break;
                    }
                }
                WidgetSync.setImagePath(redactorWindow.safeMonitorName, targetId, filePath);
                historyStore.scheduleCommit();
            } else if (filePath !== "" && targetType !== "") {
                redactorMode.appendWidget(targetType, filePath);
            }
        }
    }
}
