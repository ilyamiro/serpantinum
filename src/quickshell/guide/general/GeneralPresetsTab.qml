import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"
import "../../"
import "../../reusables"
import "../../reusables/guide"
import "../../widgets"
import "../../lock/redactor"
import "../display"
import "../plugins"

GuideTab {
    id: presetsTabRoot
    wide: true

    property var presets: PresetsCache.presets
    property var systemPresets: PresetsCache.systemPresets
    property var presetsById: ({})
    property var presetsSigById: ({})
    property var systemPresetsById: ({})
    property var systemPresetsSigById: ({})
    readonly property int maxCaptureWidth: 1600

    ListModel { id: presetsModel }
    ListModel { id: systemPresetsModel }

    property bool destroyed: false
    property int activeSurfaceCaptures: 0
    property var captureGen: ({})
    readonly property bool keepAlive: activeSurfaceCaptures > 0
        || presetsProc.running
        || pendingRuns.length > 0
        || widgetStage.preset !== null
        || widgetCaptureQueue.length > 0
        || lockStage.busy
        || lockCaptureQueue.length > 0

    function syncModel(model, prevMap, prevSig, list, onMapReady) {
        let arr = Array.isArray(list) ? list : [];
        let nextMap = {};
        let nextSig = {};
        let ids = [];
        let idSet = {};
        let changed = Object.keys(prevMap).length !== arr.length;
        for (let i = 0; i < arr.length; i++) {
            let item = arr[i];
            if (!item || !item.id) continue;
            let id = String(item.id);
            if (idSet[id]) continue;
            idSet[id] = true;
            ids.push(id);
            let sig = JSON.stringify(item);
            nextSig[id] = sig;
            if (prevSig[id] === sig && prevMap[id]) {
                nextMap[id] = prevMap[id];
            } else {
                nextMap[id] = item;
                changed = true;
            }
        }
        for (let i = model.count - 1; i >= 0; i--) {
            if (!idSet[model.get(i).presetId]) {
                model.remove(i, 1);
                changed = true;
            }
        }
        if (onMapReady) onMapReady(nextMap, nextSig, changed);
        for (let i = 0; i < ids.length; i++) {
            let id = ids[i];
            if (i < model.count && model.get(i).presetId === id) continue;
            let found = -1;
            for (let j = i + 1; j < model.count; j++) {
                if (model.get(j).presetId === id) {
                    found = j;
                    break;
                }
            }
            if (found >= 0) model.move(found, i, 1);
            else model.insert(i, { presetId: id });
        }
    }

    function applyPresetsList(list) {
        let arr = Array.isArray(list) ? list : [];
        presets = arr;
        syncModel(presetsModel, presetsById, presetsSigById, arr, function(nextMap, nextSig, changed) {
            if (changed) {
                presetsSigById = nextSig;
                presetsById = nextMap;
            }
        });
    }

    function applySystemPresetsList(list) {
        let arr = Array.isArray(list) ? list : [];
        systemPresets = arr;
        syncModel(systemPresetsModel, systemPresetsById, systemPresetsSigById, arr, function(nextMap, nextSig, changed) {
            if (changed) {
                systemPresetsSigById = nextSig;
                systemPresetsById = nextMap;
            }
        });
    }

    function pruneCaches(list) {
        let byId = {};
        for (let i = 0; list && i < list.length; i++) {
            if (list[i] && list[i].id) byId[list[i].id] = list[i];
        }
        let nextWidgets = {};
        let widgetsChanged = false;
        for (let id in capturedWidgets) {
            let p = byId[id];
            if (p && !(p.snapshot && p.snapshot.widgets)) nextWidgets[id] = capturedWidgets[id];
            else widgetsChanged = true;
        }
        if (widgetsChanged) {
            capturedWidgets = nextWidgets;
            PresetsCache.capturedWidgets = nextWidgets;
        }
        let nextLocks = {};
        let locksChanged = false;
        for (let id in capturedLocks) {
            let p = byId[id];
            if (p && !(p.snapshot && p.snapshot.lockscreen && p.snapshot.lockpanel)) nextLocks[id] = capturedLocks[id];
            else locksChanged = true;
        }
        if (locksChanged) {
            capturedLocks = nextLocks;
            PresetsCache.capturedLocks = nextLocks;
        }
    }

    readonly property string presetsDir: Caching.stateDir + "/presets"
    readonly property string systemAssetsDir: Caching.serpantinumDir ? (Caching.serpantinumDir + "/assets") : (Caching.qsDir ? (Caching.qsDir + "/../assets") : "")
    readonly property string systemPresetsDir: systemAssetsDir !== "" ? (systemAssetsDir + "/presets") : ""
    readonly property string widgetsDir: Caching.stateDir + "/widgets"

    property var pendingRuns: []
    readonly property bool lockLayoutLoaded: LockLayoutStore.loaded

    readonly property string stripSettingsFilter: "del(.general.location, .general.avatarPath, .notifications.soundFile, .notifications.emptyGraphicPath, .wallpaperDir, .wallpaper_dir, .screenshotDir, .plugins)"
    readonly property string stripPluginsFilter: "def ref: type == \"string\" and test(\"^(widget:)?p:[a-z0-9-]+([.][a-z0-9-]+)+/\"); walk(if type == \"array\" then map(select((ref or (type == \"object\" and ((.type | ref) or (.itype | ref)))) | not)) elif type == \"object\" then with_entries(select(.key | ref | not)) else . end)"
    readonly property string stripPresetFilter: "del(.wallpapers, .plugins) | if (.settings | type) == \"object\" then .settings |= " + stripSettingsFilter + " else . end | " + stripPluginsFilter

    function startProcessRun(run) {
        if (destroyed) return;
        if (presetsProc.running) {
            pendingRuns = pendingRuns.concat([run]);
            return;
        }
        presetsProc.activeRun = run;
        presetsProc.streamDone = false;
        presetsProc.exitedDone = false;
        presetsProc.collectedOut = "";
        presetsProc.command = run.command;
        presetsProc.running = true;
    }

    function runPresets(args, postSave) {
        startProcessRun({
            command: ["serpantinum-core", "presets"].concat(args),
            postSave: postSave || null,
            isList: args.length > 0 && args[0] !== "widgets"
        });
    }

    function runLockPatch(id, layers) {
        let patch = {};
        for (let i = 0; i < layers.length; i++) {
            patch[layers[i].key] = { file: layers[i].file };
        }
        startProcessRun({
            command: ["bash", "-c", "[ -f \"$1\" ] && jq --argjson patch \"$2\" 'if (.snapshot | type) == \"object\" then .snapshot += $patch else . end' \"$1\" > \"$1.tmp\" && mv -f \"$1.tmp\" \"$1\"", "_", presetPath(id), JSON.stringify(patch)],
            postSave: null,
            isList: false
        });
    }

    function reloadPresets() {
        runPresets(["list", presetsDir, widgetsDir]);
    }

    function reloadSystemPresets() {
        if (systemPresetsDir === "" || systemPresetsProc.running) return;
        systemPresetsProc.command = ["serpantinum-core", "presets", "list", systemPresetsDir, systemPresetsDir];
        systemPresetsProc.running = true;
    }

    function presetPath(id) {
        return presetsDir + "/" + id + ".json";
    }

    function presetDir(preset) {
        return preset && preset.isSystem ? systemPresetsDir : presetsDir;
    }

    function presetIdFor(name) {
        let lower = name.toLowerCase();
        for (let i = 0; i < presets.length; i++) {
            if (String(presets[i].name || "").toLowerCase() === lower) return presets[i].id;
        }
        let id = lower.replace(/[^a-z0-9_\- ]/g, "").trim().replace(/ +/g, "_");
        if (id === "" || presets.some(p => p.id === id)) id = "preset_" + Date.now();
        return id;
    }

    readonly property var paletteKeys: ["base", "mantle", "crust", "surface0", "surface1", "surface2", "overlay0", "overlay1", "overlay2", "_text", "_subtext0", "_subtext1", "blue", "sapphire", "teal", "green", "yellow", "peach", "maroon", "red", "pink", "mauve"]

    function currentPalette() {
        let palette = {};
        for (let i = 0; i < paletteKeys.length; i++) {
            let key = paletteKeys[i];
            palette[key.replace(/^_/, "")] = String(ThemeBackend[key]);
        }
        return palette;
    }

    function surfaceRect(win, screenWidth, screenHeight) {
        let a = win.anchors;
        let m = win.margins;
        let w = win.width;
        let h = win.height;
        return {
            x: a.left ? m.left : (a.right ? screenWidth - w - m.right : (screenWidth - w) / 2),
            y: a.top ? m.top : (a.bottom ? screenHeight - h - m.bottom : (screenHeight - h) / 2),
            w: w,
            h: h
        };
    }

    function captureSurfaces(id, gen, onDone) {
        let screen = Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
        if (!screen) {
            onDone(null);
            return;
        }
        let snapshot = { screen: screen.name, width: screen.width, height: screen.height };
        let surfaces = [
            { key: "bar", win: SurfaceRegistry.windowOf("bars", screen.name) },
            { key: "dock", win: SurfaceRegistry.windowOf("docks", screen.name) }
        ];
        let capScale = screen.width > maxCaptureWidth ? (maxCaptureWidth / screen.width) : 1.0;
        let pending = 1;
        let doneCalled = false;
        activeSurfaceCaptures++;
        let finish = function() {
            pending--;
            if (pending !== 0 || doneCalled) return;
            doneCalled = true;
            if (!presetsTabRoot.destroyed) {
                presetsTabRoot.activeSurfaceCaptures = Math.max(0, presetsTabRoot.activeSurfaceCaptures - 1);
                if (presetsTabRoot.captureGen[id] === gen) onDone(snapshot);
            }
        };
        surfaces.forEach(function(surface) {
            let win = surface.win;
            if (!win || !win.visible || !win.snapshotItem || win.width <= 0 || win.height <= 0 || win.snapshotItem.width <= 0 || win.snapshotItem.height <= 0) return;
            let file = id + "_" + surface.key + ".png";
            let target = presetsTabRoot.presetsDir + "/" + file;
            let rect = presetsTabRoot.surfaceRect(win, screen.width, screen.height);
            let grabSize = Qt.size(
                Math.max(1, Math.round(win.snapshotItem.width * capScale)),
                Math.max(1, Math.round(win.snapshotItem.height * capScale))
            );
            let started = win.snapshotItem.grabToImage(function(result) {
                if (!presetsTabRoot.destroyed && presetsTabRoot.captureGen[id] === gen) {
                    if (result.saveToFile(target)) {
                        snapshot[surface.key] = Object.assign({ file: file }, rect);
                    }
                }
                finish();
            }, grabSize);
            if (!started) return;
            pending++;
        });

        finish();
    }

    function getScreen(monName) {
        let scr = Compositor.screenByName(monName);
        if (scr) return scr;
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
    }

    function resolveDimension(val, screenDim, defVal) {
        return WidgetRegistry.resolveDimension(val, screenDim, defVal);
    }

    function resolvePosition(cfg, sw, sh, w, h) {
        return WidgetRegistry.resolvePosition(cfg, sw, sh, w, h);
    }

    function getFaceUrl(type, variant) {
        return WidgetRegistry.faceFile(type, variant || "");
    }

    property var widgetCaptureQueue: []
    property var lockCaptureQueue: []
    property var capturedWidgets: PresetsCache.capturedWidgets
    property var capturedLocks: PresetsCache.capturedLocks
    property var capturingWidgets: ({})
    property var pendingLockIds: ({})
    property string pendingShareId: ""

    function bumpGen(id) {
        let next = Object.assign({}, captureGen);
        next[id] = (next[id] || 0) + 1;
        captureGen = next;
        return next[id];
    }

    function setFlag(map, id, value) {
        let next = Object.assign({}, map);
        if (value) next[id] = true;
        else delete next[id];
        return next;
    }

    function shareDocFor(preset) {
        let extraLocks = capturedLocks[preset.id];
        if (extraLocks && preset.snapshot) {
            return Object.assign({}, preset, { snapshot: Object.assign({}, preset.snapshot, extraLocks) });
        }
        return preset;
    }

    function flushPendingShare(id) {
        if (destroyed || pendingShareId !== id) return;
        if (capturingWidgets[id] || pendingLockIds[id]) return;
        pendingShareId = "";
        let preset = presets.find(p => p.id === id);
        if (preset) CommunityPresets.shareBundle(shareDocFor(preset), presetsDir, capturedWidgets[id] || null);
    }

    function abortCapture(id) {
        bumpGen(id);
        if (pendingShareId === id) pendingShareId = "";
        if (presetsProc.activeRun && presetsProc.activeRun.postSave && presetsProc.activeRun.postSave.id === id) {
            presetsProc.activeRun.postSave = null;
        }
        if (pendingRuns.length > 0) {
            pendingRuns = pendingRuns.map(r => (r.postSave && r.postSave.id === id) ? Object.assign({}, r, { postSave: null }) : r);
        }
        widgetCaptureQueue = widgetCaptureQueue.filter(q => q.id !== id);
        lockCaptureQueue = lockCaptureQueue.filter(q => q.id !== id);
        widgetStage.abort(id);
        lockStage.cancel(id);
        if (capturingWidgets[id]) capturingWidgets = setFlag(capturingWidgets, id, false);
        if (pendingLockIds[id]) pendingLockIds = setFlag(pendingLockIds, id, false);
    }

    function abortAllCaptures() {
        let ids = {};
        for (let k in captureGen) ids[k] = true;
        for (let k in capturingWidgets) ids[k] = true;
        for (let k in pendingLockIds) ids[k] = true;
        for (let i = 0; i < widgetCaptureQueue.length; i++) ids[widgetCaptureQueue[i].id] = true;
        for (let i = 0; i < lockCaptureQueue.length; i++) ids[lockCaptureQueue[i].id] = true;
        if (widgetStage.preset && widgetStage.preset.id) ids[widgetStage.preset.id] = true;
        if (lockStage.presetId) ids[lockStage.presetId] = true;
        for (let id in ids) abortCapture(id);
        pendingShareId = "";
    }

    function subtreeReady(item) {
        if (!item) return true;
        if (item.status !== undefined && item.active !== undefined && item.source !== undefined) {
            if (item.active && (item.status === Loader.Loading || (item.status === Loader.Null && (String(item.source || "") !== "" || item.sourceComponent !== null)))) return false;
        } else if (item.status !== undefined && item.source !== undefined && item.fillMode !== undefined) {
            if (item.status === Image.Loading) return false;
        }
        let res = item.resources;
        for (let i = 0; res && i < res.length; i++) {
            let r = res[i];
            if (r && r.status === FontLoader.Loading && r.source !== undefined) return false;
        }
        let kids = item.children;
        for (let i = 0; kids && i < kids.length; i++) {
            if (!presetsTabRoot.subtreeReady(kids[i])) return false;
        }
        return true;
    }

    function computeWidgetCrop(widgets, screenW, screenH) {
        let minX = screenW;
        let minY = screenH;
        let maxX = 0;
        let maxY = 0;
        let pad = 32;
        for (let i = 0; widgets && i < widgets.length; i++) {
            let w = widgets[i];
            let typeStr = w.type || w.wType || "time";
            let defSize = (typeof WidgetRegistry.defaultSize === "function")
                ? WidgetRegistry.defaultSize(typeStr)
                : ({ w: 250, h: 120 });
            let isStretchW = !!(w.stretchWidth || w.wStretchWidth);
            let isStretchH = !!(w.stretchHeight || w.wStretchHeight);
            let rawW = w.w !== undefined ? w.w : (w.width !== undefined ? w.width : (w.wWidth !== undefined ? w.wWidth : defSize.w));
            let rawH = w.h !== undefined ? w.h : (w.height !== undefined ? w.height : (w.wHeight !== undefined ? w.wHeight : defSize.h));
            let resolvedW = isStretchW ? screenW : resolveDimension(rawW, screenW, defSize.w);
            let resolvedH = isStretchH ? screenH : resolveDimension(rawH, screenH, defSize.h);
            let pos = resolvePosition(w, screenW, screenH, resolvedW, resolvedH);
            let rawRot = parseFloat(w.wRotation !== undefined ? w.wRotation : (w.rotation !== undefined ? w.rotation : 0)) || 0;
            let rot = ((Math.round(rawRot) % 360) + 360) % 360;
            let quarter = rot % 180 !== 0;
            let bx = isStretchW ? 0 : pos.x;
            let by = isStretchH ? 0 : pos.y;
            let bw = quarter ? resolvedH : resolvedW;
            let bh = quarter ? resolvedW : resolvedH;
            let cx = bx + bw / 2;
            let cy = by + bh / 2;
            let rad = rot * Math.PI / 180;
            let halfW = (resolvedW * Math.abs(Math.cos(rad)) + resolvedH * Math.abs(Math.sin(rad))) / 2;
            let halfH = (resolvedW * Math.abs(Math.sin(rad)) + resolvedH * Math.abs(Math.cos(rad))) / 2;
            minX = Math.min(minX, cx - halfW - pad);
            minY = Math.min(minY, cy - halfH - pad);
            maxX = Math.max(maxX, cx + halfW + pad);
            maxY = Math.max(maxY, cy + halfH + pad);
        }
        let x0 = Math.max(0, Math.floor(minX));
        let y0 = Math.max(0, Math.floor(minY));
        let x1 = Math.min(screenW, Math.ceil(maxX));
        let y1 = Math.min(screenH, Math.ceil(maxY));
        if (x1 <= x0 || y1 <= y0) return { x: 0, y: 0, w: screenW, h: screenH };
        return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 };
    }

    function startBackgroundCaptures() {
        if (startWidgetCapture()) return;
        startLockCapture();
    }

    function startWidgetCapture() {
        if (destroyed || widgetStage.preset) return true;
        while (widgetCaptureQueue.length > 0) {
            let job = widgetCaptureQueue[0];
            widgetCaptureQueue = widgetCaptureQueue.slice(1);
            let id = job.id;
            if (captureGen[id] !== job.gen) continue;
            let preset = presets.find(p => p.id === id);
            let snapshot = preset ? preset.snapshot : null;
            let list = (snapshot && preset.widgets) ? preset.widgets[snapshot.screen.replace(/[^a-zA-Z0-9_-]/g, "_")] : null;
            if (list && list.length > 0) {
                let crop = computeWidgetCrop(list, snapshot.width, snapshot.height);
                widgetStage.generation++;
                widgetStage.captureGenValue = job.gen;
                widgetStage.cropX = crop.x;
                widgetStage.cropY = crop.y;
                widgetStage.cropW = crop.w;
                widgetStage.cropH = crop.h;
                widgetStage.waitedMs = 0;
                widgetStage.settledFrames = 0;
                widgetStage.grabbing = false;
                widgetStage.preset = preset;
                widgetStage.widgets = list;
                return true;
            }
            if (capturingWidgets[id]) {
                capturingWidgets = setFlag(capturingWidgets, id, false);
                flushPendingShare(id);
            }
        }
        return false;
    }

    function startLockCapture() {
        if (destroyed || widgetStage.preset || widgetCaptureQueue.length > 0 || lockStage.busy) return;
        while (lockCaptureQueue.length > 0) {
            let job = lockCaptureQueue[0];
            lockCaptureQueue = lockCaptureQueue.slice(1);
            let jobId = job.id;
            let jobGen = job.gen;
            if (captureGen[jobId] !== jobGen || !presetsById[jobId]) {
                if (pendingLockIds[jobId]) pendingLockIds = setFlag(pendingLockIds, jobId, false);
                continue;
            }
            lockStage.capture(presetsTabRoot.presetsDir, jobId, job.width, job.height, function(layers, aborted) {
                if (presetsTabRoot.destroyed) return;
                if (!aborted && presetsTabRoot.captureGen[jobId] === jobGen && presetsTabRoot.presetsById[jobId] && layers && layers.length > 0) {
                    let lockMap = {};
                    for (let i = 0; i < layers.length; i++) lockMap[layers[i].key] = { file: layers[i].file };
                    let nextLocks = Object.assign({}, presetsTabRoot.capturedLocks);
                    nextLocks[jobId] = lockMap;
                    presetsTabRoot.capturedLocks = nextLocks;
                    PresetsCache.capturedLocks = nextLocks;
                    presetsTabRoot.runLockPatch(jobId, layers);
                }
                if (presetsTabRoot.captureGen[jobId] === jobGen && presetsTabRoot.pendingLockIds[jobId]) {
                    presetsTabRoot.pendingLockIds = presetsTabRoot.setFlag(presetsTabRoot.pendingLockIds, jobId, false);
                }
                if (!aborted && presetsTabRoot.captureGen[jobId] === jobGen) {
                    presetsTabRoot.flushPendingShare(jobId);
                }
                Qt.callLater(presetsTabRoot.startBackgroundCaptures);
            });
            return;
        }
    }

    Item {
        width: 0
        height: 0
        clip: true
        enabled: false

        Item {
            id: widgetStage
            property var preset: null
            property var widgets: []
            property real cropX: 0
            property real cropY: 0
            property real cropW: 0
            property real cropH: 0
            property int generation: 0
            property int captureGenValue: 0
            property int settledFrames: 0
            property real waitedMs: 0
            property bool grabbing: false
            readonly property var glassScreen: preset ? presetsTabRoot.getScreen(preset.snapshot.screen) : null
            readonly property Item glassSpace: widgetStage
            x: -width - 10000
            y: -height - 10000
            width: preset ? preset.snapshot.width : 0
            height: preset ? preset.snapshot.height : 0

            Item {
                id: widgetCaptureBox
                x: widgetStage.cropX
                y: widgetStage.cropY
                width: widgetStage.cropW
                height: widgetStage.cropH

                Item {
                    x: -widgetStage.cropX
                    y: -widgetStage.cropY
                    width: widgetStage.width
                    height: widgetStage.height

                    Repeater {
                        id: widgetStageRepeater
                        model: widgetStage.widgets
                        delegate: WidgetPresetMiniWidget {
                            tab: presetsTabRoot
                            monName: widgetStage.preset ? widgetStage.preset.snapshot.screen : ""
                            previewWidth: widgetStage.width
                            previewHeight: widgetStage.height
                        }
                    }
                }
            }

            function finish(finishedId, aborted) {
                preset = null;
                widgets = [];
                grabbing = false;
                if (presetsTabRoot.destroyed) return;
                if (finishedId && presetsTabRoot.capturingWidgets[finishedId]) {
                    presetsTabRoot.capturingWidgets = presetsTabRoot.setFlag(presetsTabRoot.capturingWidgets, finishedId, false);
                }
                if (finishedId && !aborted) presetsTabRoot.flushPendingShare(finishedId);
                Qt.callLater(presetsTabRoot.startBackgroundCaptures);
            }

            function abort(id) {
                if (!preset || preset.id !== id) return;
                generation++;
                finish(id, true);
            }
        }

        LockPresetStage {
            id: lockStage
            x: -width - 10000
            y: -height - 10000
        }
    }

    FrameAnimation {
        id: widgetStageWatch
        running: widgetStage.preset !== null && !widgetStage.grabbing
        onTriggered: {
            widgetStage.waitedMs += frameTime * 1000;
            let ready = widgetStageRepeater.count === widgetStage.widgets.length && presetsTabRoot.subtreeReady(widgetCaptureBox);
            if (ready) widgetStage.settledFrames++;
            else widgetStage.settledFrames = 0;
            if (widgetStage.settledFrames < 3 && (widgetStage.waitedMs < 2000 || lockStage.loadingFaces(widgetCaptureBox))) return;
            widgetStage.grabbing = true;
            let gen = widgetStage.generation;
            let capGen = widgetStage.captureGenValue;
            let id = widgetStage.preset.id;
            let file = id + "_widgets.png";
            let layer = { file: file, x: widgetStage.cropX, y: widgetStage.cropY, w: widgetStage.cropW, h: widgetStage.cropH };
            let capScale = widgetStage.width > presetsTabRoot.maxCaptureWidth ? (presetsTabRoot.maxCaptureWidth / widgetStage.width) : 1.0;
            let grabSize = Qt.size(
                Math.max(1, Math.round(widgetStage.cropW * capScale)),
                Math.max(1, Math.round(widgetStage.cropH * capScale))
            );
            let started = widgetCaptureBox.grabToImage(function(result) {
                if (presetsTabRoot.destroyed) return;
                if (gen !== widgetStage.generation || presetsTabRoot.captureGen[id] !== capGen || !presetsTabRoot.presetsById[id]) {
                    if (gen === widgetStage.generation) widgetStage.finish(id, true);
                    return;
                }
                if (result.saveToFile(presetsTabRoot.presetsDir + "/" + file)) {
                    let captured = Object.assign({}, presetsTabRoot.capturedWidgets);
                    captured[id] = layer;
                    presetsTabRoot.capturedWidgets = captured;
                    PresetsCache.capturedWidgets = captured;
                    presetsTabRoot.runPresets(["widgets", presetsTabRoot.presetsDir, presetsTabRoot.widgetsDir, presetsTabRoot.presetPath(id), JSON.stringify(layer)]);
                }
                widgetStage.finish(id, false);
            }, grabSize);
            if (!started) widgetStage.finish(id, false);
        }
    }

    function savePreset(name) {
        let id = presetIdFor(name);
        let payload = {
            name: name,
            created: Date.now(),
            palette: currentPalette(),
            settings: JSON.parse(JSON.stringify(Config.rawSettings || {})),
            wallpapers: Object.assign({}, Wallpaper.screenWallpaperPaths)
        };
        let pluginSettings = payload.settings.plugins || {};
        delete payload.settings.plugins;
        payload.plugins = {};
        for (let info of PluginManager.plugins) {
            payload.plugins[info.id] = { name: info.name, enabled: info.enabled, settings: (pluginSettings[info.id] || {}).settings || {} };
        }
        if (lockLayoutLoaded) payload.lockscreen = LockLayoutStore.toData();
        abortCapture(id);
        let gen = captureGen[id];
        if (capturedWidgets[id]) {
            let captured = Object.assign({}, capturedWidgets);
            delete captured[id];
            capturedWidgets = captured;
            PresetsCache.capturedWidgets = captured;
        }
        if (capturedLocks[id]) {
            let locks = Object.assign({}, capturedLocks);
            delete locks[id];
            capturedLocks = locks;
            PresetsCache.capturedLocks = locks;
        }
        let hasScreen = Quickshell.screens.length > 0;
        if (hasScreen) {
            capturingWidgets = setFlag(capturingWidgets, id, true);
            if (payload.lockscreen) pendingLockIds = setFlag(pendingLockIds, id, true);
        }
        captureSurfaces(id, gen, function(snapshot) {
            payload.snapshot = snapshot;
            let postSave = {
                id: id,
                gen: gen,
                hasSnapshot: !!snapshot,
                lockW: (snapshot && payload.lockscreen) ? snapshot.width : 0,
                lockH: (snapshot && payload.lockscreen) ? snapshot.height : 0
            };
            if (!postSave.hasSnapshot && capturingWidgets[id]) {
                capturingWidgets = setFlag(capturingWidgets, id, false);
            }
            if ((postSave.lockW <= 0 || postSave.lockH <= 0) && pendingLockIds[id]) {
                pendingLockIds = setFlag(pendingLockIds, id, false);
            }
            presetsTabRoot.runPresets(["save", presetsTabRoot.presetsDir, presetsTabRoot.widgetsDir, presetsTabRoot.presetPath(id), JSON.stringify(payload)], postSave);
        });
    }

    property var exportTarget: null

    function exportPreset(preset) {
        if (!preset || !preset.id) return;
        exportTarget = preset;
        let name = String(preset.name || preset.id).replace(/[^A-Za-z0-9_\- ]/g, "").trim().replace(/ +/g, "_") || preset.id;
        let home = Quickshell.env("HOME") || "";
        let dir = Quickshell.env("XDG_DOWNLOAD_DIR") || (home + "/Downloads");
        exportPickerLoader.active = true;
        if (exportPickerLoader.item) exportPickerLoader.item.openSave(dir, name + ".json");
    }

    function sharePreset(preset) {
        if (!preset || !preset.id || preset.isSystem) return;
        if (capturingWidgets[preset.id] || pendingLockIds[preset.id]) {
            pendingShareId = preset.id;
            return;
        }
        pendingShareId = "";
        preset = presets.find(p => p.id === preset.id) || preset;
        CommunityPresets.shareBundle(shareDocFor(preset), presetsDir, capturedWidgets[preset.id] || null);
    }

    function deletePreset(preset) {
        if (!preset || !preset.id) return;
        let id = preset.id;
        abortCapture(id);
        if (capturedWidgets[id]) {
            let captured = Object.assign({}, capturedWidgets);
            delete captured[id];
            capturedWidgets = captured;
            PresetsCache.capturedWidgets = captured;
        }
        if (capturedLocks[id]) {
            let locks = Object.assign({}, capturedLocks);
            delete locks[id];
            capturedLocks = locks;
            PresetsCache.capturedLocks = locks;
        }
        let next = presets.filter(p => p.id !== id);
        applyPresetsList(next);
        PresetsCache.presets = next;
        PresetsCache.raw = "";
        runPresets(["delete", presetsDir, widgetsDir, presetPath(id)]);
    }

    property bool skipConfirm: false
    readonly property string skipConfirmPath: Caching.stateDir + "/guide/skip_preset_confirm"

    FileView {
        path: presetsTabRoot.skipConfirmPath
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: presetsTabRoot.skipConfirm = text().trim() === "1"
    }

    function requestApply(preset) {
        if (skipConfirm) {
            applyPreset(preset);
        } else {
            confirmPopupLoader.active = true;
            if (confirmPopupLoader.item) confirmPopupLoader.item.openFor(preset);
        }
    }

    function applyPreset(preset) {
        if (preset) preset = (preset.isSystem ? systemPresets : presets).find(p => p.id === preset.id) || preset;
        if (!preset || !preset.settings) return;
        abortAllCaptures();
        let settings = preset.isSystem ? CommunityPresets.mergeSettings(Config.rawSettings || {}, preset.settings) : preset.settings;
        if (preset.isSystem && preset.notificationSound && systemAssetsDir !== "") {
            settings = CommunityPresets.mergeSettings(settings, { "notifications": { "soundFile":systemAssetsDir + "/" + preset.notificationSound } });
        }
        let finalSettings = CommunityPresets.withLocalMachineSettings(CommunityPresets.withInstalledDockApps(settings));
        let installedPlugins = PluginManager.plugins.map(p => p.id);
        for (let id in preset.plugins || {}) {
            if (installedPlugins.indexOf(id) === -1) continue;
            let saved = preset.plugins[id];
            if (!finalSettings.plugins) finalSettings.plugins = {};
            finalSettings.plugins[id] = Object.assign({}, finalSettings.plugins[id], { enabled: saved.enabled, settings: JSON.parse(JSON.stringify(saved.settings)) });
        }
        let runningPlugins = installedPlugins.filter(id => preset.plugins && preset.plugins[id] ? preset.plugins[id].enabled : PluginManager.isActive(id));
        let pluginState = finalSettings.plugins;
        delete finalSettings.plugins;
        finalSettings = CommunityPresets.keepPlugins(finalSettings, runningPlugins);
        if (pluginState !== undefined) finalSettings.plugins = pluginState;
        let missingPlugins = CommunityPresets.missingPlugins(preset);

        let wallEntries = [];
        let walls = preset.wallpapers || {};
        if (preset.wallpaperFile) {
            walls = {};
            Quickshell.screens.forEach(s => walls[s.name] = preset.wallpaperFile);
        }
        for (let scr in walls) {
            let path = walls[scr];
            if (path && Wallpaper.getWallpaperPath(scr) !== path) {
                wallEntries.push({ screen: scr, path: path });
            }
        }

        let widgetEntries = [];
        let widgets = CommunityPresets.keepPlugins(preset.widgets || {}, runningPlugins);
        let snapshot = preset.snapshot || null;
        let snapshotMon = snapshot && snapshot.screen ? String(snapshot.screen).replace(/[^a-zA-Z0-9_-]/g, "_") : "";
        for (let mon in widgets) {
            let list = widgets[mon];
            let screen = mon === snapshotMon ? Quickshell.screens.find(s => s.name.replace(/[^a-zA-Z0-9_-]/g, "_") === mon) : null;
            if (screen) list = CommunityPresets.fitWidgets(list, preset, preset.settings, screen);
            widgetEntries.push({ mon: mon, list: list });
        }

        let lockData = preset.lockscreen || null;

        let settingsChanged = !Config.areEqual(Config.rawSettings, finalSettings);
        let stages = [];
        if (wallEntries.length > 0) {
            stages.push(function() {
                if (settingsChanged) Matugen.suppressAutoGenerate = true;
                for (let i = 0; i < wallEntries.length; i++) {
                    Wallpaper.setWallpaper(wallEntries[i].screen, wallEntries[i].path, "fade");
                }
            });
        }
        if (settingsChanged) {
            stages.push(function() {
                Matugen.suppressAutoGenerate = false;
                Config.replaceSettings(finalSettings);
            });
        }
        if (widgetEntries.length > 0) {
            stages.push(function() {
                for (let i = 0; i < widgetEntries.length; i++) {
                    CommunityPresets.applyWidgets(widgetEntries[i].mon, widgetEntries[i].list);
                }
            });
        }
        if (lockData) {
            stages.push(function() {
                CommunityPresets.applyLockscreen(lockData);
            });
        }
        stages.push(function() { CommunityPresets.notifyMissing(missingPlugins); });
        CommunityPresets.runStaged(stages);
    }

    Process {
        id: systemPresetsProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse(this.text.trim() || "[]");
                    let list = (Array.isArray(res) ? res : []).map(p => Object.assign({}, p, {
                        isSystem: true,
                        wallpaperFile: p.wallpaper ? (presetsTabRoot.systemAssetsDir + "/" + p.wallpaper) : ""
                    }));
                    presetsTabRoot.applySystemPresetsList(list);
                    PresetsCache.systemPresets = list;
                } catch (e) { console.warn("GeneralPresetsTab: parsing system presets failed", e); }
            }
        }
    }

    function finishPresetRun() {
        if (!presetsProc.streamDone || !presetsProc.exitedDone) return;
        let run = presetsProc.activeRun;
        let out = presetsProc.collectedOut;
        presetsProc.activeRun = null;
        presetsProc.streamDone = false;
        presetsProc.exitedDone = false;
        presetsProc.collectedOut = "";
        if (!destroyed && run) {
            if (run.isList && out) {
                if (out !== PresetsCache.raw) {
                    try {
                        let res = JSON.parse(out);
                        let list = Array.isArray(res) ? res : [];
                        applyPresetsList(list);
                        PresetsCache.presets = list;
                        PresetsCache.raw = out;
                        pruneCaches(list);
                    } catch (e) { console.warn("GeneralPresetsTab: parsing presets failed", e); }
                }
            }
            let ps = run.postSave;
            if (ps && captureGen[ps.id] === ps.gen) {
                if (ps.hasSnapshot) {
                    widgetCaptureQueue = widgetCaptureQueue.filter(q => q.id !== ps.id).concat([{ id: ps.id, gen: ps.gen }]);
                } else if (capturingWidgets[ps.id]) {
                    capturingWidgets = setFlag(capturingWidgets, ps.id, false);
                }
                if (ps.lockW > 0 && ps.lockH > 0) {
                    lockCaptureQueue = lockCaptureQueue.filter(q => q.id !== ps.id).concat([{ id: ps.id, width: ps.lockW, height: ps.lockH, gen: ps.gen }]);
                } else if (pendingLockIds[ps.id]) {
                    pendingLockIds = setFlag(pendingLockIds, ps.id, false);
                }
                flushPendingShare(ps.id);
                startBackgroundCaptures();
            }
        }
        if (!destroyed && pendingRuns.length > 0) {
            let next = pendingRuns[0];
            pendingRuns = pendingRuns.slice(1);
            Qt.callLater(() => presetsTabRoot.startProcessRun(next));
        }
    }

    Process {
        id: presetsProc
        running: false
        property var activeRun: null
        property bool streamDone: false
        property bool exitedDone: false
        property string collectedOut: ""
        onExited: {
            presetsProc.exitedDone = true;
            presetsTabRoot.finishPresetRun();
        }
        stdout: StdioCollector {
            onStreamFinished: {
                presetsProc.collectedOut = this.text.trim();
                presetsProc.streamDone = true;
                presetsTabRoot.finishPresetRun();
            }
        }
    }

    onVisibleChanged: {
        if (visible) {
            reloadPresets();
            reloadSystemPresets();
        } else {
            if (savePresetPopupLoader.item) savePresetPopupLoader.item.close();
            if (confirmPopupLoader.item) confirmPopupLoader.item.close();
            if (exportPickerLoader.item) exportPickerLoader.item.close();
            if (importPickerLoader.item) importPickerLoader.item.close();
            copySettingsBtn.reset();
        }
    }

    Loader {
        id: confirmPopupLoader
        active: false
        sourceComponent: ApplyPresetConfirmPopup {
            rootObj: presetsTabRoot.rootObj
            onConfirmed: function(preset, dontShowAgain) {
                if (dontShowAgain) {
                    presetsTabRoot.skipConfirm = true;
                    Quickshell.execDetached(["bash", "-c", "mkdir -p \"$(dirname \"$1\")\" && printf '1\\n' > \"$1\"", "_", presetsTabRoot.skipConfirmPath]);
                }
                presetsTabRoot.applyPreset(preset);
            }
            onClosed: Qt.callLater(function() {
                if (!opened) confirmPopupLoader.active = false;
            })
        }
    }

    Component.onCompleted: {
        Quickshell.execDetached(["mkdir", "-p", presetsDir]);
        applyPresetsList(PresetsCache.presets);
        applySystemPresetsList(PresetsCache.systemPresets);
        if (visible) {
            reloadPresets();
            reloadSystemPresets();
        }
    }

    Component.onDestruction: {
        destroyed = true;
    }

    Process {
        id: exportProc
        running: false
    }

    Loader {
        id: exportPickerLoader
        active: false
        sourceComponent: FilePicker {
            rootObj: presetsTabRoot.rootObj
            titleText: I18n.t("guide.general.presets.export.dialog", "Export preset")
            doneButtonText: I18n.t("guide.general.presets.export.button", "Export")
            nameFilters: ["*.json"]
            onFileSelected: function(filePath, fileName) {
                if (!presetsTabRoot.exportTarget) return;
                let dest = /\.json$/i.test(filePath) ? filePath : filePath + ".json";
                exportProc.command = ["bash", "-c", "jq \"$2\" \"$1\" > \"$3\"", "_", presetsTabRoot.presetDir(presetsTabRoot.exportTarget) + "/" + presetsTabRoot.exportTarget.id + ".json", presetsTabRoot.stripPresetFilter, dest];
                exportProc.running = true;
            }
            onClosed: Qt.callLater(function() {
                if (!opened) exportPickerLoader.active = false;
            })
        }
    }

    Process {
        id: importProc
        onExited: presetsTabRoot.reloadPresets()
    }

    Loader {
        id: importPickerLoader
        active: false
        sourceComponent: FilePicker {
            rootObj: presetsTabRoot.rootObj
            titleText: I18n.t("guide.general.presets.import.picker", "Select preset file")
            nameFilters: ["*.json"]
            onFileSelected: function(filePath, fileName) {
                let path = String(filePath).replace(/^file:\/\//, "");
                importProc.command = ["bash", "-c", "mkdir -p \"$2\" && jq -e \"$3\" \"$1\" > \"$2/.import.tmp\" && mv -f \"$2/.import.tmp\" \"$2/$(basename \"$1\")\"", "_", path, presetsTabRoot.presetsDir, presetsTabRoot.stripPresetFilter];
                importProc.running = true;
            }
            onClosed: Qt.callLater(function() {
                if (!opened) importPickerLoader.active = false;
            })
        }
    }

    Loader {
        id: savePresetPopupLoader
        active: false
        sourceComponent: SaveSettingsPresetPopup {
            rootObj: presetsTabRoot.rootObj
            onSaveRequested: function(presetName) {
                presetsTabRoot.savePreset(presetName);
            }
            onClosed: Qt.callLater(function() {
                if (!opened) savePresetPopupLoader.active = false;
            })
        }
    }

    GuideScrollView {
        rootObj: presetsTabRoot.rootObj

        SettingsRow {
            rootObj: presetsTabRoot.rootObj
            settingId: "presets_save"
            icon: "󰆓"
            title: I18n.t("guide.general.presets.save.title", "Save current setup")
            description: I18n.t("guide.general.presets.save.desc", "Save all settings, widgets, wallpapers and the lock screen as a preset")
            searchKeywords: "presets preset save snapshot profile settings widgets theme wallpaper"

            ClickButton {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitHeight: rootObj.s(32)
                buttonText: I18n.t("guide.general.presets.save.button", "Save preset")
                buttonIcon: "󰐕"
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.crust
                cornerRadius: ThemeBackend.borderRadius
                horizontalPadding: rootObj.s(14)
                iconFontSize: rootObj.s(15)
                textFontSize: rootObj.s(12)
                onTriggered: {
                    presetsTabRoot.reloadPresets();
                    savePresetPopupLoader.active = true;
                    if (savePresetPopupLoader.item) savePresetPopupLoader.item.openPopup();
                }
            }
        }

        SettingsRow {
            rootObj: presetsTabRoot.rootObj
            settingId: "presets_import"
            icon: "󰋺"
            title: I18n.t("guide.general.presets.import.title", "Import and export presets")
            description: I18n.t("guide.general.presets.import.desc", "Add a preset from a JSON file. Use the export button on a preset to save a shareable copy")
            searchKeywords: "presets preset import export file load save share json"

            ClickButton {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitHeight: rootObj.s(32)
                buttonText: I18n.t("guide.general.presets.import.button", "Import")
                buttonIcon: "󰋺"
                accentColor: ThemeBackend.surface0
                textColor: ThemeBackend.text
                cornerRadius: ThemeBackend.borderRadius
                horizontalPadding: rootObj.s(14)
                iconFontSize: rootObj.s(15)
                textFontSize: rootObj.s(12)
                onTriggered: {
                    importPickerLoader.active = true;
                    if (importPickerLoader.item) importPickerLoader.item.openWithOptionalPath("");
                }
            }
        }

        SettingsRow {
            rootObj: presetsTabRoot.rootObj
            settingId: "copy_settings"
            icon: "󰆏"
            title: I18n.t("guide.general.copysettings.title", "Copy settings")
            description: I18n.t("guide.general.copysettings.desc", "Copy configuration JSON to clipboard. This includes sensitive data such as your location and custom paths")
            searchKeywords: "copy export settings json clipboard"

            Item {
                id: copySettingsBtn
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitHeight: rootObj.s(32)
                implicitWidth: Math.ceil(copyBtnIconBox.width + copyBtnRow.spacing + animatedTextWidth + horizontalPadding * 2)

                property bool copied: false
                property real copiedMix: copied ? 1.0 : 0.0
                property real checkProgress: 0.0
                property real checkOpacity: 0.0
                property real checkPop: 1.0
                property real popScale: 1.0
                property real flashOpacity: 0.0
                readonly property real horizontalPadding: rootObj.s(14)
                readonly property string copyLabel: I18n.t("guide.general.copysettings.title", "Copy settings")
                readonly property string copiedLabel: I18n.t("quickactions.calculator.copied", "Copied")
                readonly property color targetAccent: copied ? ThemeBackend.green : ThemeBackend.surface0
                readonly property color targetSurfaceColor: copyBtnMa.pressed ? Qt.darker(targetAccent, 1.24) : (copyBtnMa.containsMouse ? Qt.darker(targetAccent, 1.12) : targetAccent)
                readonly property color targetTextColor: copied ? ThemeBackend.crust : ThemeBackend.text
                readonly property color displayTextColor: (copyBtnGlass.active && (0.2126 * animatedTextColor.r + 0.7152 * animatedTextColor.g + 0.0722 * animatedTextColor.b) < 0.5) ? ThemeBackend.text : animatedTextColor
                property color animatedAccent: targetAccent
                property color animatedSurfaceColor: targetSurfaceColor
                property color animatedTextColor: targetTextColor
                property real animatedTextWidth: Math.ceil(copied ? copiedTextMetrics.advanceWidth : copyTextMetrics.advanceWidth)

                Behavior on copiedMix { NumberAnimation { duration: 340; easing.type: Easing.InOutCubic } }
                Behavior on animatedAccent { ColorAnimation { duration: 320; easing.type: Easing.InOutCubic } }
                Behavior on animatedSurfaceColor { ColorAnimation { duration: 260; easing.type: Easing.InOutCubic } }
                Behavior on animatedTextColor { ColorAnimation { duration: 280; easing.type: Easing.InOutCubic } }
                Behavior on animatedTextWidth { NumberAnimation { duration: 340; easing.type: Easing.OutQuint } }

                activeFocusOnTab: enabled
                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        copySettingsBtn.triggerCopy();
                        event.accepted = true;
                    }
                }

                function reset() {
                    copySequence.stop();
                    copied = false;
                    checkProgress = 0.0;
                    checkOpacity = 0.0;
                    checkPop = 1.0;
                }

                function triggerCopy() {
                    Config.flushWrite();
                    Quickshell.execDetached(["bash", "-c", "wl-copy < \"$1\"", "_", Config.settingsJsonPath]);
                    copyBtnPopAnim.restart();
                    flashOpacity = 0.18;
                    copyBtnFlashAnim.restart();
                    Sounds.playSfx("reusables/clickbutton/click.wav");
                    copySequence.restart();
                }

                TextMetrics {
                    id: copyTextMetrics
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Bold
                    font.pixelSize: rootObj.s(12)
                    text: copySettingsBtn.copyLabel
                }

                TextMetrics {
                    id: copiedTextMetrics
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Bold
                    font.pixelSize: rootObj.s(12)
                    text: copySettingsBtn.copiedLabel
                }

                SequentialAnimation {
                    id: copyBtnPopAnim
                    NumberAnimation { target: copySettingsBtn; property: "popScale"; to: 1.025; duration: 100; easing.type: Easing.OutQuad }
                    NumberAnimation { target: copySettingsBtn; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
                }

                SequentialAnimation {
                    id: copySequence
                    ScriptAction {
                        script: {
                            copySettingsBtn.copied = true;
                            copySettingsBtn.checkProgress = 0.0;
                            copySettingsBtn.checkOpacity = 0.0;
                            copySettingsBtn.checkPop = 0.72;
                        }
                    }
                    PauseAnimation { duration: 85 }
                    ParallelAnimation {
                        NumberAnimation { target: copySettingsBtn; property: "checkOpacity"; from: 0.0; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
                        NumberAnimation { target: copySettingsBtn; property: "checkProgress"; from: 0.0; to: 1.0; duration: 320; easing.type: Easing.OutCubic }
                        NumberAnimation { target: copySettingsBtn; property: "checkPop"; from: 0.72; to: 1.0; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.9 }
                    }
                    PauseAnimation { duration: 1450 }
                    ParallelAnimation {
                        NumberAnimation { target: copySettingsBtn; property: "checkProgress"; to: 0.0; duration: 240; easing.type: Easing.InCubic }
                        NumberAnimation { target: copySettingsBtn; property: "checkOpacity"; to: 0.0; duration: 220; easing.type: Easing.InCubic }
                        NumberAnimation { target: copySettingsBtn; property: "checkPop"; to: 0.8; duration: 220; easing.type: Easing.InQuad }
                    }
                    ScriptAction {
                        script: {
                            copySettingsBtn.copied = false;
                            copySettingsBtn.checkPop = 1.0;
                        }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: ThemeBackend.borderRadius
                    clip: !copyBtnGlass.active
                    color: copyBtnGlass.active ? "transparent" : copySettingsBtn.animatedSurfaceColor
                    scale: (copyBtnMa.pressed ? 0.975 : (copyBtnMa.containsMouse ? 1.015 : 1.0)) * copySettingsBtn.popScale
                    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

                    GlassFill {
                        id: copyBtnGlass
                        anchors.fill: parent
                        shadow: 1
                        radius: ThemeBackend.borderRadius
                        tintColor: copySettingsBtn.animatedAccent
                        press: copyBtnMa.pressed ? 1 : (copyBtnMa.containsMouse ? 0.25 : 0)
                        pulse: Math.min(1, copySettingsBtn.flashOpacity * 2.5)
                        tintAmount: copyBtnMa.pressed ? 0.55 : (copyBtnMa.containsMouse ? 0.42 : (copySettingsBtn.copied ? 0.46 : 0.3))
                        Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                        Behavior on tintAmount { NumberAnimation { duration: 200 } }
                    }

                    RowLayout {
                        id: copyBtnRow
                        layoutDirection: I18n.layoutDirection
                        anchors.centerIn: parent
                        spacing: rootObj.s(8)

                        Item {
                            id: copyBtnIconBox
                            Layout.preferredWidth: rootObj.s(16)
                            Layout.preferredHeight: rootObj.s(16)
                            Layout.alignment: Qt.AlignVCenter

                            Text {
                                anchors.centerIn: parent
                                text: "󰆏"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: rootObj.s(15)
                                color: copySettingsBtn.displayTextColor
                                opacity: Math.max(0.0, 1.0 - copySettingsBtn.copiedMix * 1.45)
                                scale: 1.0 - 0.38 * copySettingsBtn.copiedMix
                                rotation: -35 * copySettingsBtn.copiedMix
                                visible: opacity > 0.001
                            }

                            Canvas {
                                id: checkCanvas
                                anchors.fill: parent
                                antialiasing: true
                                opacity: copySettingsBtn.checkOpacity
                                scale: copySettingsBtn.checkPop
                                visible: opacity > 0.001 && copySettingsBtn.checkProgress > 0.001

                                onPaint: {
                                    let ctx = getContext("2d");
                                    ctx.reset();
                                    let p = copySettingsBtn.checkProgress;
                                    if (p <= 0.001) return;
                                    let w = width;
                                    let h = height;
                                    let x0 = w * 0.16;
                                    let y0 = h * 0.53;
                                    let x1 = w * 0.41;
                                    let y1 = h * 0.77;
                                    let x2 = w * 0.84;
                                    let y2 = h * 0.26;
                                    let split = 0.34;
                                    ctx.strokeStyle = copySettingsBtn.displayTextColor.toString();
                                    ctx.lineWidth = Math.max(1.8, w * 0.14);
                                    ctx.lineCap = "round";
                                    ctx.lineJoin = "round";
                                    ctx.beginPath();
                                    ctx.moveTo(x0, y0);
                                    if (p <= split) {
                                        let t = p / split;
                                        ctx.lineTo(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t);
                                    } else {
                                        let t = Math.min(1.0, (p - split) / (1.0 - split));
                                        ctx.lineTo(x1, y1);
                                        ctx.lineTo(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t);
                                    }
                                    ctx.stroke();
                                }

                                Connections {
                                    target: copySettingsBtn
                                    function onCheckProgressChanged() { checkCanvas.requestPaint(); }
                                    function onDisplayTextColorChanged() { checkCanvas.requestPaint(); }
                                }
                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()
                            }
                        }

                        Item {
                            Layout.preferredWidth: copySettingsBtn.animatedTextWidth
                            Layout.preferredHeight: rootObj.s(20)
                            Layout.alignment: Qt.AlignVCenter
                            clip: true

                            Text {
                                width: parent.width
                                y: (parent.height - height) / 2 - parent.height * 0.45 * copySettingsBtn.copiedMix
                                text: copySettingsBtn.copyLabel
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Bold
                                font.pixelSize: rootObj.s(12)
                                color: copySettingsBtn.displayTextColor
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                opacity: Math.max(0.0, 1.0 - copySettingsBtn.copiedMix)
                                visible: opacity > 0.001
                            }

                            Text {
                                width: parent.width
                                y: (parent.height - height) / 2 + parent.height * 0.45 * (1.0 - copySettingsBtn.copiedMix)
                                text: copySettingsBtn.copiedLabel
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Bold
                                font.pixelSize: rootObj.s(12)
                                color: copySettingsBtn.displayTextColor
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                opacity: copySettingsBtn.copiedMix
                                visible: opacity > 0.001
                            }
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: ThemeBackend.borderRadius
                        color: "#ffffff"
                        opacity: copySettingsBtn.flashOpacity
                        visible: !copyBtnGlass.active && copySettingsBtn.flashOpacity > 0.001
                    }

                    NumberAnimation {
                        id: copyBtnFlashAnim
                        target: copySettingsBtn
                        property: "flashOpacity"
                        to: 0
                        duration: 400
                        easing.type: Easing.OutExpo
                    }
                }

                MouseArea {
                    id: copyBtnMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: copySettingsBtn.triggerCopy()
                }
            }
        }

        Rectangle {
            id: presetsCard
            Layout.fillWidth: true
            implicitHeight: presetsCol.implicitHeight + rootObj.s(24)
            radius: ThemeBackend.borderRadius
            color: presetsCardGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

            GlassFill {
                id: presetsCardGlass
                anchors.fill: parent
                radius: parent.radius
                tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
                tintAmount: 0.25
            }

            Column {
                id: presetsCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: rootObj.s(12)
                spacing: rootObj.s(10)

                readonly property int gridColumns: Math.min(2, Math.max(1, Math.floor(width / rootObj.s(260))))
                readonly property real tileWidth: Math.max(0, (width - rootObj.s(8) * (gridColumns - 1)) / gridColumns)

                Grid {
                    width: parent.width
                    columns: presetsCol.gridColumns
                    rowSpacing: rootObj.s(8)
                    columnSpacing: rootObj.s(8)
                    visible: presetsTabRoot.presets.length > 0

                    Repeater {
                        model: presetsModel
                        delegate: SettingsPresetCard {
                            required property string presetId
                            tab: presetsTabRoot
                            tileWidth: presetsCol.tileWidth
                            modelData: presetsTabRoot.presetsById[presetId] || ({})
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: rootObj.s(40)
                    visible: presetsTabRoot.presets.length === 0

                    Text {
                        anchors.centerIn: parent
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: I18n.t("guide.general.presets.empty", "No presets yet. Save your current setup to create one")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(12)
                        color: ThemeBackend.subtext0
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Qt.alpha(ThemeBackend.surface2, 0.35)
                    visible: presetsTabRoot.presets.length > 0 && presetsTabRoot.systemPresets.length > 0
                }

                Grid {
                    width: parent.width
                    columns: presetsCol.gridColumns
                    rowSpacing: rootObj.s(8)
                    columnSpacing: rootObj.s(8)
                    visible: presetsTabRoot.systemPresets.length > 0

                    Repeater {
                        model: systemPresetsModel
                        delegate: SettingsPresetCard {
                            required property string presetId
                            tab: presetsTabRoot
                            tileWidth: presetsCol.tileWidth
                            modelData: presetsTabRoot.systemPresetsById[presetId] || ({})
                        }
                    }
                }
            }
        }

        PluginCards { page: "presets"; tab: presetsTabRoot }
    }
}
