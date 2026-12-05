import QtQuick
import Quickshell
import Quickshell.Io
import "../"
import "../../"
import "../../reusables"
import "../wallpaper"
import "../../bar"
import "ThemePresetCache.js" as PresetCache

GuideTab {
    id: themeTabRoot

    property var defaultThemeSettings: ({
        "fontFamily": ThemeBackend.fontFamily,
        "borderRadius": ThemeBackend.borderRadius,
        "elementOpacity": 100,
        "blurBackground": false,
        "blurStyle": "blur",
        "christmasDecorations": false,
        "activePreset": "Matugen",
        "matugen": true,
        "mode": "dark",
        "colors": {}
    })

    ConfigSection {
        id: themeCfg
        section: "theme"
        defaults: themeTabRoot.defaultThemeSettings
    }

    ConfigSection {
        id: barCfg
        section: "bar"
    }

    property var christmasBarRestore: ({})

    JsonStateFile {
        id: christmasBarState
        path: Caching.stateDir + "/christmas_bar_restore.json"
        onLoaded: (json) => themeTabRoot.christmasBarRestore = JSON.parse(json) || {}
    }

    readonly property var themeSettings: themeCfg.values
    readonly property string currentFontFamily: themeSettings.fontFamily !== undefined ? String(themeSettings.fontFamily) : ThemeBackend.fontFamily
    readonly property int currentBorderRadius: themeSettings.borderRadius !== undefined ? Number(themeSettings.borderRadius) : ThemeBackend.borderRadius
    readonly property int currentElementOpacity: themeSettings.elementOpacity !== undefined ? Number(themeSettings.elementOpacity) : 100
    readonly property string currentBlurStyle: themeSettings.blurStyle === "liquid" ? "liquid" : "blur"
    readonly property bool currentBlurBackground: themeSettings.blurBackground !== undefined ? Boolean(themeSettings.blurBackground) : false
    readonly property bool currentChristmasDecorations: themeSettings.christmasDecorations === true
    readonly property string currentPreset: themeSettings.activePreset !== undefined ? String(themeSettings.activePreset) : "Matugen"
    readonly property bool useMatugen: themeSettings.matugen !== undefined ? Boolean(themeSettings.matugen) : true
    readonly property string currentMode: themeSettings.mode === "light" ? "light" : "dark"
    readonly property string effectiveMode: useMatugen ? currentMode : Matugen.modeOfColors(themeSettings.colors)

    property var curatedFonts: ThemeBackend.bundledNames
    property var blockedFontPatterns: [".notdef", "cursor", "emoji", "symbol", "pcf"]
    property var availableFonts: []

    function loadAvailableFonts() {
        if (availableFonts.length > 0) return;
        let curated = themeTabRoot.curatedFonts;
        let dedupedCurated = [];
        let seen = new Set();

        for (let i = 0; i < curated.length; i++) {
            let key = curated[i].toLowerCase().trim();
            if (!seen.has(key)) {
                seen.add(key);
                dedupedCurated.push(curated[i]);
            }
        }

        let rest = [];
        let raw = Qt.fontFamilies();
        for (let i = 0; i < raw.length; i++) {
            let name = raw[i];
            let key = name.toLowerCase().trim();

            if (seen.has(key)) continue;

            let blocked = false;
            for (let j = 0; j < themeTabRoot.blockedFontPatterns.length; j++) {
                if (key.indexOf(themeTabRoot.blockedFontPatterns[j]) !== -1) {
                    blocked = true;
                    break;
                }
            }
            if (blocked) continue;

            seen.add(key);
            rest.push(name);
        }
        rest.sort(function(a, b) { return a.localeCompare(b); });
        let combined = dedupedCurated.concat(rest);
        if (themeTabRoot.currentFontFamily && combined.indexOf(themeTabRoot.currentFontFamily) === -1) {
            combined.push(themeTabRoot.currentFontFamily);
        }
        themeTabRoot.availableFonts = combined;
    }

    property var systemPresets: []
    property var userPresets: []
    property string themeSearchText: ""
    property string _lastPresetsStr: ""
    property bool _needsReload: true

    property string selectedLightnessMode: "dark"
    property string selectedColorFamily: "purple"
    property bool _wheelInitialized: false

    readonly property var wheelColorOrder: ["red", "orange", "yellow", "green", "cyan", "blue", "purple", "pink"]

    readonly property var matugenPreset: {
        for (let i = 0; i < themeTabRoot.systemPresets.length; i++) {
            let p = themeTabRoot.systemPresets[i];
            if (p && p.isMatugen === true) return p;
        }
        return {
            name: "Matugen",
            isMatugen: true,
            category: "system",
            colorFamily: "matugen",
            lightnessGroup: "matugen"
        };
    }

    readonly property var wheelCounts: {
        let makeBucket = function() {
            return {
                neutral: 0,
                red: 0,
                orange: 0,
                yellow: 0,
                green: 0,
                cyan: 0,
                blue: 0,
                purple: 0,
                pink: 0,
                total: 0
            };
        };
        let counts = { dark: makeBucket(), light: makeBucket() };
        let addList = function(list) {
            if (!list) return;
            for (let i = 0; i < list.length; i++) {
                let p = list[i];
                if (!p || p.isDivider === true || p.isMatugen === true) continue;
                let mode = p.lightnessGroup === "light" ? "light" : "dark";
                let fam = p.colorFamily || "neutral";
                if (counts[mode][fam] === undefined) fam = "neutral";
                counts[mode][fam] += 1;
                counts[mode].total += 1;
            }
        };
        addList(themeTabRoot.userPresets);
        addList(themeTabRoot.systemPresets);
        return counts;
    }

    function _matchesWheelFilter(p) {
        if (!p || p.isDivider === true || p.isMatugen === true) return false;
        let mode = p.lightnessGroup === "light" ? "light" : "dark";
        let fam = p.colorFamily || "neutral";
        return mode === themeTabRoot.selectedLightnessMode && fam === themeTabRoot.selectedColorFamily;
    }

    function setWheelMode(mode) {
        let m = mode === "light" ? "light" : "dark";
        themeTabRoot.selectedLightnessMode = m;
        let c = themeTabRoot.wheelCounts[m];
        if (!c) return;
        if ((c[themeTabRoot.selectedColorFamily] || 0) === 0) {
            if (c.neutral > 0) {
                themeTabRoot.selectedColorFamily = "neutral";
            } else {
                for (let i = 0; i < themeTabRoot.wheelColorOrder.length; i++) {
                    let fam = themeTabRoot.wheelColorOrder[i];
                    if (c[fam] > 0) {
                        themeTabRoot.selectedColorFamily = fam;
                        break;
                    }
                }
            }
        }
    }

    function setWheelColor(family) {
        themeTabRoot.selectedColorFamily = family || "neutral";
    }

    function syncWheelToActivePreset(force) {
        if (themeTabRoot._wheelInitialized && !force) return;
        if (themeTabRoot.systemPresets.length === 0 && themeTabRoot.userPresets.length === 0) return;

        let active = null;
        if (!themeTabRoot.useMatugen && themeTabRoot.currentPreset && themeTabRoot.currentPreset !== "Matugen") {
            let searchIn = function(list) {
                for (let i = 0; i < list.length; i++) {
                    let p = list[i];
                    if (p && !p.isDivider && !p.isMatugen && p.name === themeTabRoot.currentPreset) return p;
                }
                return null;
            };
            active = searchIn(themeTabRoot.userPresets) || searchIn(themeTabRoot.systemPresets);
        }

        if (active) {
            themeTabRoot.selectedLightnessMode = active.lightnessGroup === "light" ? "light" : "dark";
            themeTabRoot.selectedColorFamily = active.colorFamily || "neutral";
        } else {
            let m = themeTabRoot.currentMode === "light" ? "light" : "dark";
            themeTabRoot.selectedLightnessMode = m;
            let c = themeTabRoot.wheelCounts[m];
            if (m === "light") {
                themeTabRoot.selectedColorFamily = (c && c.neutral > 0) ? "neutral" : "purple";
            } else {
                themeTabRoot.selectedColorFamily = (c && c.purple > 0) ? "purple" : "neutral";
            }
        }
        themeTabRoot._wheelInitialized = true;
    }

    property var filteredUserPresets: {
        let txt = themeSearchText.trim().toLowerCase();
        let res = [];
        for (let i = 0; i < themeTabRoot.userPresets.length; i++) {
            let p = themeTabRoot.userPresets[i];
            if (!p || p.isDivider === true || p.isMatugen === true) continue;
            if (txt !== "") {
                if (p.name && p.name.toLowerCase().indexOf(txt) !== -1) res.push(p);
            } else if (themeTabRoot._matchesWheelFilter(p)) {
                res.push(p);
            }
        }
        return res;
    }

    property var filteredSystemPresets: {
        let txt = themeSearchText.trim().toLowerCase();
        let result = [];
        for (let i = 0; i < themeTabRoot.systemPresets.length; i++) {
            let p = themeTabRoot.systemPresets[i];
            if (!p || p.isDivider === true || p.isMatugen === true) continue;
            if (txt !== "") {
                if (p.name && p.name.toLowerCase().indexOf(txt) !== -1) result.push(p);
            } else if (themeTabRoot._matchesWheelFilter(p)) {
                result.push(p);
            }
        }
        return result;
    }

    readonly property int presetTotal: filteredUserPresets.length + filteredSystemPresets.length
    property int revealedCount: 0

    function restartReveal() {
        themeTabRoot.revealedCount = Math.min(themeTabRoot.presetTotal, 16);
        if (themeTabRoot.revealedCount < themeTabRoot.presetTotal) revealTimer.restart();
        else revealTimer.stop();
    }

    onFilteredUserPresetsChanged: restartReveal()
    onFilteredSystemPresetsChanged: restartReveal()

    FrameAnimation {
        id: revealTimer
        onTriggered: {
            themeTabRoot.revealedCount = Math.min(themeTabRoot.presetTotal, themeTabRoot.revealedCount + 8);
            if (themeTabRoot.revealedCount >= themeTabRoot.presetTotal) revealTimer.stop();
        }
    }

    readonly property var matugenColors: (typeof ThemeBackend !== "undefined" && ThemeBackend.matugenColors) ? ThemeBackend.matugenColors : ({})
    readonly property color prevMatugenBase: (matugenColors && matugenColors.base) ? matugenColors.base : ThemeBackend.base
    readonly property color prevMatugenText: (matugenColors && matugenColors.text) ? matugenColors.text : ThemeBackend.text
    readonly property color prevMatugenBlue: (matugenColors && matugenColors.blue) ? matugenColors.blue : ThemeBackend.blue
    readonly property color prevMatugenMauve: (matugenColors && matugenColors.mauve) ? matugenColors.mauve : ThemeBackend.mauve
    readonly property color prevMatugenPeach: (matugenColors && matugenColors.peach) ? matugenColors.peach : ThemeBackend.peach
    readonly property color prevMatugenGreen: (matugenColors && matugenColors.green) ? matugenColors.green : ThemeBackend.green
    readonly property color prevMatugenRed: (matugenColors && matugenColors.red) ? matugenColors.red : ThemeBackend.red

    property alias currentWallpaperPath: currentWallpaper.path
    property alias wallpaperRevision: currentWallpaper.revision
    property alias isWallpaperVideo: currentWallpaper.isVideo

    CurrentWallpaper { id: currentWallpaper }

    function getSnappedRadius(rawVal) {
        let snapPoints = [0, 2, 4, 8, 10, 16, 24, 32, 48, 52, 58, 64];
        let rounded = Math.round(rawVal);
        let closest = snapPoints[0];
        let minDiff = Math.abs(rounded - snapPoints[0]);
        for (let i = 1; i < snapPoints.length; i++) {
            let diff = Math.abs(rounded - snapPoints[i]);
            if (diff < minDiff) {
                minDiff = diff;
                closest = snapPoints[i];
            }
        }
        if (minDiff <= 2) {
            return closest;
        }
        return rounded;
    }

    Timer {
        id: activateDebounceTimer
        interval: 220
        repeat: false
        onTriggered: {
            currentWallpaper.refresh();
            if (themeTabRoot._needsReload) {
                themeTabRoot._needsReload = false;
                themeTabRoot.reloadThemes();
            }
        }
    }

    function activateTab() {
        themeTabRoot.loadAvailableFonts();
        if (themeTabRoot.systemPresets.length === 0 && PresetCache.systemPresets.length > 0) {
            themeTabRoot._lastPresetsStr = PresetCache.text;
            themeTabRoot.systemPresets = PresetCache.systemPresets;
            themeTabRoot.userPresets = PresetCache.userPresets;
            themeTabRoot.syncWheelToActivePreset(false);
        }
        activateDebounceTimer.restart();
    }

    onVisibleChanged: {
        if (visible) {
            activateTab();
        } else {
            themeCfg.flush();
            activateDebounceTimer.stop();
        }
    }

    function getCardBase(m) { return m.isMatugen ? themeTabRoot.prevMatugenBase : (m.colors && m.colors.base ? m.colors.base : ThemeBackend.base); }
    function getCardText(m) { return m.isMatugen ? themeTabRoot.prevMatugenText : (m.colors && m.colors.text ? m.colors.text : ThemeBackend.text); }
    function getCardSurface(m) { return m.isMatugen ? ((themeTabRoot.matugenColors && themeTabRoot.matugenColors.surface0) ? themeTabRoot.matugenColors.surface0 : ThemeBackend.surface0) : (m.colors && m.colors.surface0 ? m.colors.surface0 : ThemeBackend.surface0); }
    function getCardColor(m, key) {
        let src = m.isMatugen ? themeTabRoot.matugenColors : m.colors;
        return (src && src[key]) ? src[key] : ThemeBackend[key];
    }
    function getCardDots(m) {
        if (m.isMatugen) return [themeTabRoot.prevMatugenBase, themeTabRoot.prevMatugenBlue, themeTabRoot.prevMatugenMauve, themeTabRoot.prevMatugenPeach, themeTabRoot.prevMatugenGreen, themeTabRoot.prevMatugenRed];
        if (m.colors) return [m.colors.text || ThemeBackend.text, m.colors.blue || ThemeBackend.blue, m.colors.mauve || ThemeBackend.mauve, m.colors.peach || ThemeBackend.peach, m.colors.green || ThemeBackend.green, m.colors.red || ThemeBackend.red];
        return [];
    }

    function reloadThemes() {
        themesLoader.running = false;
        themesLoader.running = true;
    }

    Process {
        id: themesLoader
        running: false
        command: {
            let assetsPath = Caching.serpantinumDir ? (Caching.serpantinumDir + "/assets/themes") : "";
            let userPath = Caching.stateDir + "/themes";
            let cachePath = Caching.getCacheDir("themes") + "/theme_sort_cache.json";
            let scriptPath = Caching.qsDir ? (Caching.qsDir + "/guide/theme/theme_sorter.py") : "theme_sorter.py";
            return ["python3", scriptPath, assetsPath, userPath, cachePath];
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let txt = this.text.trim();
                    if (txt === "" || txt === themeTabRoot._lastPresetsStr) return;
                    themeTabRoot._lastPresetsStr = txt;
                    let data = JSON.parse(txt);
                    if (Array.isArray(data) && data.length > 0) {
                        let sys = [];
                        let usr = [];
                        let len = data.length;
                        for (let i = 0; i < len; i++) {
                            let item = data[i];
                            if (item.isCustom === true || item.category === "user") {
                                usr.push(item);
                            } else {
                                sys.push(item);
                            }
                        }
                        let sysStr = JSON.stringify(sys);
                        if (themeTabRoot.systemPresets.length === 0 || sysStr !== PresetCache.systemStr) {
                            themeTabRoot.systemPresets = sys;
                        }
                        themeTabRoot.userPresets = usr;
                        PresetCache.text = txt;
                        PresetCache.systemStr = sysStr;
                        PresetCache.systemPresets = themeTabRoot.systemPresets;
                        PresetCache.userPresets = usr;
                        themeTabRoot.syncWheelToActivePreset(false);
                    }
                } catch(e) {}
            }
        }
    }

    Timer {
        id: reloadThemesTimer
        interval: 150
        repeat: false
        onTriggered: themeTabRoot.reloadThemes()
    }

    Component.onCompleted: {
        themeTabRoot.loadAvailableFonts();
        if (visible) {
            activateTab();
        }
    }

    FileView {
        id: presetWriter
        printErrors: false
        preload: false
    }

    function saveCustomTheme(themeObj) {
        let userPath = Caching.stateDir + "/themes";
        let sanitizeName = themeObj.name.replace(/[^a-zA-Z0-9_\- ]/g, "").trim();
        if (sanitizeName === "") sanitizeName = "CustomTheme";
        themeObj.name = sanitizeName;
        themeObj.isCustom = true;
        themeObj.category = "user";
        if (!themeObj.lightnessGroup) {
            themeObj.lightnessGroup = (typeof Matugen !== "undefined" && typeof Matugen.modeOfColors === "function")
                ? Matugen.modeOfColors(themeObj.colors)
                : "dark";
        }
        if (!themeObj.colorFamily) themeObj.colorFamily = "neutral";
        presetWriter.path = userPath + "/" + sanitizeName + ".json";
        presetWriter.setText(JSON.stringify(themeObj, null, 2) + "\n");

        let arr = themeTabRoot.userPresets.filter(t => t.name !== themeObj.name);
        arr.push(themeObj);
        themeTabRoot.userPresets = arr;
        PresetCache.userPresets = arr;
        themeTabRoot._lastPresetsStr = "";
        themeTabRoot._wheelInitialized = false;
        reloadThemesTimer.restart();
    }

    function deleteCustomTheme(themeName) {
        let userPath = Caching.stateDir + "/themes";
        let sanitizeName = themeName.replace(/[^a-zA-Z0-9_\- ]/g, "").trim();
        let filePath = userPath + "/" + sanitizeName + ".json";
        let escapeBash = function(str) { return String(str).replace(/(["\\$`])/g, '\\$1'); };
        let cmd = "rm -f \"" + escapeBash(filePath) + "\"";
        Quickshell.execDetached(["bash", "-c", cmd]);

        themeTabRoot.userPresets = themeTabRoot.userPresets.filter(t => t.name !== themeName);
        PresetCache.userPresets = themeTabRoot.userPresets;
    }

    function setFontFamily(family) {
        themeCfg.set("fontFamily", family);
    }

    function setBorderRadius(val) {
        themeCfg.set("borderRadius", val);
        if (typeof ThemeBackend !== "undefined") {
            ThemeBackend.reloadColors();
        }
    }

    function setBorderRadiusDebounced(val) {
        themeCfg.setDebounced("borderRadius", val, 250);
    }

    function setElementOpacityDebounced(val) {
        themeCfg.setDebounced("elementOpacity", val, 100);
    }

    function flushThemeSettings() {
        themeCfg.flush();
    }

    function updateBlurBackgroundSetting(val) {
        themeCfg.set("blurBackground", val);
    }

    function updateBlurStyleSetting(val) {
        themeCfg.set("blurStyle", val);
    }

    function updateChristmasDecorationsSetting(val) {
        themeCfg.set("christmasDecorations", val);
        if (val) applyChristmasBarFaces();
        else restoreChristmasBarFaces();
    }

    function applyChristmasBarFaces() {
        let restore = {};
        let patch = {};
        let ids = BarModuleRegistry.moduleIds();
        for (let i = 0; i < ids.length; i++) {
            let t = BarModuleRegistry.types[ids[i]];
            let target = ids[i] === "workspaces" ? "christmas-2" : "christmas";
            if (!t.styleKey || !t.variants || !t.variants[target]) continue;
            let current = BarModuleRegistry.getModuleVariant(ids[i]);
            if (String(current).indexOf("christmas") === 0) continue;
            restore[t.styleKey] = { before: current, applied: target };
            patch[t.styleKey] = target;
        }
        themeTabRoot.christmasBarRestore = restore;
        christmasBarState.save(restore);
        barCfg.setMany(patch);
    }

    function restoreChristmasBarFaces() {
        let restore = themeTabRoot.christmasBarRestore || {};
        let bar = (Config.rawSettings && Config.rawSettings.bar) || {};
        let patch = {};
        let keys = Object.keys(restore);
        for (let i = 0; i < keys.length; i++) {
            let entry = restore[keys[i]];
            if (entry && bar[keys[i]] === entry.applied) patch[keys[i]] = entry.before;
        }
        themeTabRoot.christmasBarRestore = {};
        christmasBarState.save({});
        barCfg.setMany(patch);
    }

    function updateModeSetting(mode) {
        themeCfg.set("mode", mode);
        AppTheming.requestColorSchemeSync();

        let wallpaper = themeTabRoot.currentWallpaperPath || Matugen.lastWallpaper;
        if (wallpaper && wallpaper !== "") {
            Matugen.generate(wallpaper, mode, themeSettings.schemeType);
        }
    }

    function applyPreset(modelData) {
        if (!modelData) return;

        let isMatugen = modelData.isMatugen === true;
        let patch = {
            "activePreset": modelData.name,
            "matugen": isMatugen
        };
        if (!isMatugen) {
            patch.colors = modelData.colors;
        }
        themeCfg.setMany(patch);
        AppTheming.requestColorSchemeSync();

        if (isMatugen) {
            if (typeof ThemeBackend !== "undefined") {
                let applied = (typeof ThemeBackend.applyMatugenColors === "function") && ThemeBackend.applyMatugenColors();
                if (!applied && themeTabRoot.matugenColors && Object.keys(themeTabRoot.matugenColors).length > 0) {
                    ThemeBackend.applyColorObject(themeTabRoot.matugenColors.colors || themeTabRoot.matugenColors);
                }
            }

            if (themeTabRoot.currentWallpaperPath && themeTabRoot.currentWallpaperPath !== "") {
                if (typeof Matugen !== "undefined" && typeof Matugen.generate === "function") {
                    Matugen.generate(themeTabRoot.currentWallpaperPath, themeTabRoot.currentMode, themeSettings.schemeType);
                }
            } else if (typeof ThemeBackend !== "undefined") {
                ThemeBackend.reloadColors();
            }
        } else {
            if (typeof ThemeBackend !== "undefined" && typeof ThemeBackend.applyColorObject === "function") {
                ThemeBackend.applyColorObject(modelData.colors);
            }
            if (typeof Matugen !== "undefined" && typeof Matugen.generateFromStatic === "function") {
                Matugen.generateFromStatic(modelData.colors, themeTabRoot.currentMode);
            }
        }
    }


    property var currentPreviewLoader: null

    Component {
        id: dynamicFontLoaderComp
        FontLoader {}
    }

    Timer {
        id: fontLoadDelay
        interval: 100
        property string targetPath: ""
        onTriggered: {
            if (themeTabRoot.currentPreviewLoader) {
                themeTabRoot.currentPreviewLoader.destroy();
                themeTabRoot.currentPreviewLoader = null;
            }

            if (targetPath !== "") {
                themeTabRoot.currentPreviewLoader = dynamicFontLoaderComp.createObject(themeTabRoot, { source: "file://" + targetPath });
            }

            if (fontPickerLoader.item) fontPickerLoader.item.close();
        }
    }

    Process {
        id: fontInstallProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                let out = this.text.trim();
                if (out !== "") {
                    let idx = out.indexOf('|');
                    if (idx !== -1) {
                        let fName = out.substring(0, idx).trim();
                        let fPath = out.substring(idx + 1).trim();

                        ThemeBackend.scanFonts();

                        themeTabRoot.setFontFamily(fName);

                        if (themeTabRoot.availableFonts.indexOf(fName) === -1) {
                            let arr = themeTabRoot.availableFonts.slice();
                            arr.push(fName);
                            themeTabRoot.availableFonts = arr;
                        }

                        fontLoadDelay.targetPath = fPath;
                        fontLoadDelay.start();
                    }
                }
            }
        }
    }

    function installFont(filePath, fileName) {
        if (!filePath || filePath.trim() === "" || !fileName || fileName.trim() === "") {
            return;
        }

        let userFontsPath = Caching.stateDir + "/fonts";
        let escapeBash = function(str) { return String(str).replace(/(["\\$`])/g, '\\$1'); };

        let script = 
            "D=\"" + escapeBash(userFontsPath) + "\"; " +
            "B=\"" + escapeBash(fileName) + "\"; " +
            "S=\"" + escapeBash(filePath) + "\"; " +
            "mkdir -p \"$D\"; " +
            "if [ ! -f \"$D/$B\" ]; then cp \"$S\" \"$D/$B\"; fi; " +
            "F=\"$D/$B\"; " +
            "FAM=$(fc-query -f \"%{family}\" \"$F\" 2>/dev/null | cut -d, -f1); " +
            "if [ -z \"$FAM\" ]; then FAM=$(basename \"$F\" | sed 's/\\.[^.]*$//'); fi; " +
            "STL=$(fc-query -f \"%{style}\" \"$F\" 2>/dev/null | cut -d, -f1); " +
            "if [ -n \"$STL\" ] && [ \"$STL\" != \"Regular\" ]; then " +
                "echo \"$FAM $STL|$F\"; " +
            "else " +
                "echo \"$FAM|$F\"; " +
            "fi;";

        fontInstallProcess.command = ["bash", "-c", script];
        fontInstallProcess.running = true;
    }

    function openFontPicker() {
        fontPickerLoader.active = true;
        fontPickerLoader.item.openPicker();
    }

    Loader {
        id: fontPickerLoader
        active: false
        sourceComponent: FontPicker {
            rootObj: themeTabRoot.rootObj
            onFontSelected: function(filePath, fileName) {
                if (filePath && filePath.trim() !== "" && fileName && fileName.trim() !== "") {
                    themeTabRoot.installFont(filePath, fileName);
                }
            }
        }
    }
}
