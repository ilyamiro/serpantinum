import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../"
import "../reusables"
import "../bar/faces/christmas"
import "../WindowRegistry.js" as WindowRegistry
import "."
import "./SearchProviders.js" as SearchProviders

ShellOverlayWindow {
    id: launcherWindow

    screen: LauncherController.screen

    WlrLayershell.namespace: "qs-applauncher"
    overlayOpen: LauncherController.isVisible
    carveBarHole: true
    barHoleThickness: SurfaceRegistry.barInset
    dismissOnOutsideClick: true
    focusTarget: searchInput
    focusRetryInterval: 60
    maxFocusRetries: 4

    onOutsideClicked: closeLauncher()
    onEscapeDismissed: closeLauncher()

    function closeLauncher() {
        LauncherController.hide();
    }

    readonly property bool isVisible: LauncherController.isVisible
    readonly property bool christmasRunning: Festive.decorations && launcherWindow.visible && container.animProgress > 0.01
    readonly property real panelRadius: container.dynamicCornerRadius
    readonly property real cornerTopLeft: bgCard.topLeftRadius
    readonly property real cornerTopRight: bgCard.topRightRadius
    readonly property real cornerBottomLeft: bgCard.bottomLeftRadius
    readonly property real cornerBottomRight: bgCard.bottomRightRadius
    property int configRevision: 0
    property bool appsLoaded: false
    property bool ranksDirty: false
    property bool _rankFetchNeeded: true
    property string _lastRankText: ""
    property string _lastLauncherConfigJson: ""
    property bool _destroyed: false
    property bool _applyingSavedTab: false
    property real introItems: 0.0
    property int currentTabIndex: 0
    property int selectedAppIndex: 0
    property int selectedEmojiIndex: 0

    readonly property var builtinTabs: [
        { id: "apps", labelKey: "applauncher.tab_applications", fallback: "Applications", placeholderKey: "applauncher.placeholder", placeholderFallback: "Start with > for a command...", debounce: 80, run: q => launcherWindow.executeFilter(q) },
        { id: "files", labelKey: "applauncher.tab_files", fallback: "Files", placeholderKey: "applauncher.placeholder_files", placeholderFallback: "Search files or enter path...", debounce: 80, run: q => launcherWindow.executeFileSearch(q) },
        { id: "emojis", labelKey: "applauncher.tab_emojis", fallback: "Emojis", placeholderKey: "applauncher.placeholder_emojis", placeholderFallback: "Search emojis by name or keyword...", debounce: 60, run: q => launcherWindow.executeEmojiFilter(q) },
        { id: "windows", labelKey: "applauncher.tab_windows", fallback: "Windows", placeholderKey: "applauncher.placeholder_windows", placeholderFallback: "Search open windows...", debounce: 60, run: q => launcherWindow.executeWindowFilter(q) }
    ]
    readonly property var pluginTabs: PluginManager.launcherProviders.filter(p => p.tab).map(p => ({ id: p.key, title: p.name, placeholder: p.placeholder, debounce: 80, run: q => launcherWindow.showPluginItems([], { "text": q, "providers": [p], "limit": 200 }) }))
    readonly property var tabs: pluginTabs.length === 0 ? builtinTabs : builtinTabs.concat(pluginTabs)
    property string currentTabId: "apps"

    onTabsChanged: {
        let idx = Math.max(0, tabs.findIndex(t => t.id === currentTabId));
        if (idx !== currentTabIndex) currentTabIndex = idx;
        else if (isVisible && idx >= builtinTabs.length) runCurrentTabFilter(searchInput.text);
    }

    readonly property var activeTab: tabs[currentTabIndex] || tabs[0]
    readonly property var tabTitles: {
        let _lang = I18n.currentLang;
        return tabs.map(t => t.title || I18n.t(t.labelKey, t.fallback));
    }

    function runCurrentTabFilter(query) {
        let tab = tabs[currentTabIndex] || tabs[0];
        if (tab && typeof tab.run === "function") tab.run(query);
    }

    function scheduleCurrentTabFilter(query) {
        launcherWindow.pendingQuery = query;
        let tab = tabs[currentTabIndex] || tabs[0];
        filterDebounceTimer.interval = tab ? tab.debounce : 80;
        filterDebounceTimer.restart();
    }

    property string _lastSavedTab: ""

    function saveLastTab() {
        let next = currentTabIndex < builtinTabs.length ? String(currentTabIndex) : currentTabId;
        if (lastTabWatcher.path !== "" && next !== launcherWindow._lastSavedTab) {
            launcherWindow._lastSavedTab = next;
            lastTabWatcher.setText(next + "\n");
        }
    }

    onCurrentTabIndexChanged: {
        currentTabId = tabs[currentTabIndex].id;
        if (tabSwitch.currentIndex !== currentTabIndex) {
            tabSwitch.currentIndex = currentTabIndex;
        }
        if (_applyingSavedTab) return;
        saveLastTab();
        runCurrentTabFilter(searchInput.text);
        launcherWindow.grabInputFocus();
    }

    FileView {
        id: lastTabWatcher
        path: (typeof Caching.getCacheDir === "function") ? (Caching.getCacheDir("launcher") + "/last_tab.txt") : ""
        watchChanges: true
        blockLoading: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            if (launcherWindow._destroyed) return;
            let prev = launcherWindow.currentTabIndex;
            launcherWindow.applySavedTab();
            if (launcherWindow.isVisible && launcherWindow.currentTabIndex !== prev) {
                launcherWindow.runCurrentTabFilter(searchInput.text);
            }
        }
    }

    function applySavedTab() {
        try {
            let val = lastTabWatcher.text().trim();
            if (val !== "") {
                let idx = val.indexOf("p:") === 0 ? tabs.findIndex(t => t.id === val) : parseInt(val);
                if (!isNaN(idx) && idx >= 0 && (idx < builtinTabs.length || tabs[idx]?.id === val)) {
                    launcherWindow._lastSavedTab = val;
                    launcherWindow._applyingSavedTab = true;
                    launcherWindow.currentTabIndex = idx;
                    tabSwitch.currentIndex = idx;
                    launcherWindow._applyingSavedTab = false;
                }
            }
        } catch(e) {
            launcherWindow._applyingSavedTab = false;
        }
    }

    function getItemProgress(idx) {
        if (introItems >= 1.0) return 1.0;
        if (introItems <= 0.0) return 0.0;
        let start = Math.min(idx, 10) * 0.04;
        let p = Math.min(1.0, Math.max(0.0, (introItems - start) / 0.42));
        if (p <= 0.0) return 0.0;
        if (p >= 1.0) return 1.0;
        let c1 = 0.85;
        let c3 = c1 + 1;
        return 1 + c3 * Math.pow(p - 1, 3) + c1 * Math.pow(p - 1, 2);
    }

    function getItemOpacity(idx) {
        if (introItems >= 1.0) return 1.0;
        if (introItems <= 0.0) return 0.0;
        let start = Math.min(idx, 10) * 0.04;
        let p = Math.min(1.0, Math.max(0.0, (introItems - start) / 0.28));
        return p;
    }

    function restartItemsIntro() {
        itemsIntroSequence.restart();
        introItems = 0.0;
    }

    SequentialAnimation {
        id: itemsIntroSequence
        running: false
        PauseAnimation { duration: 60 }
        NumberAnimation {
            target: launcherWindow
            property: "introItems"
            from: 0.0
            to: 1.0
            duration: 520
            easing.type: Easing.Linear
        }
    }

    Component.onCompleted: {
        if (Config.rawSettings) {
            _lastLauncherConfigJson = JSON.stringify(Config.rawSettings.launcher || null);
        }
        if (!isVisible) {
            if (smartRanking) {
                _rankFetchNeeded = false;
                rankFetcher.running = true;
            }
            loadApps();
            appsLoaded = true;
        }
    }

    Component.onDestruction: {
        _destroyed = true;
    }

    Connections {
        target: Config
        function onSettingsLoaded() {
            let nextJson = JSON.stringify((Config.rawSettings && Config.rawSettings.launcher) ? Config.rawSettings.launcher : null);
            if (nextJson !== launcherWindow._lastLauncherConfigJson) {
                if (launcherWindow.isVisible) LauncherController.hide();
                launcherWindow._lastLauncherConfigJson = nextJson;
                launcherWindow.configRevision++;
            }
        }
    }

    Connections {
        target: I18n
        function onLanguageChanged() {
            if (launcherWindow.isVisible) {
                launcherWindow.loadApps();
                launcherWindow.runCurrentTabFilter(searchInput.text);
            } else {
                launcherWindow.appsLoaded = false;
            }
        }
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            if (launcherWindow.isVisible) {
                launcherWindow.loadApps();
                if (launcherWindow.currentTabIndex === 0) {
                    launcherWindow.executeFilter(searchInput.text);
                }
            } else {
                launcherWindow.appsLoaded = false;
            }
        }
    }

    Connections {
        target: DesktopEntries.applications ? DesktopEntries.applications : null
        function onValuesChanged() {
            if (launcherWindow.isVisible) {
                launcherWindow.loadApps();
                if (launcherWindow.currentTabIndex === 0) {
                    launcherWindow.executeFilter(searchInput.text);
                }
            } else {
                launcherWindow.appsLoaded = false;
            }
        }
    }

    property var defaultLauncherSettings: ({
        "position": "top",
        "width": 600,
        "itemCount": 6,
        "terminalCommand": "kitty -e",
        "smartRanking": true,
        "searchProvider": "google",
        "appLayout": "list",
        "gridShowNames": true,
        "gridRows": 3,
        "gridColumns": 5
    })

    property var rawLauncherSettings: {
        let dummy = configRevision;
        if (Config.rawSettings && Config.rawSettings.launcher) {
            return Config.rawSettings.launcher;
        }
        if (typeof Config.getSetting === "function") {
            return Config.getSetting("launcher", defaultLauncherSettings);
        }
        return defaultLauncherSettings;
    }

    property string launcherPosition: (rawLauncherSettings && rawLauncherSettings.position !== undefined) ? rawLauncherSettings.position : "top"
    property real customWidth: (rawLauncherSettings && rawLauncherSettings.width !== undefined && !isNaN(rawLauncherSettings.width) && rawLauncherSettings.width > 0) ? rawLauncherSettings.width : 600
    property int customItemCount: (rawLauncherSettings && rawLauncherSettings.itemCount !== undefined && !isNaN(rawLauncherSettings.itemCount) && rawLauncherSettings.itemCount > 0) ? rawLauncherSettings.itemCount : 6
    property string terminalCommand: (rawLauncherSettings && rawLauncherSettings.terminalCommand !== undefined) ? rawLauncherSettings.terminalCommand : "kitty -e"
    property string searchProvider: (rawLauncherSettings && rawLauncherSettings.searchProvider !== undefined) ? rawLauncherSettings.searchProvider : SearchProviders.DEFAULT_ID
    property bool smartRanking: (rawLauncherSettings && rawLauncherSettings.smartRanking !== undefined) ? rawLauncherSettings.smartRanking : true
    property string appLayout: (rawLauncherSettings && rawLauncherSettings.appLayout !== undefined) ? rawLauncherSettings.appLayout : "list"
    property bool gridShowNames: (rawLauncherSettings && rawLauncherSettings.gridShowNames !== undefined) ? rawLauncherSettings.gridShowNames : true
    property int gridRows: (rawLauncherSettings && rawLauncherSettings.gridRows !== undefined && !isNaN(rawLauncherSettings.gridRows) && rawLauncherSettings.gridRows > 0) ? rawLauncherSettings.gridRows : 3
    property int gridColumns: (rawLauncherSettings && rawLauncherSettings.gridColumns !== undefined && !isNaN(rawLauncherSettings.gridColumns) && rawLauncherSettings.gridColumns > 0) ? rawLauncherSettings.gridColumns : 5
    property bool specialQuery: false
    readonly property bool appGridActive: appLayout === "grid" && currentTabIndex === 0 && !specialQuery
    readonly property real appGridCellHeight: gridShowNames ? s(80) : s(60)

    onSmartRankingChanged: {
        if (launcherWindow.isVisible) {
            loadApps();
            if (launcherWindow.currentTabIndex === 0) {
                executeFilter(searchInput.text);
            }
        } else {
            launcherWindow.appsLoaded = false;
        }
    }

    readonly property string barStyle: SurfaceRegistry.barStyle
    readonly property string barPosition: SurfaceRegistry.barPosition
    readonly property bool barAutohide: SurfaceRegistry.barAutohide
    readonly property real barHeight: Math.round(s(SurfaceRegistry.barRawHeight))
    readonly property real barInset: SurfaceRegistry.barInset

    readonly property bool isBarAttachable: SurfaceRegistry.isSolidBar || SurfaceRegistry.isFillBar
    readonly property bool barMatchesLauncher: isBarAttachable && (attachEdge === barPosition) && !isBarEffectivelyHidden

    property string attachEdge: launcherPosition
    property bool isSideAttached: attachEdge === "left" || attachEdge === "right"
    property bool isCentered: attachEdge === "center"

    onAttachEdgeChanged: {
        if (mountedReady) LauncherController.hide();
    }

    onBarStyleChanged: {
        if (mountedReady) LauncherController.hide();
    }

    onBarPositionChanged: {
        if (mountedReady) LauncherController.hide();
    }

    property real cornerRadius: ThemeBackend.borderRadius <= 16 ? ThemeBackend.borderRadius * 2 : Math.min(32, 32 - 16 * Math.exp(-(ThemeBackend.borderRadius - 16) / 12))
    property real outerCornerRadius: cornerRadius

    property real baseLauncherWidth: s(customWidth)
    property real collapsedCenterHeight: s(110)

    property real targetLauncherHeight: {
        let headerH = s(36) + s(28) + s(8) + s(28);
        if (currentTabIndex === 2) {
            let totalRows = Math.ceil(emojiTargetCount / 5);
            if (totalRows <= 0) {
                return headerH;
            }
            return headerH + s(8) + (Math.min(totalRows, customItemCount) * s(60));
        }
        if (appGridActive) {
            let gridTotalRows = Math.ceil(appModel.count / gridColumns);
            if (gridTotalRows <= 0) {
                return headerH;
            }
            return headerH + s(8) + (Math.min(gridTotalRows, gridRows) * appGridCellHeight);
        }
        let count = Math.min(appModel.count, customItemCount);
        if (count <= 0) {
            return headerH;
        }
        return headerH + s(8) + (count * s(48));
    }

    property real animatedLauncherHeight: targetLauncherHeight
    onAnimatedLauncherHeightChanged: {
        if (ThemeBackend.liquidGlass && launcherSurface.backdrop) {
            launcherSurface.backdrop.pokeTrack();
        }
    }
    Behavior on animatedLauncherHeight {
        enabled: launcherWindow.visible
        NumberAnimation {
            duration: 250
            easing.type: Easing.OutCubic
        }
    }

    visible: launcherReveal.active

    property var allApps: []
    readonly property var usageRanks: LauncherController.usageRanks || ({ "focus": {}, "launch": {}, "context": {} })
    property bool isKeyboardNav: false
    property string pendingQuery: ""

    function makeItem(kind, name, description, icon, fontIcon, score, payload) {
        return {
            kind: kind,
            payload: payload || "",
            name: name || "",
            description: description || "",
            icon: icon || "",
            fontIcon: fontIcon || "",
            score: score || 0
        };
    }

    function grabInputFocus() {
        launcherWindow.acquireFocus();
    }

    Process {
        id: rankFetcher
        running: false
        command: ["serpantinum-core", "launcher", "rank"]

        stdout: StdioCollector {
            onStreamFinished: {
                if (launcherWindow._destroyed) return;
                try {
                    let raw = this.text ? this.text.trim() : "";
                    if (raw.length === 0 || raw === launcherWindow._lastRankText) return;
                    launcherWindow._lastRankText = raw;
                    let firstRanks = !LauncherController.usageRanks;
                    LauncherController.usageRanks = JSON.parse(raw);
                    if (firstRanks || !launcherWindow.isVisible || appModel.count === 0) {
                        launcherWindow.loadApps();
                        launcherWindow.appsLoaded = true;
                        launcherWindow.ranksDirty = false;
                        if (launcherWindow.isVisible && launcherWindow.currentTabIndex === 0) {
                            launcherWindow.executeFilter(searchInput.text);
                        }
                    } else {
                        launcherWindow.ranksDirty = true;
                    }
                } catch (e) { console.warn("Launcher: applying app list failed", e); }
            }
        }
    }


    Process {
        id: fileSearchProcess
        running: false
        command: []

        stdout: StdioCollector {
            onStreamFinished: {
                if (launcherWindow._destroyed) return;
                try {
                    if (this.text && this.text.trim().length > 0) {
                        let parsed = JSON.parse(this.text);
                        let items = [];
                        for (let i = 0; i < parsed.length; i++) {
                            let p = parsed[i];
                            items.push(launcherWindow.makeItem(
                                "file",
                                p.name,
                                p.path,
                                "",
                                launcherWindow.getFileFontIcon(p.name, p.isDir),
                                0,
                                p.path
                            ));
                        }
                        if (launcherWindow.currentTabIndex === 1) {
                            launcherWindow.applyModelItems(items);
                        }
                    } else if (launcherWindow.currentTabIndex === 1) {
                        launcherWindow.applyModelItems([]);
                    }
                } catch (e) { console.warn("Launcher: applying clipboard list failed", e); }
            }
        }
    }

    readonly property var _fileExtIcons: ({
        "png": "󰋩", "jpg": "󰋩", "jpeg": "󰋩", "webp": "󰋩", "gif": "󰋩", "svg": "󰋩",
        "mp4": "󰕧", "mkv": "󰕧", "webm": "󰕧", "avi": "󰕧", "mov": "󰕧",
        "mp3": "󰎆", "wav": "󰎆", "flac": "󰎆", "ogg": "󰎆", "m4a": "󰎆",
        "zip": "󰛫", "tar": "󰛫", "gz": "󰛫", "xz": "󰛫", "7z": "󰛫", "rar": "󰛫", "bz2": "󰛫",
        "pdf": "󰈦",
        "js": "󰅩", "ts": "󰅩", "qml": "󰅩", "py": "󰅩", "sh": "󰅩", "rs": "󰅩", "c": "󰅩", "cpp": "󰅩", "h": "󰅩", "json": "󰅩", "html": "󰅩", "css": "󰅩", "nix": "󰅩",
        "txt": "󰈙", "md": "󰈙", "doc": "󰈙", "docx": "󰈙", "odt": "󰈙"
    })

    function getFileFontIcon(name, isDir) {
        if (isDir) return "󰉋";
        let dot = name.lastIndexOf(".");
        if (dot === -1) return "󰈔";
        let ext = name.substring(dot + 1).toLowerCase();
        return _fileExtIcons[ext] || "󰈔";
    }

    Timer {
        id: keyboardNavTimer
        interval: 500
        repeat: false
        onTriggered: {
            launcherWindow.isKeyboardNav = false;
        }
    }

    Timer {
        id: filterDebounceTimer
        interval: 80
        repeat: false
        onTriggered: {
            launcherWindow.runCurrentTabFilter(launcherWindow.pendingQuery);
        }
    }

    function applyVisibleState() {
        if (isVisible) {
            launcherWindow.applySavedTab();
            tabSwitch.currentIndex = launcherWindow.currentTabIndex;
            restartItemsIntro();
            if (!launcherWindow.appsLoaded || launcherWindow.ranksDirty) {
                launcherWindow.loadApps();
                launcherWindow.appsLoaded = true;
                launcherWindow.ranksDirty = false;
            }
            if (searchInput.text !== "") {
                searchInput.clear();
            }
            filterDebounceTimer.stop();
            runCurrentTabFilter("");
            if (launcherWindow.smartRanking && launcherWindow._rankFetchNeeded && !rankFetcher.running) {
                launcherWindow._rankFetchNeeded = false;
                rankFetcher.running = true;
            }
            launcherWindow.acquireFocus();
        } else {
            launcherWindow._rankFetchNeeded = true;
            itemsIntroSequence.stop();
            filterDebounceTimer.stop();
            launcherWindow.stopFocusAcquire();
            keyboardNavTimer.stop();
            searchInput.releaseFocus();
            if (fileSearchProcess.running) {
                fileSearchProcess.running = false;
            }
        }
    }

    onVisibleChanged: {
        if (!visible && !isVisible) {
            introItems = 0.0;
            if (emojiModel.count > 0) {
                emojiModel.clear();
            }
            lastEmojiQuery = "\0";
            emojiTargetCount = 0;
            Qt.callLater(function() {
                if (!launcherWindow._destroyed && !launcherWindow.visible) gc();
            });
        }
    }

    onIsVisibleChanged: {
        if (mountedReady) applyVisibleState();
    }

    onMountedReadyChanged: {
        if (mountedReady && launcherWindow.isVisible) applyVisibleState();
    }

    function normalizeDecimalCommas(expr) {
        let out = "";
        let parens = [];
        for (let i = 0; i < expr.length; i++) {
            let ch = expr[i];
            if (ch === "(") {
                parens.push({ isPow: /pow\s*$/i.test(expr.substring(0, i)), commas: 0 });
            } else if (ch === ")") {
                parens.pop();
            } else if (ch === ",") {
                let top = parens.length > 0 ? parens[parens.length - 1] : null;
                if (top && top.isPow) {
                    if (++top.commas > 1) return null;
                    out += ch;
                    continue;
                }
                if (/\d/.test(expr[i - 1] || "") && /\d/.test(expr[i + 1] || "")) {
                    out += ".";
                    continue;
                }
                return null;
            }
            out += ch;
        }
        return out;
    }

    function evaluateMath(expr) {
        if (!expr) return null;
        let trimmed = expr.trim();
        if (trimmed.length === 0 || trimmed.startsWith(">")) return null;

        let normalized = normalizeDecimalCommas(trimmed);
        if (normalized === null) return null;

        let parsed = normalized
            .replace(/×/g, "*")
            .replace(/÷/g, "/")
            .replace(/\bpi\b/gi, "Math.PI")
            .replace(/\be\b/gi, "Math.E")
            .replace(/\bsqrt\b/gi, "Math.sqrt")
            .replace(/\bsin\b/gi, "Math.sin")
            .replace(/\bcos\b/gi, "Math.cos")
            .replace(/\btan\b/gi, "Math.tan")
            .replace(/\babs\b/gi, "Math.abs")
            .replace(/\blog\b/gi, "Math.log")
            .replace(/\bpow\b/gi, "Math.pow")
            .replace(/\^/g, "**");

        let testStr = parsed.replace(/Math\.(PI|E|sqrt|sin|cos|tan|abs|log|pow)/g, "");
        if (!/^[\d\s\+\-\*\/\%\(\)\.\,]+$/.test(testStr)) {
            return null;
        }

        if (!/[\+\-\*\/\%\^]/.test(trimmed) && !/\b(sqrt|sin|cos|tan|abs|log|pow|pi|e)\b/i.test(trimmed)) {
            return null;
        }

        try {
            let res = Function('"use strict"; return (' + parsed + ')')();
            if (typeof res === "number" && !isNaN(res) && isFinite(res)) {
                return Number(Math.round(res * 1e12) / 1e12).toString();
            }
        } catch (e) {
            return null;
        }
        return null;
    }

    function loadApps() {
        let arr = [];

        if (DesktopEntries.applications && DesktopEntries.applications.values) {
            let entries = DesktopEntries.applications.values;
            for (let i = 0; i < entries.length; i++) {
                let e = entries[i];
                if (e.noDisplay) continue;

                let score = 0;
                if (launcherWindow.smartRanking) {
                    let wmclassLower = (e.startupClass || "").toLowerCase();
                    let idLower = e.id.toLowerCase();
                    let baseName = idLower.endsWith(".desktop") ? idLower.slice(0, -8) : idLower;
                    let appNameLower = (e.name || "").toLowerCase();

                    let f_score = usageRanks.focus[wmclassLower] || 0;
                    if (f_score === 0) f_score = usageRanks.focus[baseName] || 0;
                    if (f_score === 0) f_score = usageRanks.focus[appNameLower] || 0;

                    let l_score = usageRanks.launch[e.name] || 0;

                    let c_score = (usageRanks.context && usageRanks.context[wmclassLower]) || 0;
                    if (c_score === 0) c_score = (usageRanks.context && usageRanks.context[baseName]) || 0;
                    if (c_score === 0) c_score = (usageRanks.context && usageRanks.context[appNameLower]) || 0;

                    score = f_score + l_score + (0.5 * c_score);
                }

                arr.push({
                    kind: "app",
                    payload: e.id,
                    name: e.name,
                    nameLower: (e.name || "").toLowerCase(),
                    description: e.comment || "",
                    descLower: (e.comment || "").toLowerCase(),
                    searchTerms: [e.genericName || ""].concat(e.keywords || []).join(" ").toLowerCase(),
                    icon: e.icon || "",
                    fontIcon: "",
                    score: score
                });
            }
        }

        let widgetList = (typeof WindowRegistry !== "undefined" && WindowRegistry.getWidgetLauncherEntries)
            ? WindowRegistry.getWidgetLauncherEntries(I18n)
            : [];

        for (let j = 0; j < widgetList.length; j++) {
            let w = widgetList[j];
            let wScore = 0;
            if (launcherWindow.smartRanking) {
                wScore = (usageRanks.launch && (usageRanks.launch[w.id] || usageRanks.launch[w.name] || usageRanks.launch["qs-widget-" + w.id])) || 0;
            }
            arr.push({
                kind: "widget",
                payload: w.id,
                name: w.name,
                nameLower: (w.name || "").toLowerCase(),
                description: w.description || "",
                descLower: (w.description || "").toLowerCase(),
                searchTerms: "",
                icon: w.icon || "",
                fontIcon: w.fontIcon || "",
                score: wScore
            });
        }

        arr.sort(function(a, b) {
            if (launcherWindow.smartRanking && a.score !== b.score) {
                return b.score - a.score;
            }
            return a.name.localeCompare(b.name);
        });

        let unique = {};
        let finalArr = [];
        for (let i = 0; i < arr.length; i++) {
            if (!unique[arr[i].name]) {
                unique[arr[i].name] = true;
                finalArr.push(arr[i]);
            }
        }

        launcherWindow.allApps = finalArr;
    }

    ListModel {
        id: appModel
    }

    ListModel {
        id: emojiModel
    }

    property var emojiSearch: null
    property bool emojiFilterPending: false
    property int emojiTargetCount: 0
    property string lastEmojiQuery: "\0"

    function ensureEmojiSearch() {
        if (emojiSearch) return emojiSearch;
        let comp = Qt.createComponent(Qt.resolvedUrl("EmojiSearch.qml"));
        if (comp.status === Component.Ready) {
            emojiSearch = comp.createObject(launcherWindow);
        } else {
            console.warn("Failed to load emoji search:", comp.errorString());
        }
        return emojiSearch;
    }

    function executeEmojiFilter(query) {
        launcherWindow.isKeyboardNav = false;
        if (keyboardNavTimer.running) keyboardNavTimer.stop();

        let normalizedQuery = query ? query.trim() : "";
        let search = ensureEmojiSearch();
        if (!search) {
            emojiFilterPending = true;
            return;
        }
        emojiFilterPending = false;

        if (normalizedQuery === lastEmojiQuery && emojiModel.count === emojiTargetCount) {
            if (emojiGridLoader.item) emojiGridLoader.item.resetScroll();
            launcherWindow.selectedEmojiIndex = emojiModel.count > 0 ? 0 : -1;
            return;
        }

        let results = search.search(normalizedQuery, 150);
        applyEmojiModelItems(results, normalizedQuery);
    }

    function applyEmojiModelItems(filtered, normalizedQuery) {
        emojiTargetCount = filtered.length;
        lastEmojiQuery = normalizedQuery;

        let minCount = Math.min(emojiModel.count, filtered.length);
        for (let i = 0; i < minCount; i++) {
            let cur = emojiModel.get(i);
            let target = filtered[i];
            if (cur.emoji !== target.emoji || cur.name !== target.name) {
                emojiModel.set(i, {
                    emoji: target.emoji,
                    name: target.name
                });
            }
        }

        if (emojiModel.count > filtered.length) {
            emojiModel.remove(filtered.length, emojiModel.count - filtered.length);
        } else if (emojiModel.count < filtered.length) {
            for (let i = emojiModel.count; i < filtered.length; i++) {
                let target = filtered[i];
                emojiModel.append({
                    emoji: target.emoji,
                    name: target.name
                });
            }
        }

        if (emojiGridLoader.item) emojiGridLoader.item.resetScroll();
        launcherWindow.selectedEmojiIndex = emojiModel.count > 0 ? 0 : -1;
    }

    function executeFileSearch(query) {
        launcherWindow.isKeyboardNav = false;
        if (keyboardNavTimer.running) keyboardNavTimer.stop();
        if (fileSearchProcess.running) {
            fileSearchProcess.running = false;
        }
        fileSearchProcess.command = ["serpantinum-core", "launcher", "files", query ? query.trim() : ""];
        fileSearchProcess.running = true;
    }

    readonly property bool windowsTabActive: isVisible && currentTabIndex === 3

    SubscriptionGate {
        target: WindowTracker
        wanted: launcherWindow.windowsTabActive
    }

    Connections {
        target: WindowTracker
        enabled: launcherWindow.windowsTabActive
        function onUpdated() {
            if (!launcherWindow.windowsTabActive) return;
            let cur = (launcherWindow.selectedAppIndex >= 0 && launcherWindow.selectedAppIndex < appModel.count) ? appModel.get(launcherWindow.selectedAppIndex) : null;
            let selected = (cur && cur.kind === "window") ? cur.payload : "";
            launcherWindow.executeWindowFilter(searchInput.text);
            if (selected === "") return;
            for (let i = 0; i < appModel.count; i++) {
                let it = appModel.get(i);
                if (it && it.kind === "window" && it.payload === selected) {
                    launcherWindow.selectedAppIndex = i;
                    break;
                }
            }
        }
    }

    function executeWindowFilter(query) {
        launcherWindow.isKeyboardNav = false;
        if (keyboardNavTimer.running) keyboardNavTimer.stop();

        let q = query ? query.toLowerCase().trim() : "";
        let wins = WindowTracker.windows.slice();
        wins.sort(function(a, b) {
            if (a.output !== b.output) return String(a.output).localeCompare(String(b.output));
            if (a.workspace !== b.workspace) return a.workspace - b.workspace;
            return a.seq - b.seq;
        });

        let items = [];
        for (let i = 0; i < wins.length; i++) {
            let w = wins[i];
            let entry = w.desktopId ? (DesktopEntries.byId(w.desktopId) || DesktopEntries.byId(w.desktopId.replace(/\.desktop$/, ""))) : null;
            let appName = (entry && entry.name) ? entry.name : (w.appId || "");
            let title = w.title || appName;

            if (q.length > 0) {
                let hay = (title + " " + appName + " " + (w.appId || "") + " " + (w.workspaceLabel || "")).toLowerCase();
                if (!hay.includes(q) && !isSubsequence(q, title.toLowerCase())) continue;
            }

            let parts = [];
            if (appName && appName !== title) parts.push(appName);
            if (w.workspaceLabel) {
                parts.push(I18n.t("applauncher.window_workspace", { ws: w.workspaceLabel }));
            }
            if (w.output) parts.push(w.output);

            let icon = (entry && entry.icon) ? entry.icon : w.appId;

            items.push(launcherWindow.makeItem(
                "window",
                title,
                parts.join(" · "),
                icon,
                icon ? "" : "󰖯",
                0,
                w.id
            ));
        }

        applyModelItems(items);
    }

    function isSubsequence(sub, str) {
        let i = 0;
        let j = 0;
        while (i < sub.length && j < str.length) {
            if (sub[i] === str[j]) {
                i++;
            }
            j++;
        }
        return i === sub.length;
    }

    property var pluginBase: []
    property var pluginTargets: []
    property string pluginText: ""
    property int pluginLimit: 5
    property var pluginRows: ({})
    property var pluginEntries: ({})

    function reportPluginError(provider, error) {
        let ctx = PluginManager.contextFor(provider.pluginId);
        if (ctx) ctx.log.error("launcher provider " + provider.id + " failed: " + error);
    }

    function pluginMatch(query) {
        let lead = String(query).replace(/^\s+/, "");
        let providers = PluginManager.launcherProviders;
        for (let p of providers) {
            if (p.prefix !== "" && lead.startsWith(p.prefix)) return { "prefixed": true, "text": lead.slice(p.prefix.length), "providers": [p], "limit": 50 };
        }
        let text = lead.trim();
        let special = text === "" || text.startsWith(">") || text.startsWith("?");
        return { "prefixed": false, "text": text, "providers": special ? [] : providers.filter(p => p.global), "limit": 5 };
    }

    function showPluginItems(base, match) {
        pluginBase = base;
        pluginTargets = match.providers;
        pluginText = match.text;
        pluginLimit = match.limit;
        pluginRows = ({});
        pluginEntries = ({});
        for (let p of match.providers) {
            try {
                let result = p.obj.query(match.text);
                if (result) storePluginItems(p, result);
            } catch (e) {
                reportPluginError(p, e);
            }
        }
        applyModelItems(mergedPluginItems());
    }

    function storePluginItems(provider, items) {
        let rows = [];
        try {
            for (let i = 0; i < items.length && rows.length < pluginLimit; i++) {
                let item = items[i];
                if (!item || !item.title) continue;
                let icon = String(item.iconPath || item.icon || "");
                let glyph = !item.iconPath && icon !== "" && !/^[A-Za-z0-9_.\/-]+$/.test(icon);
                let payload = provider.key + " " + (item.id !== undefined && item.id !== null ? item.id : i);
                pluginEntries[payload] = { "provider": provider, "item": item };
                rows.push(makeItem("plugin", String(item.title || ""), String(item.subtitle || ""), glyph ? "" : icon, glyph ? icon : (icon === "" ? provider.icon : ""), 0, payload));
            }
        } catch (e) {
            reportPluginError(provider, e);
        }
        pluginRows[provider.key] = rows;
    }

    function mergedPluginItems() {
        let out = pluginBase;
        for (let p of pluginTargets) {
            if (pluginRows[p.key]) out = out.concat(pluginRows[p.key]);
        }
        return out;
    }

    function acceptPluginResults(provider, text, items) {
        if ((currentTabIndex !== 0 && currentTabId !== provider.key) || text !== pluginText || !items || !pluginTargets.some(p => p.key === provider.key)) return;
        storePluginItems(provider, items);
        syncModelItems(mergedPluginItems());
        if (selectedAppIndex < 0 || selectedAppIndex >= appModel.count) selectedAppIndex = appModel.count > 0 ? 0 : -1;
    }

    function activatePluginItem(payload) {
        let entry = pluginEntries[payload];
        let keepOpen = false;
        if (entry && entry.provider.obj) {
            try {
                keepOpen = entry.provider.obj.activate(entry.item) === false;
            } catch (e) {
                reportPluginError(entry.provider, e);
            }
        }
        if (!keepOpen) closeLauncher();
    }

    Instantiator {
        model: PluginManager.launcherProviders
        delegate: Connections {
            required property var modelData
            target: modelData.obj
            function onResultsReady(text, items) {
                launcherWindow.acceptPluginResults(modelData, text, items);
            }
        }
    }

    function applyModelItems(filtered) {
        syncModelItems(filtered);

        if (appListLoader.item) appListLoader.item.resetScroll();
        if (appGridLoader.item) appGridLoader.item.resetScroll();

        launcherWindow.selectedAppIndex = appModel.count > 0 ? 0 : -1;
    }

    function syncModelItems(filtered) {
        let minCount = Math.min(appModel.count, filtered.length);
        for (let i = 0; i < minCount; i++) {
            let cur = appModel.get(i);
            let target = filtered[i];
            if (cur.kind !== target.kind
                || cur.payload !== target.payload
                || cur.name !== target.name
                || cur.description !== target.description
                || cur.icon !== target.icon
                || cur.fontIcon !== target.fontIcon
                || cur.score !== target.score) {
                appModel.set(i, target);
            }
        }

        if (appModel.count > filtered.length) {
            appModel.remove(filtered.length, appModel.count - filtered.length);
        } else if (appModel.count < filtered.length) {
            for (let i = appModel.count; i < filtered.length; i++) {
                appModel.append(filtered[i]);
            }
        }
    }

    function executeFilter(query) {
        launcherWindow.isKeyboardNav = false;
        if (keyboardNavTimer.running) keyboardNavTimer.stop();

        let rawTrimmed = query.trim();
        let q = query.toLowerCase().trim();
        let filtered = [];
        launcherWindow.specialQuery = rawTrimmed.startsWith(">") || rawTrimmed.startsWith("?");

        let plugins = PluginManager.launcherProviders.length > 0 ? pluginMatch(query) : null;
        if (plugins && plugins.prefixed) {
            launcherWindow.specialQuery = true;
            showPluginItems([], plugins);
            return;
        }

        if (rawTrimmed.startsWith(">")) {
            let cmd = rawTrimmed.substring(1).trim();
            if (cmd.length > 0) {
                filtered.push(launcherWindow.makeItem(
                    "command",
                    "> " + cmd,
                    I18n.t("applauncher.command_run", { cmd: cmd }),
                    "",
                    "󰆍",
                    10000000,
                    cmd
                ));
            } else {
                filtered.push(launcherWindow.makeItem(
                    "hint",
                    "> ...",
                    I18n.t("applauncher.command_hint"),
                    "",
                    "󰆍",
                    10000000,
                    ""
                ));
            }
        }

        if (rawTrimmed.startsWith("?")) {
            let term = rawTrimmed.substring(1).trim();
            let provider = SearchProviders.find(launcherWindow.searchProvider);
            filtered.push(launcherWindow.makeItem(
                term.length > 0 ? "search" : "hint",
                term.length > 0 ? "? " + term : "? ...",
                term.length > 0
                    ? (I18n.t("applauncher.search_run", { provider: provider.name }))
                    : (I18n.t("applauncher.search_hint", { provider: provider.name })),
                "",
                "󰖟",
                10000000,
                term.length > 0 ? SearchProviders.urlFor(launcherWindow.searchProvider, term) : ""
            ));
            pluginTargets = [];
            applyModelItems(filtered);
            return;
        }

        let mathResult = evaluateMath(rawTrimmed);
        if (mathResult !== null) {
            launcherWindow.specialQuery = true;
            filtered.push(launcherWindow.makeItem(
                "calc",
                rawTrimmed + " = " + mathResult,
                I18n.t("applauncher.calc_result"),
                "",
                "󰃬",
                9000000,
                mathResult
            ));
        }

        for (let i = 0; i < allApps.length; i++) {
            let app = allApps[i];
            let nameLower = app.nameLower || "";
            let descLower = app.descLower || "";
            let termsLower = app.searchTerms || "";

            let matchQuality = 0;
            let matches = false;

            if (q.length === 0) {
                matches = true;
            } else if (!rawTrimmed.startsWith(">")) {
                if (nameLower === q) {
                    matchQuality = 100000;
                    matches = true;
                } else if (nameLower.startsWith(q)) {
                    matchQuality = 50000;
                    matches = true;
                } else if (nameLower.includes(q)) {
                    matchQuality = 10000;
                    matches = true;
                } else if (descLower.includes(q)) {
                    matchQuality = 5000;
                    matches = true;
                } else if (termsLower.includes(q)) {
                    matchQuality = 3000;
                    matches = true;
                } else if (isSubsequence(q, nameLower)) {
                    matchQuality = 1000;
                    matches = true;
                }
            }

            if (matches) {
                filtered.push(launcherWindow.makeItem(
                    app.kind,
                    app.name,
                    app.description,
                    app.icon,
                    app.fontIcon || "",
                    app.score + matchQuality,
                    app.payload
                ));
            }
        }

        if (q.length > 0) {
            filtered.sort(function(a, b) {
                if (a.score !== b.score) {
                    return b.score - a.score;
                }
                return a.name.localeCompare(b.name);
            });
        }

        if (plugins) showPluginItems(filtered, plugins);
        else applyModelItems(filtered);
    }

    function activateIndex(index) {
        if (index < 0 || index >= appModel.count) return;
        let item = appModel.get(index);
        if (!item || item.kind === "hint") return;

        switch (item.kind) {
        case "file": {
            let script = "p=\"$1\"\n"
                + "if [ -d \"$p\" ]; then\n"
                + "  xdg-open \"$p\"\n"
                + "  exit 0\n"
                + "fi\n"
                + "mime=$(xdg-mime query filetype \"$p\" 2>/dev/null)\n"
                + "handler=\"\"\n"
                + "if [ -n \"$mime\" ]; then\n"
                + "  handler=$(xdg-mime query default \"$mime\" 2>/dev/null)\n"
                + "fi\n"
                + "if [ -n \"$handler\" ]; then\n"
                + "  xdg-open \"$p\" 2>/dev/null && exit 0\n"
                + "fi\n"
                + "if command -v ski >/dev/null 2>&1; then\n"
                + "  ski \"$p\" >/dev/null 2>&1 &\n"
                + "else\n"
                + "  xdg-open \"$(dirname \"$p\")\" >/dev/null 2>&1 &\n"
                + "fi";
            Quickshell.execDetached({
                command: ["bash", "-c", script, "_", item.payload],
                environment: AppMatcher.launchEnvironment
            });
            closeLauncher();
            return;
        }
        case "window": {
            let wins = WindowTracker.windows;
            for (let i = 0; i < wins.length; i++) {
                if (wins[i].id === item.payload) {
                    WindowTracker.focusWindow(wins[i]);
                    break;
                }
            }
            closeLauncher();
            return;
        }
        case "search":
            if (item.payload) Quickshell.execDetached({
                command: ["xdg-open", item.payload],
                environment: AppMatcher.launchEnvironment
            });
            closeLauncher();
            return;
        case "command":
            if (item.payload && item.payload.trim().length > 0) {
                let term = launcherWindow.terminalCommand ? launcherWindow.terminalCommand.trim() : "";
                let needsShell = /[&|;<>()\n]/.test(item.payload);
                let fullCmd = term === "" ? item.payload : (term + (needsShell ? " bash -c \"$1\"" : " " + item.payload));
                Quickshell.execDetached({
                    command: ["bash", "-c", fullCmd, "_", item.payload],
                    environment: AppMatcher.launchEnvironment
                });
            }
            closeLauncher();
            return;
        case "calc":
            Quickshell.execDetached(["wl-copy", "--", item.payload]);
            closeLauncher();
            return;
        case "plugin":
            activatePluginItem(item.payload);
            return;
        case "widget":
            launchWidget(item.name, item.payload);
            return;
        default:
            launchApp(item.name, item.payload);
            return;
        }
    }

    function activateEmoji(index) {
        if (index < 0 || index >= emojiModel.count) return;
        let item = emojiModel.get(index);
        if (!item) return;
        Quickshell.execDetached(["wl-copy", "--", item.emoji]);
        closeLauncher();
    }

    function launchWidget(widgetName, widgetTarget) {
        if (widgetTarget) {
            Quickshell.execDetached(["serpantinum-core", "launcher", "log", widgetTarget]);
        }
        if (widgetName && widgetName !== widgetTarget) {
            Quickshell.execDetached(["serpantinum-core", "launcher", "log", widgetName]);
        }
        closeLauncher();
        ShellRouter.open(widgetTarget, "", launcherWindow.screen);
    }

    function launchApp(appName, desktopId) {
        let entry = DesktopEntries.byId(desktopId);
        if (entry) {
            AppMatcher.launch(entry);
        }
        if (Caching.qsDir) {
            Quickshell.execDetached(["serpantinum-core", "launcher", "log", appName]);
        }
        closeLauncher();
    }

    AttachedSurface {
        id: launcherSurface
        kind: "launcher"
        visible: container.animProgress > 0.001 && container.width > 0 && container.height > 0
        opacity: container.opacity
        rects: [{ x: container.x, y: container.y, w: container.width, h: container.height, r: [bgCard.topLeftRadius, bgCard.topRightRadius, bgCard.bottomRightRadius, bgCard.bottomLeftRadius] }]
        filletRadius: launcherWindow.isCentered ? 0 : container.dynamicCornerRadius
        attachTo: launcherWindow.barMatchesLauncher ? ["bar"] : []
        publishShape: launcherWindow.barMatchesLauncher
        edges: (launcherWindow.isCentered || launcherWindow.barMatchesLauncher) ? [] : [launcherWindow.attachEdge]
    }

    Item {
        id: container
        property Item glassBackdropItem: launcherSurface.backdrop

        MouseArea {
            anchors.fill: parent
        }

        SpringProgress {
            id: launcherReveal
            open: launcherWindow.mountedReady && launcherWindow.isVisible
            openDuration: 520
            closeDuration: launcherWindow.isCentered ? 200 : 150
        }

        readonly property real animProgress: launcherReveal.value

        property real dynamicCornerRadius: Math.round(Math.max(0, Math.min(launcherWindow.outerCornerRadius, (launcherWindow.isSideAttached ? width : height) * 0.5)))

        x: {
            if (launcherWindow.attachEdge === "left") {
                return launcherWindow.barMatchesLauncher ? launcherWindow.barInset : 0;
            }
            if (launcherWindow.attachEdge === "right") {
                let offset = launcherWindow.barMatchesLauncher ? launcherWindow.barInset : 0;
                return (launcherWindow.width - offset) - width;
            }
            return Math.floor((launcherWindow.width - width) / 2);
        }

        y: {
            if (launcherWindow.attachEdge === "top") {
                return launcherWindow.barMatchesLauncher ? launcherWindow.barInset : 0;
            }
            if (launcherWindow.attachEdge === "bottom") {
                let offset = launcherWindow.barMatchesLauncher ? launcherWindow.barInset : 0;
                return (launcherWindow.height - offset) - height;
            }
            return Math.floor((launcherWindow.height - height) / 2);
        }

        width: launcherWindow.isSideAttached
               ? Math.round(launcherWindow.baseLauncherWidth * animProgress)
               : Math.round(launcherWindow.baseLauncherWidth)

        height: {
            if (launcherWindow.isCentered) {
                let baseH = launcherWindow.collapsedCenterHeight;
                let targetH = Math.max(baseH, launcherWindow.animatedLauncherHeight);
                return baseH + (targetH - baseH) * animProgress;
            }
            if (!launcherWindow.isSideAttached) {
                return launcherWindow.animatedLauncherHeight * animProgress;
            }
            return launcherWindow.animatedLauncherHeight;
        }

        opacity: launcherWindow.isCentered
                 ? Math.max(0.0, Math.min(1.0, animProgress * 1.5))
                 : ((launcherWindow.isVisible || animProgress > 0.001) ? 1.0 : 0.0)

        transformOrigin: Item.Center

        Rectangle {
            id: bgCard
            anchors.fill: parent
            radius: container.dynamicCornerRadius
            readonly property bool flatCorners: !launcherWindow.isCentered
            topLeftRadius: (flatCorners && (launcherWindow.attachEdge === "top" || launcherWindow.attachEdge === "left")) ? 0 : container.dynamicCornerRadius
            topRightRadius: (flatCorners && (launcherWindow.attachEdge === "top" || launcherWindow.attachEdge === "right")) ? 0 : container.dynamicCornerRadius
            bottomLeftRadius: (flatCorners && (launcherWindow.attachEdge === "bottom" || launcherWindow.attachEdge === "left")) ? 0 : container.dynamicCornerRadius
            bottomRightRadius: (flatCorners && (launcherWindow.attachEdge === "bottom" || launcherWindow.attachEdge === "right")) ? 0 : container.dynamicCornerRadius
            color: "transparent"
            clip: true

            readonly property var activeTabSegment: {
                if (!Festive.decorations) return { x: 0, w: 0 };
                let opts = tabSwitch.options;
                let count = opts ? opts.length : 0;
                let idx = tabSwitch.currentIndex;
                let totalW = tabSwitch.width;
                if (count <= 0 || idx < 0 || idx >= count || totalW <= 0) {
                    return { x: 0, w: 0 };
                }
                let alloc = tabSwitch.allocatedWidths;
                let hasAlloc = alloc && alloc.length === count;
                let segW = hasAlloc ? alloc[idx] : (totalW / count);
                let before = 0;
                for (let i = 0; i < idx; i++) {
                    before += hasAlloc ? alloc[i] : (totalW / count);
                }
                let segX = I18n.rtl ? Math.max(0, totalW - before - segW) : before;
                return { x: segX, w: segW };
            }

            Loader {
                id: christmasUnderLoader
                anchors.fill: parent
                z: 0
                active: Festive.decorations && launcherWindow.visible
                sourceComponent: Component {
                    LauncherChristmasUnder {
                        host: launcherWindow
                    }
                }
            }

            Loader {
                id: searchGlowLoader
                z: 1
                active: Festive.decorations && launcherWindow.visible
                visible: active && contentContainer.visible && searchInput.visible && contentContainer.height >= searchInput.height
                readonly property real cu: Math.max(0.5, searchInput.height / 36)
                width: searchInput.width + 48 * cu
                height: searchInput.height + 32 * cu
                x: contentContainer.x + searchInput.x + (searchInput.width - width) / 2
                y: contentContainer.y + searchInput.y + (searchInput.height - height) / 2
                sourceComponent: Component {
                    LauncherControlGlow {
                        anchors.fill: parent
                        targetWidth: searchInput.width
                        targetHeight: searchInput.height
                        padX: 48 * searchGlowLoader.cu
                        padY: 32 * searchGlowLoader.cu
                        tintColor: searchInput.hasFocus
                            ? Qt.tint(Festive.gold, Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.22))
                            : Festive.green
                        active: searchInput.hasFocus
                        running: launcherWindow.christmasRunning
                        peakAlpha: 0.38
                        midAlpha: 0.17
                    }
                }
            }

            Loader {
                id: switchGlowLoader
                z: 1
                active: Festive.decorations && launcherWindow.visible
                visible: active && contentContainer.visible && tabSwitch.visible && contentContainer.height >= (searchInput.height + tabSwitch.height + launcherWindow.s(8))
                readonly property real cu: Math.max(0.5, tabSwitch.height / 28)
                property real glideX: bgCard.activeTabSegment.x
                property real glideW: bgCard.activeTabSegment.w
                Behavior on glideX { enabled: Festive.decorations && launcherWindow.visible; NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
                Behavior on glideW { enabled: Festive.decorations && launcherWindow.visible; NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
                width: glideW + 44 * cu
                height: tabSwitch.height + 28 * cu
                x: contentContainer.x + tabSwitch.x + glideX - 22 * cu
                y: contentContainer.y + tabSwitch.y - 14 * cu
                sourceComponent: Component {
                    LauncherControlGlow {
                        anchors.fill: parent
                        targetWidth: switchGlowLoader.glideW
                        targetHeight: tabSwitch.height
                        padX: 44 * switchGlowLoader.cu
                        padY: 28 * switchGlowLoader.cu
                        tintColor: Qt.tint(Festive.green, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.28))
                        active: true
                        running: launcherWindow.christmasRunning
                        peakAlpha: 0.4
                        midAlpha: 0.18
                    }
                }
            }

            Item {
                id: contentContainer
                z: 2
                anchors.fill: parent
                anchors.margins: launcherWindow.s(14)
                visible: width > 0 && height > 0
                clip: true

                readonly property bool isSearchAtBottom: launcherWindow.attachEdge === "bottom"

                Input {
                    id: searchInput
                    z: 10
                    focus: true
                    Keys.priority: Keys.BeforeItem
                    anchors.left: parent.left
                    anchors.right: parent.right
                    y: contentContainer.isSearchAtBottom ? Math.max(0, parent.height - height) : 0
                    height: launcherWindow.s(36)

                    baseColor: Festive.decorations ? Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.16)) : ThemeBackend.surface0
                    bgOpacity: ThemeBackend.glassActive ? 0.0 : 1.0
                    accentColor: Festive.decorations ? Festive.gold : ThemeBackend.mauve
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Festive.decorations ? Qt.alpha(Festive.gold, 0.45) : Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: launcherWindow.s(12)
                    charSpacing: 1

                    placeholderText: {
                        let _lang = I18n.currentLang;
                        let t = launcherWindow.activeTab;
                        if (t.title) return t.placeholder || I18n.t("applauncher.placeholder_plugin", { name: t.title });
                        return I18n.t(t.placeholderKey, t.placeholderFallback);
                    }
                    showClearButton: true
                    isWidgetVisible: launcherWindow.visible

                    onHasFocusChanged: {
                        if (!searchInput.hasFocus && launcherWindow.isVisible) {
                            if (launcherWindow.currentTabIndex === 2) {
                                if (emojiGridLoader.item) emojiGridLoader.item.focusView();
                            } else if (launcherWindow.appGridActive) {
                                if (appGridLoader.item) appGridLoader.item.focusView();
                            } else {
                                if (appListLoader.item) appListLoader.item.focusView();
                            }
                        }
                    }

                    onTextEdited: function(newText) {
                        launcherWindow.scheduleCurrentTabFilter(newText);
                    }
                    onCleared: {
                        launcherWindow.scheduleCurrentTabFilter("");
                    }

                    Keys.onTabPressed: function(event) {
                        launcherWindow.currentTabIndex = (launcherWindow.currentTabIndex + 1) % launcherWindow.tabs.length;
                        tabSwitch.currentIndex = launcherWindow.currentTabIndex;
                        event.accepted = true;
                    }
                    Keys.onBacktabPressed: function(event) {
                        launcherWindow.currentTabIndex = (launcherWindow.currentTabIndex + launcherWindow.tabs.length - 1) % launcherWindow.tabs.length;
                        tabSwitch.currentIndex = launcherWindow.currentTabIndex;
                        event.accepted = true;
                    }
                    Keys.onDownPressed: function(event) {
                        launcherWindow.isKeyboardNav = true;
                        keyboardNavTimer.restart();
                        if (launcherWindow.currentTabIndex === 2) {
                            if (launcherWindow.selectedEmojiIndex + 5 < emojiModel.count) {
                                launcherWindow.selectedEmojiIndex += 5;
                            } else if (launcherWindow.selectedEmojiIndex < emojiModel.count - 1) {
                                launcherWindow.selectedEmojiIndex = emojiModel.count - 1;
                            }
                        } else if (launcherWindow.appGridActive) {
                            if (launcherWindow.selectedAppIndex + launcherWindow.gridColumns < appModel.count) {
                                launcherWindow.selectedAppIndex += launcherWindow.gridColumns;
                            } else if (launcherWindow.selectedAppIndex < appModel.count - 1) {
                                launcherWindow.selectedAppIndex = appModel.count - 1;
                            }
                        } else {
                            if (launcherWindow.selectedAppIndex < appModel.count - 1) {
                                launcherWindow.selectedAppIndex++;
                            }
                        }
                        event.accepted = true;
                    }
                    Keys.onUpPressed: function(event) {
                        launcherWindow.isKeyboardNav = true;
                        keyboardNavTimer.restart();
                        if (launcherWindow.currentTabIndex === 2) {
                            if (launcherWindow.selectedEmojiIndex >= 5) {
                                launcherWindow.selectedEmojiIndex -= 5;
                            }
                        } else if (launcherWindow.appGridActive) {
                            if (launcherWindow.selectedAppIndex >= launcherWindow.gridColumns) {
                                launcherWindow.selectedAppIndex -= launcherWindow.gridColumns;
                            }
                        } else {
                            if (launcherWindow.selectedAppIndex > 0) {
                                launcherWindow.selectedAppIndex--;
                            }
                        }
                        event.accepted = true;
                    }
                    Keys.onLeftPressed: function(event) {
                        if (launcherWindow.currentTabIndex === 2) {
                            launcherWindow.isKeyboardNav = true;
                            keyboardNavTimer.restart();
                            if (launcherWindow.selectedEmojiIndex > 0) {
                                launcherWindow.selectedEmojiIndex--;
                            }
                            event.accepted = true;
                        } else if (launcherWindow.appGridActive) {
                            launcherWindow.isKeyboardNav = true;
                            keyboardNavTimer.restart();
                            if (launcherWindow.selectedAppIndex > 0) {
                                launcherWindow.selectedAppIndex--;
                            }
                            event.accepted = true;
                        }
                    }
                    Keys.onRightPressed: function(event) {
                        if (launcherWindow.currentTabIndex === 2) {
                            launcherWindow.isKeyboardNav = true;
                            keyboardNavTimer.restart();
                            if (launcherWindow.selectedEmojiIndex < emojiModel.count - 1) {
                                launcherWindow.selectedEmojiIndex++;
                            }
                            event.accepted = true;
                        } else if (launcherWindow.appGridActive) {
                            launcherWindow.isKeyboardNav = true;
                            keyboardNavTimer.restart();
                            if (launcherWindow.selectedAppIndex < appModel.count - 1) {
                                launcherWindow.selectedAppIndex++;
                            }
                            event.accepted = true;
                        }
                    }
                    Keys.onReturnPressed: function(event) {
                        if (launcherWindow.currentTabIndex === 2) {
                            activateEmoji(launcherWindow.selectedEmojiIndex);
                        } else {
                            activateIndex(launcherWindow.selectedAppIndex);
                        }
                        event.accepted = true;
                    }
                    Keys.onEscapePressed: function(event) {
                        closeLauncher();
                        event.accepted = true;
                    }
                }

                Switch {
                    id: tabSwitch
                    z: 10
                    anchors.left: parent.left
                    anchors.right: parent.right
                    y: contentContainer.isSearchAtBottom
                       ? (searchInput.y - height - launcherWindow.s(8))
                       : (searchInput.y + searchInput.height + launcherWindow.s(8))
                    height: launcherWindow.s(28)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: launcherWindow.s(11)
                    baseColor: Festive.decorations ? Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.16)) : ThemeBackend.surface0
                    bgOpacity: ThemeBackend.glassActive ? 0.0 : 1.0
                    accentColor: Festive.decorations ? Festive.green : ThemeBackend.mauve
                    textColor: ThemeBackend.text
                    activeTextColor: Festive.decorations ? Festive.cream : ThemeBackend.crust
                    options: launcherWindow.tabTitles
                    currentIndex: launcherWindow.currentTabIndex
                    onValueChanged: function(index, value) {
                        launcherWindow.currentTabIndex = index;
                    }
                    onToggled: function(index) {
                        launcherWindow.currentTabIndex = index;
                    }
                }

                Item {
                    id: listContainer
                    z: 1
                    anchors.left: parent.left
                    anchors.right: parent.right
                    y: contentContainer.isSearchAtBottom ? 0 : (tabSwitch.y + tabSwitch.height + launcherWindow.s(8))
                    height: contentContainer.isSearchAtBottom
                            ? Math.max(0, tabSwitch.y - launcherWindow.s(8))
                            : Math.max(0, parent.height - y)
                    clip: true

                    opacity: launcherWindow.isCentered
                             ? Math.max(0.0, Math.min(1.0, (container.animProgress - 0.2) / 0.8))
                             : 1.0

                    Loader {
                        id: appListLoader
                        anchors.fill: parent
                        active: launcherWindow.visible && launcherWindow.currentTabIndex !== 2 && !launcherWindow.appGridActive
                        visible: active
                        sourceComponent: Component {
                            Item {
                                id: appListViewRoot
                                anchors.fill: parent

                                function resetScroll() {
                                    appList.resetScroll();
                                }

                                function focusView() {
                                    appList.forceActiveFocus();
                                }

                                NumberAnimation {
                                    id: scrollAnim
                                    target: appList
                                    property: "contentY"
                                    duration: 250
                                    easing.type: Easing.OutCubic
                                }

                                Loader {
                                    id: highlightGlassLoader
                                    active: ThemeBackend.liquidGlass
                                    sourceComponent: Component {
                                        Item {
                                            id: highlightGlassLayer
                                            visible: appList.visible && morphHighlight.visible
                                            width: appList.width
                                            height: morphHighlight.height
                                            x: morphHighlight.x + launcherWindow.s(-20) * (1.0 - launcherWindow.getItemProgress(appList.currentIndex))
                                            y: morphHighlight.y - appList.contentY
                                            opacity: morphHighlight.opacity

                                            readonly property bool isMoving: Math.abs(morphHighlight.y - morphHighlight.targetY) > 0.5
                                            property real lift: (highlightLayerGlass.active && isMoving) ? 1.0 : 0.0
                                            Behavior on lift { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                                            transform: Scale {
                                                origin.x: highlightGlassLayer.width / 2
                                                origin.y: highlightGlassLayer.height / 2
                                                xScale: 1.0 + 0.015 * highlightGlassLayer.lift
                                                yScale: 1.0 + 0.1 * highlightGlassLayer.lift
                                            }

                                            GlassFill {
                                                id: highlightLayerGlass
                                                anchors.fill: parent
                                                radius: morphHighlight.radius
                                                forceOpaque: true
                                                tintColor: Festive.decorations ? Festive.green : ThemeBackend.text
                                                tintAmount: Festive.decorations ? 0.22 : 0
                                                tintStrength: 1.0
                                                press: 0.6 + 0.4 * highlightGlassLayer.lift
                                            }
                                        }
                                    }
                                }

                                HoverHandler {
                                    id: listHover
                                    enabled: ThemeBackend.liquidGlass && appList.visible
                                }

                                Component {
                                    id: rowHoverGlassComp
                                    GlassFill {
                                        anchors.fill: parent
                                        radius: parent.glassRadius
                                        tintColor: ThemeBackend.surface0
                                        tintAmount: 0.3
                                        press: parent.glassPressed ? 0.8 : 0.2
                                    }
                                }

                                Component {
                                    id: iconBoxGlassComp
                                    GlassFill {
                                        anchors.fill: parent
                                        radius: parent.glassRadius
                                        forceClear: parent.glassSelected
                                        tintColor: parent.glassSelected ? ThemeBackend.text : ThemeBackend.surface2
                                        tintAmount: parent.glassSelected ? 0.1 : 0.3
                                    }
                                }

                                Component {
                                    id: listSantaHatComp
                                    SantaHat {
                                        u: launcherWindow.s(0.42)
                                        swaying: launcherWindow.christmasRunning
                                        baseRotation: I18n.rtl ? -16 : 16
                                        x: I18n.rtl ? -width * 0.22 : parent.iconWidth - width * 0.72
                                        y: -launcherWindow.s(4.8)
                                        enabled: false
                                    }
                                }

                                ListView {
                                    id: appList
                                    anchors.fill: parent
                                    clip: true
                                    model: appModel
                                    spacing: launcherWindow.s(4)
                                    currentIndex: launcherWindow.selectedAppIndex
                                    boundsBehavior: Flickable.StopAtBounds
                                    cacheBuffer: launcherWindow.s(96)
                                    highlightFollowsCurrentItem: false

                                    readonly property bool rowHoverLensActive: rowHoverLensLoader.item !== null && rowHoverLensLoader.item.glassActive

                                    Keys.forwardTo: [searchInput]

                                    Keys.onPressed: function(event) {
                                        if (event.text && event.text.length > 0 && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Escape && event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab) {
                                            launcherWindow.grabInputFocus();
                                            searchInput.text += event.text;
                                            event.accepted = true;
                                        }
                                    }

                                    function getItemY(idx) {
                                        return idx * (launcherWindow.s(44) + spacing);
                                    }

                                    function resetScroll() {
                                        scrollAnim.stop();
                                        contentY = 0;
                                    }

                                    property bool scrolling: false

                                    Timer {
                                        id: scrollSettleTimer
                                        interval: 200
                                        onTriggered: appList.scrolling = false
                                    }

                                    function refreshHover() {
                                        if (!ThemeBackend.liquidGlass || !listHover.hovered || !visible) {
                                            hoverItem = null;
                                            return;
                                        }
                                        const px = contentX + listHover.point.position.x;
                                        const py = contentY + listHover.point.position.y;
                                        const item = itemAt(px, py) || itemAt(px, py - spacing);
                                        hoverItem = (item && !item.isSelected) ? item : null;
                                    }

                                    onCountChanged: if (ThemeBackend.liquidGlass) refreshHover()

                                    readonly property point cursorPos: listHover.point.position
                                    onCursorPosChanged: if (ThemeBackend.liquidGlass) refreshHover()

                                    Connections {
                                        target: listHover
                                        enabled: ThemeBackend.liquidGlass
                                        function onHoveredChanged() { appList.refreshHover(); }
                                    }

                                    onContentYChanged: {
                                        if (ThemeBackend.liquidGlass) {
                                            scrolling = true;
                                            scrollSettleTimer.restart();
                                            refreshHover();
                                            if (launcherSurface.backdrop) launcherSurface.backdrop.pokeTrack();
                                        }
                                        if (contentY < 0 && !moving && !flicking) {
                                            contentY = 0;
                                        }
                                    }

                                    function ensureVisible(idx, animated) {
                                        if (idx < 0 || appModel.count === 0) return;
                                        let itemH = launcherWindow.s(44);
                                        let step = itemH + spacing;
                                        let itemTop = idx * step;
                                        let itemBottom = itemTop + itemH;

                                        let curContentY = scrollAnim.running ? scrollAnim.to : contentY;
                                        let totalH = Math.max(0, appModel.count * step - spacing);
                                        let maxScroll = Math.max(0, totalH - height);
                                        let newContentY = curContentY;

                                        if (itemTop < curContentY) {
                                            newContentY = itemTop;
                                        } else if (itemBottom > curContentY + height) {
                                            newContentY = Math.min(itemTop, itemBottom - height);
                                        }

                                        newContentY = Math.max(0, Math.min(maxScroll, newContentY));

                                        if (Math.abs(newContentY - contentY) > 0.5) {
                                            if (animated) {
                                                scrollAnim.stop();
                                                scrollAnim.from = contentY;
                                                scrollAnim.to = newContentY;
                                                scrollAnim.start();
                                            } else {
                                                scrollAnim.stop();
                                                contentY = newContentY;
                                            }
                                        }
                                    }

                                    onCurrentIndexChanged: {
                                        if (currentIndex >= 0) {
                                            ensureVisible(currentIndex, launcherWindow.isKeyboardNav);
                                        }
                                        if (ThemeBackend.liquidGlass) refreshHover();
                                    }

                                    property Item hoverItem: null

                                    Loader {
                                        id: rowHoverLensLoader
                                        parent: appList.contentItem
                                        z: -1
                                        active: ThemeBackend.liquidGlass
                                        sourceComponent: Component {
                                            GlassLens {
                                                instant: appList.scrolling
                                                targetX: appList.hoverItem ? appList.hoverItem.x : 0
                                                targetY: appList.hoverItem ? appList.hoverItem.y : 0
                                                targetWidth: appList.hoverItem ? appList.hoverItem.width : 0
                                                targetHeight: appList.hoverItem ? appList.hoverItem.height : 0
                                                radius: ThemeBackend.borderRadius
                                                tintColor: ThemeBackend.surface0
                                                tintAmount: 0.3
                                                shadow: 0
                                                restPress: 0.2
                                                magnify: launcherWindow.s(4)
                                                press: appList.hoverItem && appList.hoverItem.pressed ? 0.8 : 0
                                            }
                                        }
                                    }

                                    Rectangle {
                                        id: morphHighlight
                                        parent: appList.contentItem
                                        z: 0
                                        visible: opacity > 0.001
                                        opacity: (appList.count > 0 && appList.currentIndex >= 0)
                                                 ? launcherWindow.getItemOpacity(appList.currentIndex)
                                                 : 0.0
                                        Behavior on opacity {
                                            enabled: !itemsIntroSequence.running && launcherWindow.isVisible && launcherWindow.introItems >= 1.0
                                            NumberAnimation {
                                                duration: 170
                                                easing.type: Easing.OutCubic
                                            }
                                        }
                                        x: 0
                                        width: appList.width
                                        height: launcherWindow.s(44)
                                        radius: ThemeBackend.borderRadius
                                        color: ThemeBackend.liquidGlass ? "transparent" : (Festive.decorations ? Festive.green : ThemeBackend.mauve)

                                        Loader {
                                            anchors.fill: parent
                                            active: Festive.decorations
                                            sourceComponent: Component {
                                                LauncherHighlightDecor {
                                                    u: launcherWindow.s(1)
                                                    radius: morphHighlight.radius
                                                    running: launcherWindow.christmasRunning
                                                }
                                            }
                                        }

                                        property real targetY: (appList.currentIndex >= 0 && appModel.count > 0)
                                                               ? appList.getItemY(appList.currentIndex)
                                                               : 0
                                        y: targetY

                                        transform: Translate {
                                            x: launcherWindow.s(-20) * (1.0 - launcherWindow.getItemProgress(appList.currentIndex))
                                        }

                                        Behavior on y {
                                            enabled: launcherWindow.isKeyboardNav
                                            NumberAnimation {
                                                duration: 250
                                                easing.type: Easing.OutCubic
                                            }
                                        }
                                    }

                                    delegate: Item {
                                        id: delegateRoot
                                        width: ListView.view ? ListView.view.width : 0
                                        height: launcherWindow.s(44)
                                        clip: false
                                        z: 1

                                        readonly property bool isSelected: index === launcherWindow.selectedAppIndex
                                        readonly property bool pressed: ma.pressed
                                        readonly property bool inViewport: appList.height > 0 && (y + height) > appList.contentY && y < (appList.contentY + appList.height)
                                        Component.onDestruction: {
                                            if (appList.hoverItem === delegateRoot) appList.hoverItem = null;
                                        }

                                        opacity: launcherWindow.getItemOpacity(index)
                                        transform: Translate {
                                            x: launcherWindow.s(-20) * (1.0 - launcherWindow.getItemProgress(index))
                                        }

                                        Item {
                                            id: delegateContent
                                            anchors.fill: parent

                                            scale: ma.pressed ? 0.98 : 1.0
                                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: ThemeBackend.borderRadius
                                                readonly property bool rowHoverGlassActive: rowHoverGlassLoader.item !== null && rowHoverGlassLoader.item.active
                                                color: (ThemeBackend.liquidGlass || rowHoverGlassActive) ? "transparent" : ThemeBackend.surface0
                                                opacity: ma.containsMouse && !delegateRoot.isSelected ? (ThemeBackend.liquidGlass ? 1.0 : 0.45) : 0

                                                Loader {
                                                    id: rowHoverGlassLoader
                                                    anchors.fill: parent
                                                    readonly property real glassRadius: parent.radius
                                                    readonly property bool glassPressed: ma.pressed
                                                    active: ThemeBackend.liquidGlass && delegateRoot.inViewport && ma.containsMouse && !delegateRoot.isSelected && !appList.rowHoverLensActive
                                                    sourceComponent: rowHoverGlassComp
                                                }
                                                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutSine } }
                                            }

                                            RowLayout {
                                                layoutDirection: I18n.layoutDirection
                                                anchors.fill: parent
                                                anchors.margins: launcherWindow.s(6)
                                                anchors.leftMargin: I18n.rtl ? launcherWindow.s(10) : (launcherWindow.s(10) + (delegateRoot.isSelected ? launcherWindow.s(2) : 0))
                                                anchors.rightMargin: I18n.rtl ? (launcherWindow.s(10) + (delegateRoot.isSelected ? launcherWindow.s(2) : 0)) : launcherWindow.s(10)
                                                spacing: launcherWindow.s(10)

                                                Behavior on anchors.leftMargin {
                                                    NumberAnimation { duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
                                                }
                                                Behavior on anchors.rightMargin {
                                                    NumberAnimation { duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
                                                }

                                                Item {
                                                    id: delegateIconArea
                                                    Layout.preferredWidth: launcherWindow.s(32)
                                                    Layout.preferredHeight: launcherWindow.s(32)
                                                    Layout.alignment: Qt.AlignVCenter

                                                    readonly property real boxRadius: launcherWindow.s(8)
                                                    readonly property real boxPadding: launcherWindow.s(4)
                                                    readonly property bool iconGlassActive: iconBoxGlassLoader.item !== null && iconBoxGlassLoader.item.active

                                                    Rectangle {
                                                        anchors.fill: parent
                                                        anchors.topMargin: launcherWindow.s(1.5)
                                                        anchors.bottomMargin: -launcherWindow.s(1.5)
                                                        radius: parent.boxRadius
                                                        color: Qt.rgba(0, 0, 0, 0.12)
                                                        visible: !delegateIconArea.iconGlassActive
                                                    }

                                                    Rectangle {
                                                        anchors.fill: parent
                                                        radius: parent.boxRadius
                                                        color: delegateIconArea.iconGlassActive ? "transparent" : (delegateRoot.isSelected ? Qt.tint(ThemeBackend.surface2, Qt.rgba((Festive.decorations ? Festive.gold : ThemeBackend.mauve).r, (Festive.decorations ? Festive.gold : ThemeBackend.mauve).g, (Festive.decorations ? Festive.gold : ThemeBackend.mauve).b, 0.2)) : ThemeBackend.surface2)

                                                        Loader {
                                                            id: iconBoxGlassLoader
                                                            anchors.fill: parent
                                                            readonly property real glassRadius: parent.radius
                                                            readonly property bool glassSelected: delegateRoot.isSelected
                                                            active: ThemeBackend.liquidGlass && delegateRoot.inViewport
                                                            sourceComponent: iconBoxGlassComp
                                                        }

                                                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                                    }

                                                    Rectangle {
                                                        id: iconContainer
                                                        anchors.fill: parent
                                                        anchors.margins: parent.boxPadding
                                                        radius: Math.max(0, parent.boxRadius - parent.boxPadding)
                                                        color: "transparent"
                                                        clip: true

                                                        Image {
                                                            id: delegateIcon
                                                            anchors.fill: parent
                                                            property bool failedLoad: false
                                                            cache: false

                                                            visible: (!model.fontIcon || model.fontIcon === "") && source !== "" && status === Image.Ready && !failedLoad && !AppMatcher.iconMissing(delegateIcon)

                                                            source: {
                                                                if (model.fontIcon && model.fontIcon !== "") return "";
                                                                return AppMatcher.iconSource(model.icon);
                                                            }

                                                            sourceSize: Qt.size(64, 64)
                                                            fillMode: Image.PreserveAspectFit
                                                            asynchronous: true
                                                            smooth: true
                                                            mipmap: true

                                                            onSourceChanged: failedLoad = false
                                                            onStatusChanged: {
                                                                if (status === Image.Error) {
                                                                    failedLoad = true;
                                                                }
                                                            }
                                                        }

                                                        Text {
                                                            id: delegateFontIcon
                                                            anchors.centerIn: parent
                                                            visible: !delegateIcon.visible
                                                            text: {
                                                                if (model.fontIcon && model.fontIcon !== "") return model.fontIcon;
                                                                if (model.kind === "calc") return "󰃬";
                                                                if (model.kind === "command") return "󰆍";
                                                                return "󰵆";
                                                            }
                                                            font.family: ThemeBackend.iconFont
                                                            font.pixelSize: launcherWindow.s(16)
                                                            color: delegateRoot.isSelected ? (Festive.decorations ? Festive.gold : ThemeBackend.mauve) : ThemeBackend.subtext0
                                                            verticalAlignment: Text.AlignVCenter
                                                            horizontalAlignment: Text.AlignHCenter

                                                            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                                        }
                                                    }

                                                    Loader {
                                                        z: 5
                                                        readonly property real iconWidth: delegateIconArea.width
                                                        active: Festive.decorations && delegateRoot.isSelected
                                                        sourceComponent: listSantaHatComp
                                                    }
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    Layout.alignment: Qt.AlignVCenter
                                                    spacing: launcherWindow.s(1)

                                                    Text {
                                                        id: delegateText
                                                        Layout.fillWidth: true
                                                        text: model.name
                                                        textFormat: Text.PlainText
                                                        font.family: ThemeBackend.fontFamily
                                                        font.pixelSize: launcherWindow.s(12)
                                                        font.weight: delegateRoot.isSelected ? Font.Bold : Font.Medium
                                                        color: delegateRoot.isSelected ? (ThemeBackend.liquidGlass ? ThemeBackend.text : (Festive.decorations ? Festive.cream : ThemeBackend.crust)) : ThemeBackend.text
                                                        horizontalAlignment: I18n.textAlignment
                                                        elide: Text.ElideRight
                                                        verticalAlignment: Text.AlignVCenter

                                                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                                    }

                                                    Text {
                                                        id: delegateDesc
                                                        Layout.fillWidth: true
                                                        visible: model.description !== undefined && model.description !== null && model.description !== ""
                                                        text: model.description || ""
                                                        textFormat: Text.PlainText
                                                        font.family: ThemeBackend.fontFamily
                                                        font.pixelSize: launcherWindow.s(10)
                                                        font.weight: Font.Normal
                                                        color: delegateRoot.isSelected ? (ThemeBackend.liquidGlass ? ThemeBackend.text : (Festive.decorations ? Festive.cream : ThemeBackend.crust)) : ThemeBackend.subtext0
                                                        horizontalAlignment: I18n.textAlignment
                                                        opacity: delegateRoot.isSelected ? 0.9 : 0.85
                                                        elide: Text.ElideRight
                                                        verticalAlignment: Text.AlignVCenter

                                                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                id: ma
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    launcherWindow.isKeyboardNav = false;
                                                    launcherWindow.selectedAppIndex = index;
                                                    activateIndex(index);
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Loader {
                        id: appGridLoader
                        anchors.fill: parent
                        active: launcherWindow.visible && launcherWindow.appGridActive
                        visible: active
                        sourceComponent: Component {
                            Item {
                                id: appGridViewRoot
                                anchors.fill: parent

                                function resetScroll() {
                                    appGrid.resetScroll();
                                }

                                function focusView() {
                                    appGrid.forceActiveFocus();
                                }

                                Component {
                                    id: appGridGlassComp
                                    GlassFill {
                                        anchors.fill: parent
                                        radius: parent.glassRadius
                                        backdropOverride: launcherSurface.backdrop
                                        forceOpaque: parent.glassSelected
                                        tintColor: parent.glassSelected ? ThemeBackend.text : ThemeBackend.surface0
                                        tintStrength: parent.glassSelected ? 1.0 : 0.5
                                        tintAmount: parent.glassSelected ? 0 : 0.25
                                        press: parent.glassPressed ? 0.8 : (parent.glassSelected ? 0.6 : (parent.glassHovered ? 0.25 : 0))
                                    }
                                }

                                Component {
                                    id: appGridSantaHatComp
                                    SantaHat {
                                        u: launcherWindow.s(0.42)
                                        swaying: launcherWindow.christmasRunning
                                        baseRotation: I18n.rtl ? -16 : 16
                                        x: I18n.rtl ? -width * 0.12 : parent.cellContentWidth - width * 0.88
                                        y: -launcherWindow.s(2.4)
                                        enabled: false
                                    }
                                }

                                GridView {
                                    id: appGrid
                                    anchors.fill: parent
                                    clip: true
                                    model: appModel
                                    cellWidth: width / launcherWindow.gridColumns
                                    cellHeight: launcherWindow.appGridCellHeight
                                    currentIndex: -1
                                    boundsBehavior: Flickable.StopAtBounds
                                    cacheBuffer: Math.round(cellHeight * 0.5)
                                    highlightFollowsCurrentItem: false

                                    readonly property int selectedIndex: launcherWindow.selectedAppIndex
                                    readonly property bool lensGlassActive: appGridLensLoader.item !== null && appGridLensLoader.item.glassActive

                                    Keys.forwardTo: [searchInput]

                                    Keys.onPressed: function(event) {
                                        if (event.text && event.text.length > 0 && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Escape && event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab) {
                                            launcherWindow.grabInputFocus();
                                            searchInput.text += event.text;
                                            event.accepted = true;
                                        }
                                    }

                                    function resetScroll() {
                                        appGridScrollAnim.stop();
                                        contentY = 0;
                                    }

                                    onContentYChanged: {
                                        if (ThemeBackend.liquidGlass && launcherSurface.backdrop) {
                                            launcherSurface.backdrop.pokeTrack();
                                        }
                                        if (contentY < 0 && !moving && !flicking) {
                                            contentY = 0;
                                        }
                                    }

                                    function ensureVisible(idx, animated) {
                                        if (idx < 0 || appModel.count === 0) return;
                                        let cols = launcherWindow.gridColumns;
                                        let rowH = cellHeight;
                                        let itemTop = Math.floor(idx / cols) * rowH;
                                        let itemBottom = itemTop + rowH;

                                        let curContentY = appGridScrollAnim.running ? appGridScrollAnim.to : contentY;
                                        let totalH = Math.ceil(appModel.count / cols) * rowH;
                                        let maxScroll = Math.max(0, totalH - height);
                                        let newContentY = curContentY;

                                        if (itemTop < curContentY) {
                                            newContentY = itemTop;
                                        } else if (itemBottom > curContentY + height) {
                                            newContentY = Math.min(itemTop, itemBottom - height);
                                        }

                                        newContentY = Math.max(0, Math.min(maxScroll, newContentY));

                                        if (Math.abs(newContentY - contentY) > 0.5) {
                                            if (animated) {
                                                appGridScrollAnim.stop();
                                                appGridScrollAnim.from = contentY;
                                                appGridScrollAnim.to = newContentY;
                                                appGridScrollAnim.start();
                                            } else {
                                                appGridScrollAnim.stop();
                                                contentY = newContentY;
                                            }
                                        }
                                    }

                                    onSelectedIndexChanged: {
                                        if (visible && selectedIndex >= 0) {
                                            ensureVisible(selectedIndex, launcherWindow.isKeyboardNav);
                                        }
                                    }

                                    Loader {
                                        id: appGridLensLoader
                                        z: -1
                                        active: ThemeBackend.liquidGlass
                                        sourceComponent: Component {
                                            GlassLens {
                                                readonly property bool valid: appGrid.visible && appGrid.selectedIndex >= 0 && appGrid.selectedIndex < appGrid.count
                                                targetX: valid ? (appGrid.selectedIndex % launcherWindow.gridColumns) * appGrid.cellWidth + launcherWindow.s(3) : 0
                                                targetY: valid ? Math.floor(appGrid.selectedIndex / launcherWindow.gridColumns) * appGrid.cellHeight + launcherWindow.s(3) : 0
                                                targetWidth: valid ? Math.max(0, appGrid.cellWidth - launcherWindow.s(6)) : 0
                                                targetHeight: valid ? Math.max(0, appGrid.cellHeight - launcherWindow.s(6)) : 0
                                                radius: ThemeBackend.borderRadius
                                                forceOpaque: true
                                                tintColor: Festive.decorations ? Festive.green : ThemeBackend.text
                                                tintAmount: Festive.decorations ? 0.22 : 0
                                                tintStrength: 1.0
                                                shadow: 0
                                                restPress: 0.6
                                                followBackdropHover: false
                                                fastDuration: 260
                                                slowDuration: 260
                                            }
                                        }
                                    }

                                    NumberAnimation {
                                        id: appGridScrollAnim
                                        target: appGrid
                                        property: "contentY"
                                        duration: 250
                                        easing.type: Easing.OutCubic
                                    }

                                    delegate: Item {
                                        id: appGridDelegateRoot
                                        width: appGrid.cellWidth
                                        height: appGrid.cellHeight
                                        clip: false

                                        readonly property bool isSelected: index === appGrid.selectedIndex
                                        readonly property bool lensHandled: isSelected && appGrid.lensGlassActive
                                        readonly property bool inViewport: appGrid.height > 0 && (y + height) > appGrid.contentY && y < (appGrid.contentY + appGrid.height)
                                        readonly property bool glassActive: appGridGlassLoader.item !== null && appGridGlassLoader.item.active

                                        opacity: launcherWindow.getItemOpacity(Math.floor(index / launcherWindow.gridColumns))
                                        transform: Translate {
                                            y: launcherWindow.s(15) * (1.0 - launcherWindow.getItemProgress(Math.floor(index / launcherWindow.gridColumns)))
                                        }

                                        Item {
                                            id: appGridDelegateContent
                                            anchors.fill: parent
                                            anchors.margins: launcherWindow.s(3)

                                            scale: appGridMa.pressed ? 0.92 : (appGridDelegateRoot.isSelected ? 1.04 : (appGridMa.containsMouse ? 1.02 : 1.0))
                                            Behavior on scale {
                                                NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.25 }
                                            }

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: ThemeBackend.borderRadius
                                                color: (appGridDelegateRoot.glassActive || appGridDelegateRoot.lensHandled) ? "transparent" : (appGridDelegateRoot.isSelected
                                                       ? (Festive.decorations ? Festive.green : ThemeBackend.mauve)
                                                       : (appGridMa.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.7) : Qt.alpha(ThemeBackend.surface0, 0.45)))

                                                Loader {
                                                    id: appGridGlassLoader
                                                    anchors.fill: parent
                                                    readonly property real glassRadius: parent.radius
                                                    readonly property bool glassSelected: appGridDelegateRoot.isSelected
                                                    readonly property bool glassPressed: appGridMa.pressed
                                                    readonly property bool glassHovered: appGridMa.containsMouse
                                                    active: ThemeBackend.liquidGlass && appGridDelegateRoot.inViewport && !appGridDelegateRoot.lensHandled
                                                    sourceComponent: appGridGlassComp
                                                }

                                                Behavior on color {
                                                    ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
                                                }
                                            }

                                            Loader {
                                                z: 5
                                                readonly property real cellContentWidth: appGridDelegateContent.width
                                                active: Festive.decorations && appGridDelegateRoot.isSelected
                                                sourceComponent: appGridSantaHatComp
                                            }

                                            Item {
                                                id: appGridIconArea
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                anchors.verticalCenter: launcherWindow.gridShowNames ? undefined : parent.verticalCenter
                                                anchors.top: launcherWindow.gridShowNames ? parent.top : undefined
                                                anchors.topMargin: launcherWindow.s(8)
                                                width: launcherWindow.s(36)
                                                height: launcherWindow.s(36)

                                                Image {
                                                    id: appGridIcon
                                                    anchors.fill: parent
                                                    property bool failedLoad: false
                                                    cache: false
                                                    visible: (!model.fontIcon || model.fontIcon === "") && source !== "" && status === Image.Ready && !failedLoad && !AppMatcher.iconMissing(appGridIcon)
                                                    source: {
                                                        if (model.fontIcon && model.fontIcon !== "") return "";
                                                        return AppMatcher.iconSource(model.icon);
                                                    }
                                                    sourceSize: Qt.size(64, 64)
                                                    fillMode: Image.PreserveAspectFit
                                                    asynchronous: true
                                                    smooth: true
                                                    mipmap: true
                                                    onSourceChanged: failedLoad = false
                                                    onStatusChanged: {
                                                        if (status === Image.Error) {
                                                            failedLoad = true;
                                                        }
                                                    }
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: !appGridIcon.visible
                                                    text: (model.fontIcon && model.fontIcon !== "") ? model.fontIcon : "󰵆"
                                                    font.family: ThemeBackend.iconFont
                                                    font.pixelSize: launcherWindow.s(22)
                                                    color: appGridDelegateRoot.isSelected ? ((appGridDelegateRoot.glassActive || appGridDelegateRoot.lensHandled) ? ThemeBackend.text : (Festive.decorations ? Festive.cream : ThemeBackend.crust)) : ThemeBackend.subtext0
                                                    horizontalAlignment: Text.AlignHCenter
                                                    verticalAlignment: Text.AlignVCenter
                                                }
                                            }

                                            Text {
                                                visible: launcherWindow.gridShowNames
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.bottom: parent.bottom
                                                anchors.leftMargin: launcherWindow.s(4)
                                                anchors.rightMargin: launcherWindow.s(4)
                                                anchors.bottomMargin: launcherWindow.s(6)
                                                text: model.name
                                                textFormat: Text.PlainText
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: launcherWindow.s(10)
                                                font.weight: appGridDelegateRoot.isSelected ? Font.Bold : Font.Medium
                                                color: appGridDelegateRoot.isSelected ? ((appGridDelegateRoot.glassActive || appGridDelegateRoot.lensHandled) ? ThemeBackend.text : (Festive.decorations ? Festive.cream : ThemeBackend.crust)) : ThemeBackend.text
                                                elide: Text.ElideRight
                                                horizontalAlignment: Text.AlignHCenter
                                                maximumLineCount: 1

                                                Behavior on color {
                                                    ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
                                                }
                                            }

                                            MouseArea {
                                                id: appGridMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    launcherWindow.isKeyboardNav = false;
                                                    launcherWindow.selectedAppIndex = index;
                                                    activateIndex(index);
                                                }
                                                onEntered: {
                                                    if (!launcherWindow.isKeyboardNav) {
                                                        launcherWindow.selectedAppIndex = index;
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Loader {
                        id: emojiGridLoader
                        anchors.fill: parent
                        active: launcherWindow.visible && launcherWindow.currentTabIndex === 2
                        visible: active
                        sourceComponent: Component {
                            Item {
                                id: emojiGridViewRoot
                                anchors.fill: parent

                                function resetScroll() {
                                    emojiGrid.resetScroll();
                                }

                                function focusView() {
                                    emojiGrid.forceActiveFocus();
                                }

                                Component {
                                    id: emojiGlassComp
                                    GlassFill {
                                        anchors.fill: parent
                                        radius: parent.glassRadius
                                        backdropOverride: launcherSurface.backdrop
                                        forceOpaque: parent.glassSelected
                                        tintColor: parent.glassSelected ? ThemeBackend.text : ThemeBackend.surface0
                                        tintStrength: parent.glassSelected ? 1.0 : 0.5
                                        tintAmount: parent.glassSelected ? 0 : 0.25
                                        press: parent.glassPressed ? 0.8 : (parent.glassSelected ? 0.6 : (parent.glassHovered ? 0.25 : 0))
                                    }
                                }

                                Component {
                                    id: emojiSantaHatComp
                                    SantaHat {
                                        u: launcherWindow.s(0.42)
                                        swaying: launcherWindow.christmasRunning
                                        baseRotation: I18n.rtl ? -16 : 16
                                        x: I18n.rtl ? -width * 0.12 : parent.cellContentWidth - width * 0.88
                                        y: -launcherWindow.s(2.4)
                                        enabled: false
                                    }
                                }

                                GridView {
                                    id: emojiGrid
                                    anchors.fill: parent
                                    clip: true
                                    model: emojiModel
                                    cellWidth: width / 5
                                    cellHeight: launcherWindow.s(60)
                                    currentIndex: launcherWindow.selectedEmojiIndex
                                    boundsBehavior: Flickable.StopAtBounds
                                    cacheBuffer: Math.round(cellHeight * 0.5)
                                    highlightFollowsCurrentItem: false

                                    readonly property bool lensGlassActive: emojiLensLoader.item !== null && emojiLensLoader.item.glassActive

                                    Keys.forwardTo: [searchInput]

                                    Keys.onPressed: function(event) {
                                        if (event.text && event.text.length > 0 && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Escape && event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab) {
                                            launcherWindow.grabInputFocus();
                                            searchInput.text += event.text;
                                            event.accepted = true;
                                        }
                                    }

                                    function resetScroll() {
                                        emojiScrollAnim.stop();
                                        contentY = 0;
                                    }

                                    onContentYChanged: {
                                        if (ThemeBackend.liquidGlass && launcherSurface.backdrop) {
                                            launcherSurface.backdrop.pokeTrack();
                                        }
                                        if (contentY < 0 && !moving && !flicking) {
                                            contentY = 0;
                                        }
                                    }

                                    function ensureVisible(idx, animated) {
                                        if (idx < 0 || emojiModel.count === 0) return;
                                        let row = Math.floor(idx / 5);
                                        let rowH = cellHeight;
                                        let itemTop = row * rowH;
                                        let itemBottom = itemTop + rowH;

                                        let curContentY = emojiScrollAnim.running ? emojiScrollAnim.to : contentY;
                                        let totalRows = Math.ceil(emojiModel.count / 5);
                                        let totalH = Math.max(0, totalRows * rowH);
                                        let maxScroll = Math.max(0, totalH - height);
                                        let newContentY = curContentY;

                                        if (itemTop < curContentY) {
                                            newContentY = itemTop;
                                        } else if (itemBottom > curContentY + height) {
                                            newContentY = Math.min(itemTop, itemBottom - height);
                                        }

                                        newContentY = Math.max(0, Math.min(maxScroll, newContentY));

                                        if (Math.abs(newContentY - contentY) > 0.5) {
                                            if (animated) {
                                                emojiScrollAnim.stop();
                                                emojiScrollAnim.from = contentY;
                                                emojiScrollAnim.to = newContentY;
                                                emojiScrollAnim.start();
                                            } else {
                                                emojiScrollAnim.stop();
                                                contentY = newContentY;
                                            }
                                        }
                                    }

                                    onCurrentIndexChanged: {
                                        if (currentIndex >= 0) {
                                            ensureVisible(currentIndex, launcherWindow.isKeyboardNav);
                                        }
                                    }

                                    Loader {
                                        id: emojiLensLoader
                                        z: -1
                                        active: ThemeBackend.liquidGlass
                                        sourceComponent: Component {
                                            GlassLens {
                                                readonly property bool valid: emojiGrid.currentIndex >= 0 && emojiGrid.currentIndex < emojiGrid.count
                                                targetX: valid ? (emojiGrid.currentIndex % 5) * emojiGrid.cellWidth + launcherWindow.s(3) : 0
                                                targetY: valid ? Math.floor(emojiGrid.currentIndex / 5) * emojiGrid.cellHeight + launcherWindow.s(3) : 0
                                                targetWidth: valid ? Math.max(0, emojiGrid.cellWidth - launcherWindow.s(6)) : 0
                                                targetHeight: valid ? Math.max(0, emojiGrid.cellHeight - launcherWindow.s(6)) : 0
                                                radius: ThemeBackend.borderRadius
                                                forceOpaque: true
                                                tintColor: Festive.decorations ? Festive.green : ThemeBackend.text
                                                tintAmount: Festive.decorations ? 0.22 : 0
                                                tintStrength: 1.0
                                                shadow: 0
                                                restPress: 0.6
                                                followBackdropHover: false
                                                fastDuration: 260
                                                slowDuration: 260
                                            }
                                        }
                                    }

                                    NumberAnimation {
                                        id: emojiScrollAnim
                                        target: emojiGrid
                                        property: "contentY"
                                        duration: 250
                                        easing.type: Easing.OutCubic
                                    }

                                    delegate: Item {
                                        id: emojiDelegateRoot
                                        width: emojiGrid.cellWidth
                                        height: emojiGrid.cellHeight
                                        clip: false

                                        readonly property bool isSelected: index === launcherWindow.selectedEmojiIndex
                                        readonly property bool lensHandled: isSelected && emojiGrid.lensGlassActive
                                        readonly property bool inViewport: emojiGrid.height > 0 && (y + height) > emojiGrid.contentY && y < (emojiGrid.contentY + emojiGrid.height)
                                        readonly property bool glassActive: emojiGlassLoader.item !== null && emojiGlassLoader.item.active

                                        opacity: launcherWindow.getItemOpacity(Math.floor(index / 5))
                                        transform: Translate {
                                            y: launcherWindow.s(15) * (1.0 - launcherWindow.getItemProgress(Math.floor(index / 5)))
                                        }

                                        Item {
                                            id: emojiDelegateContent
                                            anchors.fill: parent
                                            anchors.margins: launcherWindow.s(3)

                                            scale: emojiMa.pressed ? 0.92 : (emojiDelegateRoot.isSelected ? 1.04 : (emojiMa.containsMouse ? 1.02 : 1.0))
                                            Behavior on scale {
                                                NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.25 }
                                            }

                                            Rectangle {
                                                id: emojiBg
                                                anchors.fill: parent
                                                radius: ThemeBackend.borderRadius
                                                color: (emojiDelegateRoot.glassActive || emojiDelegateRoot.lensHandled) ? "transparent" : (emojiDelegateRoot.isSelected
                                                       ? (Festive.decorations ? Festive.green : ThemeBackend.mauve)
                                                       : (emojiMa.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.7) : Qt.alpha(ThemeBackend.surface0, 0.45)))

                                                Loader {
                                                    id: emojiGlassLoader
                                                    anchors.fill: parent
                                                    readonly property real glassRadius: parent.radius
                                                    readonly property bool glassSelected: emojiDelegateRoot.isSelected
                                                    readonly property bool glassPressed: emojiMa.pressed
                                                    readonly property bool glassHovered: emojiMa.containsMouse
                                                    active: ThemeBackend.liquidGlass && emojiDelegateRoot.inViewport && !emojiDelegateRoot.lensHandled
                                                    sourceComponent: emojiGlassComp
                                                }

                                                Behavior on color {
                                                    ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
                                                }
                                            }

                                            Loader {
                                                z: 5
                                                readonly property real cellContentWidth: emojiDelegateContent.width
                                                active: Festive.decorations && emojiDelegateRoot.isSelected
                                                sourceComponent: emojiSantaHatComp
                                            }

                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                anchors.top: parent.top
                                                anchors.bottom: emojiNameText.top
                                                anchors.topMargin: launcherWindow.s(4)
                                                anchors.bottomMargin: launcherWindow.s(1)
                                                text: model.emoji
                                                font.pixelSize: launcherWindow.s(22)
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                            }

                                            Text {
                                                id: emojiNameText
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.bottom: parent.bottom
                                                anchors.leftMargin: launcherWindow.s(4)
                                                anchors.rightMargin: launcherWindow.s(4)
                                                anchors.bottomMargin: launcherWindow.s(4)
                                                text: model.name
                                                textFormat: Text.PlainText
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: launcherWindow.s(9)
                                                font.weight: emojiDelegateRoot.isSelected ? Font.Bold : Font.Normal
                                                color: emojiDelegateRoot.isSelected ? ((emojiDelegateRoot.glassActive || emojiDelegateRoot.lensHandled) ? ThemeBackend.text : (Festive.decorations ? Festive.cream : ThemeBackend.crust)) : ThemeBackend.subtext0
                                                elide: Text.ElideRight
                                                horizontalAlignment: Text.AlignHCenter
                                                maximumLineCount: 1

                                                Behavior on color {
                                                    ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
                                                }
                                            }

                                            MouseArea {
                                                id: emojiMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    launcherWindow.isKeyboardNav = false;
                                                    launcherWindow.selectedEmojiIndex = index;
                                                    activateEmoji(index);
                                                }
                                                onEntered: {
                                                    if (!launcherWindow.isKeyboardNav) {
                                                        launcherWindow.selectedEmojiIndex = index;
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                Loader {
                                    anchors.centerIn: parent
                                    width: parent.width
                                    height: launcherWindow.s(60)
                                    active: launcherWindow.emojiTargetCount === 0 && !launcherWindow.emojiFilterPending && launcherWindow.emojiSearch !== null
                                    visible: active
                                    sourceComponent: Component {
                                        Item {
                                            anchors.fill: parent

                                            ColumnLayout {
                                                anchors.centerIn: parent
                                                spacing: launcherWindow.s(6)
                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: "🔍"
                                                    font.pixelSize: launcherWindow.s(24)
                                                }
                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: I18n.t("applauncher.no_emojis_found", "No emojis found")
                                                    font.family: ThemeBackend.fontFamily
                                                    font.pixelSize: launcherWindow.s(12)
                                                    color: ThemeBackend.subtext0
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Loader {
                id: searchOverLoader
                z: 15
                active: Festive.decorations && launcherWindow.visible
                visible: active && contentContainer.visible && searchInput.visible && contentContainer.height >= searchInput.height
                x: contentContainer.x + searchInput.x
                y: contentContainer.y + searchInput.y
                width: searchInput.width
                height: searchInput.height
                sourceComponent: Component {
                    LauncherInputChristmasDecor {
                        anchors.fill: parent
                        focused: searchInput.hasFocus
                        hasText: searchInput.text.length > 0
                        running: launcherWindow.christmasRunning
                        cornerRadius: searchInput.cornerRadius
                    }
                }
            }

            Loader {
                id: switchOverLoader
                z: 15
                active: Festive.decorations && launcherWindow.visible
                visible: active && contentContainer.visible && tabSwitch.visible && contentContainer.height >= (searchInput.height + tabSwitch.height + launcherWindow.s(8))
                x: contentContainer.x + tabSwitch.x
                y: contentContainer.y + tabSwitch.y
                width: tabSwitch.width
                height: tabSwitch.height
                sourceComponent: Component {
                    LauncherSwitchChristmasDecor {
                        anchors.fill: parent
                        segX: bgCard.activeTabSegment.x
                        segW: bgCard.activeTabSegment.w
                        running: launcherWindow.christmasRunning
                        cornerRadius: tabSwitch.cornerRadius
                    }
                }
            }

            Loader {
                id: christmasOverLoader
                anchors.fill: parent
                z: 20
                active: Festive.decorations && launcherWindow.visible
                sourceComponent: Component {
                    LauncherChristmasOver {
                        host: launcherWindow
                    }
                }
            }
        }
    }
}
