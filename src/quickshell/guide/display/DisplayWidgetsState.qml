import QtQuick
import Quickshell
import Quickshell.Io
import "../"
import "../../"
import "../../reusables"
import "../../widgets"

GuideTab {
    id: displayWidgetsRoot

    ConfigSection {
        id: widgetsCfg
        section: "widgets"
        defaults: ({
            "hideBarInRedactor": true,
            "showDistances": true
        })
    }

    readonly property var widgetsSettings: widgetsCfg.values
    readonly property bool currentHideBarInRedactor: Boolean(widgetsSettings.hideBarInRedactor !== undefined ? widgetsSettings.hideBarInRedactor : true)
    readonly property bool currentShowDistances: Boolean(widgetsSettings.showDistances !== undefined ? widgetsSettings.showDistances : true)
    property int wallpaperRevision: 0

    function updateWidgetsSetting(key, value) {
        widgetsCfg.set(key, value);
    }

    function initialMonitors() {
        if (DisplayCache.widgetMonitors.length > 0) return DisplayCache.widgetMonitors;
        let list = [];
        if (Quickshell.screens) {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                list.push({ name: Quickshell.screens[i].name });
            }
        }
        return list;
    }

    property var monitorsList: initialMonitors()
    property var monitorWidgetsMap: DisplayCache.widgetsMap
    property string widgetsReadKey: ""

    onMonitorWidgetsMapChanged: DisplayCache.widgetsMap = monitorWidgetsMap
    property var systemPresets: []
    property var userPresets: []
    property var availablePresets: []
    property var userPresetsByKey: ({})
    property var userPresetsSigByKey: ({})
    property var systemPresetsByKey: ({})
    property var systemPresetsSigByKey: ({})
    property string lastPresetsJson: ""

    property alias userPresetsModel: userPresetsListModel
    property alias systemPresetsModel: systemPresetsListModel

    ListModel { id: userPresetsListModel }
    ListModel { id: systemPresetsListModel }

    function syncPresetList(model, prevMap, prevSig, list, onMapReady) {
        let arr = Array.isArray(list) ? list : [];
        let nextMap = {};
        let nextSig = {};
        let keys = [];
        let keySet = {};
        let changed = Object.keys(prevMap).length !== arr.length;
        for (let i = 0; i < arr.length; i++) {
            let item = arr[i];
            if (!item) continue;
            let key = String(item.id || item.name || i);
            if (keySet[key]) continue;
            keySet[key] = true;
            keys.push(key);
            let sig = JSON.stringify(item);
            nextSig[key] = sig;
            if (prevSig[key] === sig && prevMap[key]) {
                nextMap[key] = prevMap[key];
            } else {
                nextMap[key] = item;
                changed = true;
            }
        }
        for (let i = model.count - 1; i >= 0; i--) {
            if (!keySet[model.get(i).presetKey]) {
                model.remove(i, 1);
                changed = true;
            }
        }
        if (onMapReady) onMapReady(nextMap, nextSig, changed);
        for (let i = 0; i < keys.length; i++) {
            let key = keys[i];
            if (i < model.count && model.get(i).presetKey === key) continue;
            let found = -1;
            for (let j = i + 1; j < model.count; j++) {
                if (model.get(j).presetKey === key) {
                    found = j;
                    break;
                }
            }
            if (found >= 0) model.move(found, i, 1);
            else model.insert(i, { presetKey: key });
        }
    }

    function applyUserPresetsList(list) {
        let arr = Array.isArray(list) ? list : [];
        userPresets = arr;
        syncPresetList(userPresetsListModel, userPresetsByKey, userPresetsSigByKey, arr, function(nextMap, nextSig, changed) {
            if (changed) {
                userPresetsSigByKey = nextSig;
                userPresetsByKey = nextMap;
            }
        });
    }

    function applySystemPresetsList(list) {
        let arr = Array.isArray(list) ? list : [];
        systemPresets = arr;
        syncPresetList(systemPresetsListModel, systemPresetsByKey, systemPresetsSigByKey, arr, function(nextMap, nextSig, changed) {
            if (changed) {
                systemPresetsSigByKey = nextSig;
                systemPresetsByKey = nextMap;
            }
        });
    }

    function reloadPresets() {
        presetsLoader.running = false;
        presetsLoader.running = true;
    }

    function getScreen(monName) {
        let scr = Compositor.screenByName(monName);
        if (scr) return scr;
        return (Quickshell.screens && Quickshell.screens.length > 0) ? Quickshell.screens[0] : null;
    }

    function getScreenDimensions(monName) {
        let sw = 1920;
        let sh = 1080;
        let scr = getScreen(monName);
        if (scr) {
            if (scr.width > 0) sw = scr.width;
            if (scr.height > 0) sh = scr.height;
        }
        return { w: sw, h: sh };
    }

    function getWallpaperSource(monName) {
        let p = "";
        if (typeof Wallpaper !== "undefined" && Wallpaper.screenWallpaperPaths) {
            if (Wallpaper.screenWallpaperPaths[monName]) {
                p = Wallpaper.screenWallpaperPaths[monName];
            } else {
                let target = String(monName || "").toLowerCase();
                for (let k in Wallpaper.screenWallpaperPaths) {
                    if (String(k).toLowerCase() === target) {
                        p = Wallpaper.screenWallpaperPaths[k];
                        break;
                    }
                }
            }
        }
        let isVid = false;
        if (p) {
            let lp = p.toLowerCase();
            isVid = lp.endsWith(".mp4") || lp.endsWith(".mkv") || lp.endsWith(".mov") || lp.endsWith(".webm");
        }
        let cacheDir = (typeof Caching !== "undefined" && typeof Caching.getCacheDir === "function")
            ? Caching.getCacheDir("wallpaper") : "";
        if (isVid || !p) {
            let monSnap = cacheDir ? (cacheDir + "/current_wallpaper_" + monName + ".png") : "";
            if (monSnap) return "file://" + monSnap;
            let genSnap = cacheDir ? (cacheDir + "/current_wallpaper.png") : "";
            if (genSnap) return "file://" + genSnap;
        }
        if (p) {
            return p.indexOf("://") !== -1 ? p : ("file://" + p);
        }
        return "";
    }

    function resolveDimension(val, screenDim, defVal) {
        if (typeof WidgetRegistry !== "undefined" && typeof WidgetRegistry.resolveDimension === "function") {
            return WidgetRegistry.resolveDimension(val, screenDim, defVal);
        }
        if (typeof val === "string" && val.indexOf("%") !== -1) {
            return (parseFloat(val) / 100) * screenDim;
        }
        let n = parseFloat(val);
        return !isNaN(n) ? n : defVal;
    }

    function resolvePosition(cfg, sw, sh, w, h) {
        if (typeof WidgetRegistry !== "undefined" && typeof WidgetRegistry.resolvePosition === "function") {
            return WidgetRegistry.resolvePosition(cfg, sw, sh, w, h);
        }
        let isStretchW = !!(cfg.stretchWidth || cfg.wStretchWidth);
        let isStretchH = !!(cfg.stretchHeight || cfg.wStretchHeight);
        let anchor = (cfg.anchor || "").toLowerCase().trim();
        let rawX = cfg.x !== undefined ? cfg.x : (cfg.wX !== undefined ? cfg.wX : 0);
        let rawY = cfg.y !== undefined ? cfg.y : (cfg.wY !== undefined ? cfg.wY : 0);
        let x = resolveDimension(rawX, sw, 0);
        let y = resolveDimension(rawY, sh, 0);

        if (isStretchW) x = 0;
        if (isStretchH) y = 0;

        if (!anchor) {
            return { x: x, y: y };
        }

        let resX = isStretchW ? 0 : x;
        let resY = isStretchH ? 0 : y;
        if (!isStretchW) {
            if (anchor.indexOf("right") !== -1) {
                resX = sw - w - x;
            } else if (anchor.indexOf("center") !== -1 && anchor.indexOf("left") === -1) {
                resX = (sw - w) / 2 + x;
            }
        }
        if (!isStretchH) {
            if (anchor.indexOf("bottom") !== -1) {
                resY = sh - h - y;
            } else if (anchor.indexOf("vcenter") !== -1 || (anchor.indexOf("center") !== -1 && anchor.indexOf("top") === -1 && anchor.indexOf("bottom") === -1)) {
                resY = (sh - h) / 2 + y;
            }
        }
        return { x: resX, y: resY };
    }

    function getFaceUrl(type, variant) {
        if (!type) return "";
        let vKey = variant || "";
        if (typeof WidgetRegistry !== "undefined") {
            if (typeof WidgetRegistry.faceFile === "function") {
                let f = WidgetRegistry.faceFile(type, vKey);
                if (f && f !== "") return f;
            }
            if (WidgetRegistry.types && WidgetRegistry.types[type]) {
                let t = WidgetRegistry.types[type];
                let v = (vKey && t.variants && t.variants[vKey]) ? t.variants[vKey] : (t.variants ? t.variants[t.defaultVariant] : null);
                if (v && v.file) {
                    return Qt.resolvedUrl("../../widgets/" + v.file);
                }
            }
        }
        let cap = type.charAt(0).toUpperCase() + type.slice(1);
        return Qt.resolvedUrl("../../widgets/faces/" + cap + "Face.qml");
    }

    Process {
        id: presetsLoader
        running: false
        command: {
            let assetsDir = Caching.serpantinumDir ? (Caching.serpantinumDir + "/assets/widgets") : "";
            let userDir = Caching.stateDir + "/widgets/presets";
            let pyScript =
                "import os, json, glob, sys\n" +
                "assets_d = sys.argv[1]\n" +
                "user_d = sys.argv[2]\n" +
                "dirs = [d for d in [user_d, assets_d] if d and os.path.isdir(d)]\n" +
                "res = []\n" +
                "seen = set()\n" +
                "for d in dirs:\n" +
                "    is_user = (d == user_d)\n" +
                "    for f in sorted(glob.glob(os.path.join(d, '*.json'))):\n" +
                "        base = os.path.splitext(os.path.basename(f))[0]\n" +
                "        if base in seen:\n" +
                "            continue\n" +
                "        try:\n" +
                "            with open(f, 'r', encoding='utf-8') as fp:\n" +
                "                obj = json.load(fp)\n" +
                "            if isinstance(obj, dict):\n" +
                "                obj['id'] = base\n" +
                "                if is_user or obj.get('category') == 'user' or obj.get('isCustom'):\n" +
                "                    obj['isCustom'] = True\n" +
                "                    obj['category'] = 'user'\n" +
                "                else:\n" +
                "                    obj['isCustom'] = False\n" +
                "                    obj['category'] = 'system'\n" +
                "                if not obj.get('name'):\n" +
                "                    obj['name'] = 'widgets.presets.' + base + '.name'\n" +
                "                res.append(obj)\n" +
                "                seen.add(base)\n" +
                "        except Exception:\n" +
                "            pass\n" +
                "print(json.dumps(res))\n";
            return ["python3", "-c", pyScript, assetsDir, userDir];
        }
        stdout: StdioCollector {
            onStreamFinished: {
                let out = this.text.trim();
                if (!out || out === displayWidgetsRoot.lastPresetsJson) return;
                try {
                    let arr = JSON.parse(out);
                    if (Array.isArray(arr) && arr.length > 0) {
                        displayWidgetsRoot.lastPresetsJson = out;
                        displayWidgetsRoot.availablePresets = arr;
                        let sys = [];
                        let usr = [];
                        for (let i = 0; i < arr.length; i++) {
                            let item = arr[i];
                            if (item.isCustom === true || item.category === "user") {
                                usr.push(item);
                            } else {
                                sys.push(item);
                            }
                        }
                        displayWidgetsRoot.applyUserPresetsList(usr);
                        displayWidgetsRoot.applySystemPresetsList(sys);
                    }
                } catch(e) {
                }
            }
        }
    }

    Timer {
        interval: 2500
        repeat: true
        running: displayWidgetsRoot.visible && displayWidgetsRoot.monitorsList.length > 0 && !readWidgetsProcess.running
        onTriggered: displayWidgetsRoot.reloadAllWidgetFiles()
    }

    function widgetProps(item) {
        let props = JSON.parse(JSON.stringify(item || {}));
        return Object.assign(WidgetRegistry.extractProps(props), props.wProps || {});
    }

    function applyWidgetPreset(monName, presetData) {
        if (!monName || !presetData) {
            return;
        }
        let widgetsList = presetData.widgets;
        if (!widgetsList) {
            return;
        }

        let len = widgetsList.length !== undefined ? widgetsList.length : 0;
        let safeM = (monName || "default").replace(/[^a-zA-Z0-9_-]/g, "_");
        let screenDims = displayWidgetsRoot.getScreenDimensions(monName);
        let sw = screenDims.w > 0 ? screenDims.w : 1920;
        let sh = screenDims.h > 0 ? screenDims.h : 1080;
        let formattedList = [];

        for (let i = 0; i < len; i++) {
            let w = widgetsList[i];
            let type = w.type || w.wType || "time";
            let defSize = (typeof WidgetRegistry !== "undefined" && typeof WidgetRegistry.defaultSize === "function")
                ? WidgetRegistry.defaultSize(type)
                : { w: 250, h: 120 };
            let defVariant = (typeof WidgetRegistry !== "undefined" && typeof WidgetRegistry.defaultVariant === "function")
                ? WidgetRegistry.defaultVariant(type)
                : "default";

            let isStretchW = !!(w.stretchWidth || w.wStretchWidth);
            let isStretchH = !!(w.stretchHeight || w.wStretchHeight);

            let rawW = w.w !== undefined ? w.w : (w.width !== undefined ? w.width : (w.wWidth !== undefined ? w.wWidth : defSize.w));
            let rawH = w.h !== undefined ? w.h : (w.height !== undefined ? w.height : (w.wHeight !== undefined ? w.wHeight : defSize.h));
            let resW = isStretchW ? sw : displayWidgetsRoot.resolveDimension(rawW, sw, defSize.w);
            let resH = isStretchH ? sh : displayWidgetsRoot.resolveDimension(rawH, sh, defSize.h);

            let rawX = w.x !== undefined ? w.x : (w.wX !== undefined ? w.wX : 100);
            let rawY = w.y !== undefined ? w.y : (w.wY !== undefined ? w.wY : 100);

            let hasAnchor = !!(w.anchor || w.anchors || w.anchorH || w.anchorV || w.anchorX || w.anchorY || w.horizontalAnchor || w.verticalAnchor || w.hAnchor || w.vAnchor);
            let resPos = hasAnchor
                ? displayWidgetsRoot.resolvePosition(w, sw, sh, resW, resH)
                : { x: displayWidgetsRoot.resolveDimension(rawX, sw, 100), y: displayWidgetsRoot.resolveDimension(rawY, sh, 100) };

            if (isStretchW) resPos.x = 0;
            if (isStretchH) resPos.y = 0;

            formattedList.push(Object.assign(displayWidgetsRoot.widgetProps(w), {
                type: type,
                wType: type,
                wVariant: w.variant || w.wVariant || defVariant,
                anchor: "",
                wX: resPos.x,
                wY: resPos.y,
                wWidth: resW,
                wHeight: resH,
                stretchWidth: isStretchW,
                stretchHeight: isStretchH,
                wOpacity: w.opacity !== undefined ? w.opacity : (w.wOpacity !== undefined ? w.wOpacity : 1.0),
                wRotation: w.rotation !== undefined ? w.rotation : (w.wRotation !== undefined ? w.wRotation : 0),
                wImagePath: w.imagePath || w.wImagePath || "",
                imagePath: w.imagePath || w.wImagePath || "",
                wId: "w_" + Date.now() + "_" + i + "_" + Math.floor(Math.random() * 1000)
            }));
        }

        let m = Object.assign({}, displayWidgetsRoot.monitorWidgetsMap);
        m[monName] = formattedList;
        displayWidgetsRoot.monitorWidgetsMap = m;

        if (formattedList.length > 0) {
            let activeScreen = Quickshell.screens.some(s => WidgetSync.matchesMonitor(monName, s.name));
            if (!activeScreen) {
                Quickshell.execDetached(["bash", "-c",
                    "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$1/layout.json\"",
                    "_", Caching.getStateDir("widgets/" + safeM), JSON.stringify(formattedList)]);
            } else {
                WidgetSync.applyPreset(monName, formattedList, true);
            }
        }
    }

    function deleteWidget(monName, widgetId) {
        if (!widgetId) return;
        let safeM = (monName || "default").replace(/[^a-zA-Z0-9_-]/g, "_");
        let targetId = String(widgetId).trim();
        let curList = (displayWidgetsRoot.monitorWidgetsMap && displayWidgetsRoot.monitorWidgetsMap[monName]) ? displayWidgetsRoot.monitorWidgetsMap[monName] : [];
        let newList = [];
        for (let i = 0; i < curList.length; i++) {
            let item = curList[i];
            let id = String(item.wId || item.id || "").trim();
            if (id !== targetId) {
                newList.push(item);
            }
        }
        let m = Object.assign({}, displayWidgetsRoot.monitorWidgetsMap);
        m[monName] = newList;
        displayWidgetsRoot.monitorWidgetsMap = m;

        WidgetSync.removeWidget(monName, targetId);
    }

    function deleteCustomPreset(presetName) {
        if (!presetName) return;
        let userPath = Caching.stateDir + "/widgets/presets";
        let sanitizeName = String(presetName).replace(/[^a-zA-Z0-9_\- ]/g, "").trim();
        let filePath = userPath + "/" + sanitizeName + ".json";
        let escapeBash = function(str) { return String(str).replace(/(["\\$`])/g, '\\$1'); };
        let cmd = "rm -f \"" + escapeBash(filePath) + "\"";
        Quickshell.execDetached(["bash", "-c", cmd]);

        displayWidgetsRoot.lastPresetsJson = "";
        displayWidgetsRoot.applyUserPresetsList(displayWidgetsRoot.userPresets.filter(p => p.name !== presetName && p.id !== presetName && p.name !== sanitizeName && p.id !== sanitizeName));
        displayWidgetsRoot.availablePresets = displayWidgetsRoot.availablePresets.filter(p => p.name !== presetName && p.id !== presetName && p.name !== sanitizeName && p.id !== sanitizeName);
    }

    FileView {
        id: presetWriter
        printErrors: false
        preload: false
    }

    function saveCustomPreset(presetName, monName, widgetsList) {
        let userPath = Caching.stateDir + "/widgets/presets";
        let sanitizeName = presetName.replace(/[^a-zA-Z0-9_\- ]/g, "").trim();
        if (sanitizeName === "") sanitizeName = "CustomPreset";

        let cleanWidgets = [];
        let list = widgetsList || [];
        for (let i = 0; i < list.length; i++) {
            let item = list[i];
            cleanWidgets.push(Object.assign(displayWidgetsRoot.widgetProps(item), {
                type: item.type || item.wType || "time",
                variant: item.variant || item.wVariant || "default",
                anchor: "",
                x: item.wX !== undefined ? item.wX : (item.x !== undefined ? item.x : 0),
                y: item.wY !== undefined ? item.wY : (item.y !== undefined ? item.y : 0),
                width: item.wWidth !== undefined ? item.wWidth : (item.width !== undefined ? item.width : (item.w !== undefined ? item.w : 250)),
                height: item.wHeight !== undefined ? item.wHeight : (item.height !== undefined ? item.height : (item.h !== undefined ? item.h : 120)),
                stretchWidth: !!(item.stretchWidth || item.wStretchWidth),
                stretchHeight: !!(item.stretchHeight || item.wStretchHeight),
                opacity: item.opacity !== undefined ? item.opacity : (item.wOpacity !== undefined ? item.wOpacity : 1.0),
                rotation: item.rotation !== undefined ? item.rotation : (item.wRotation !== undefined ? item.wRotation : 0),
                imagePath: item.imagePath || item.wImagePath || ""
            }));
        }

        let presetObj = {
            id: sanitizeName,
            name: sanitizeName,
            description: "",
            widgets: cleanWidgets,
            isCustom: true,
            category: "user"
        };

        presetWriter.path = userPath + "/" + sanitizeName + ".json";
        presetWriter.setText(JSON.stringify(presetObj, null, 2) + "\n");

        displayWidgetsRoot.lastPresetsJson = "";
        let uArr = displayWidgetsRoot.userPresets.filter(p => p.id !== presetObj.id);
        uArr.push(presetObj);
        displayWidgetsRoot.applyUserPresetsList(uArr);

        let arr = displayWidgetsRoot.availablePresets.filter(p => p.id !== presetObj.id);
        arr.push(presetObj);
        displayWidgetsRoot.availablePresets = arr;
    }

    Process {
        id: screenDetector
        running: false
        command: ["bash", "-c", Compositor.outputQueryCommand()]
        stdout: StdioCollector {
            onStreamFinished: {
                let out = this.text;
                if (!out) return;
                let list = [];
                try {
                    let data = JSON.parse(out.trim());
                    if (Array.isArray(data)) {
                        for (let i = 0; i < data.length; i++) {
                            let item = data[i];
                            let name = item.name || "";
                            if (name) list.push({ name: name });
                        }
                    } else if (typeof data === "object") {
                        let keys = Object.keys(data);
                        for (let i = 0; i < keys.length; i++) {
                            list.push({ name: keys[i] });
                        }
                    }
                } catch(e) {
                }

                if (list.length === 0 && Quickshell.screens) {
                    for (let i = 0; i < Quickshell.screens.length; i++) {
                        list.push({ name: Quickshell.screens[i].name });
                    }
                }
                let changed = JSON.stringify(list) !== JSON.stringify(displayWidgetsRoot.monitorsList);
                if (changed) {
                    displayWidgetsRoot.monitorsList = list;
                    DisplayCache.widgetMonitors = list;
                }
                if (changed || displayWidgetsRoot.widgetsReadKey !== JSON.stringify(list.map(m => m.name))) {
                    displayWidgetsRoot.reloadAllWidgetFiles();
                }
            }
        }
    }

    function reloadAllWidgetFiles() {
        if (monitorsList.length === 0) {
            displayWidgetsRoot.monitorWidgetsMap = {};
            return;
        }
        let paths = [];
        for (let i = 0; i < monitorsList.length; i++) {
            let mName = monitorsList[i].name;
            let safeM = (mName || "default").replace(/[^a-zA-Z0-9_-]/g, "_");
            paths.push(Caching.getStateDir("widgets/" + safeM) + "/layout.json");
        }
        readWidgetsProcess.exec(paths);
    }

    Process {
        id: readWidgetsProcess
        property var monitorNames: []
        property bool rereadPending: false

        function exec(paths) {
            if (running) {
                rereadPending = true;
                return;
            }
            monitorNames = displayWidgetsRoot.monitorsList.map(m => m.name);
            displayWidgetsRoot.widgetsReadKey = JSON.stringify(monitorNames);

            let script = "";
            for (let i = 0; i < paths.length; i++) {
                script += "echo '___WSPLIT___'; cat '" + paths[i] + "' 2>/dev/null || echo '[]'; ";
            }

            command = ["bash", "-c", script];
            running = true;
        }

        stdout: StdioCollector {
            onStreamFinished: {
                let raw = this.text || "";
                let chunks = raw.split("___WSPLIT___");
                let m = {};
                for (let i = 0; i < readWidgetsProcess.monitorNames.length; i++) {
                    let mon = readWidgetsProcess.monitorNames[i];
                    let txt = (chunks[i + 1] || "[]").trim();
                    try {
                        let arr = JSON.parse(txt);
                        m[mon] = Array.isArray(arr) ? arr : [];
                    } catch (e) {
                        m[mon] = [];
                    }
                }
                if (JSON.stringify(m) !== JSON.stringify(displayWidgetsRoot.monitorWidgetsMap)) {
                    displayWidgetsRoot.monitorWidgetsMap = m;
                }
                if (readWidgetsProcess.rereadPending) {
                    readWidgetsProcess.rereadPending = false;
                    Qt.callLater(displayWidgetsRoot.reloadAllWidgetFiles);
                }
            }
        }
    }

    function openRedactor(mon) {
        WidgetSync.openRedactor(mon || "", "");
        if (rootObj && typeof rootObj.closePopup === "function") {
            rootObj.closePopup();
        } else {
            ShellRouter.close();
        }
    }

    function reloadMonitors() {
        if (screenDetector.running) return;
        screenDetector.running = true;
    }

    Component.onCompleted: {
        if (visible) {
            reloadMonitors();
            reloadAllWidgetFiles();
        }
    }

    onVisibleChanged: {
        if (visible) {
            reloadMonitors();
        } else if (savePresetPopupLoader.item) {
            savePresetPopupLoader.item.close();
        }
    }

    Connections {
        target: WidgetSync

        function onPresetApplied(monitor, widgetsList) {
            let m = Object.assign({}, displayWidgetsRoot.monitorWidgetsMap);
            for (let mon in m) {
                if (WidgetSync.matchesMonitor(mon, monitor)) {
                    m[mon] = widgetsList;
                }
            }
            displayWidgetsRoot.monitorWidgetsMap = m;
        }

        function onPositionChanged(monitor, widgetId, x, y) {
            let m = Object.assign({}, displayWidgetsRoot.monitorWidgetsMap);
            let targetId = String(widgetId).trim();
            for (let mon in m) {
                if (WidgetSync.matchesMonitor(mon, monitor)) {
                    m[mon] = m[mon].map(item => {
                        if (String(item.wId || item.id).trim() === targetId) {
                            let updated = Object.assign({}, item);
                            updated.wX = x;
                            updated.wY = y;
                            return updated;
                        }
                        return item;
                    });
                }
            }
            displayWidgetsRoot.monitorWidgetsMap = m;
        }

        function onGeometryChanged(monitor, widgetId, x, y, w, h, opacity, rotation) {
            let m = Object.assign({}, displayWidgetsRoot.monitorWidgetsMap);
            let targetId = String(widgetId).trim();
            for (let mon in m) {
                if (WidgetSync.matchesMonitor(mon, monitor)) {
                    m[mon] = m[mon].map(item => {
                        if (String(item.wId || item.id).trim() === targetId) {
                            let updated = Object.assign({}, item);
                            updated.wX = x;
                            updated.wY = y;
                            updated.wWidth = w;
                            updated.wHeight = h;
                            if (opacity !== undefined) updated.wOpacity = opacity;
                            if (rotation !== undefined && !isNaN(rotation)) updated.wRotation = rotation;
                            return updated;
                        }
                        return item;
                    });
                }
            }
            displayWidgetsRoot.monitorWidgetsMap = m;
        }

        function onWidgetRemoved(monitor, widgetId) {
            let m = Object.assign({}, displayWidgetsRoot.monitorWidgetsMap);
            let targetId = String(widgetId).trim();
            for (let mon in m) {
                if (WidgetSync.matchesMonitor(mon, monitor)) {
                    m[mon] = m[mon].filter(item => String(item.wId || item.id).trim() !== targetId);
                }
            }
            displayWidgetsRoot.monitorWidgetsMap = m;
        }

        function onWidgetsCleared(monitor) {
            let m = Object.assign({}, displayWidgetsRoot.monitorWidgetsMap);
            for (let mon in m) {
                if (WidgetSync.matchesMonitor(mon, monitor)) {
                    m[mon] = [];
                }
            }
            displayWidgetsRoot.monitorWidgetsMap = m;
        }
    }

    Connections {
        target: typeof Wallpaper !== "undefined" ? Wallpaper : null
        function onWallpaperChanged(screenName, path, transition) {
            displayWidgetsRoot.wallpaperRevision++;
        }
        function onWallpaperCleared(screenName) {
            displayWidgetsRoot.wallpaperRevision++;
        }
    }

    Connections {
        target: rootObj
        function onVisibleChanged() {
            if (rootObj && rootObj.visible && displayWidgetsRoot.visible) {
                displayWidgetsRoot.reloadMonitors();
            }
        }
    }

    function openSavePreset(monName, widgetsList) {
        savePresetPopupLoader.active = true;
        if (savePresetPopupLoader.item) {
            savePresetPopupLoader.item.openForMonitor(monName, widgetsList);
        }
    }

    Loader {
        id: savePresetPopupLoader
        active: false
        sourceComponent: SavePresetPopup {
            rootObj: displayWidgetsRoot.rootObj
            onSaveRequested: function(presetName, monName, widgetsList) {
                displayWidgetsRoot.saveCustomPreset(presetName, monName, widgetsList);
            }
            onClosed: Qt.callLater(function() {
                if (!opened) savePresetPopupLoader.active = false;
            })
        }
    }
}
