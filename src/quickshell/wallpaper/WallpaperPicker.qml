import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Qt.labs.folderlistmodel
import QtMultimedia
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"
import "."

HostedPanel {
    id: window
    width: Screen.width

    function activate(arg) {
        window.widgetArg = (arg !== undefined && arg !== null) ? String(arg) : "";
        window.refreshForDisplay();
    }

    readonly property string scriptDir: Caching.serpantinumDir + "/scripts/wallpaper"

    property string widgetArg: ""
    property string targetWallName: ""
    property bool initialFocusSet: false
    property int visibleItemCount: -1
    property int scrollAccum: 0
    property real scrollThreshold: window.s(45)

    property string currentFilter: "All"
    property string _lastFilter: "All"
    property string searchQuery: ""
    property bool isOnlineSearch: false
    property string activeSource: ""
    property bool isSearchPaused: false
    property bool hasSearched: false
    property var colorMap: ({})
    property var bucketMap: ({})
    property var thumbLookup: ({})
    property var srcNameLookup: ({})
    property int cacheVersion: 0
    property int searchSessionId: 0

    property bool isDownloadingWallpaper: false
    property string currentDownloadName: ""
    property string downloadErrorMessage: ""
    property int downloadToken: 0
    property string searchStatus: "idle"
    property var searchMetaLookup: ({})
    property var searchSeenKeys: ({})
    property var _pendingSearchItems: []
    property var _cachedLocalItems: []
    property int _cachedLocalVersion: -1
    property int searchMetaVersion: 0
    property bool _moreRequested: false
    property double _lastScrollTs: 0
    property real _scrollRate: 0
    readonly property bool isSearchAlive: searchProcess.running && (window.searchStatus === "searching" || window.searchStatus === "waiting")
    readonly property bool isSearchRunning: searchProcess.running && window.searchStatus === "searching"

    property bool isApplying: false
    property bool isMonitorSelectorOpen: false
    property bool allowAddAnimation: false
    property bool _destroyed: false
    readonly property alias displayModel: displayModel
    readonly property alias view: view

    readonly property var localModeMap: ({
        "All": true,
        "Red": true,
        "Orange": true,
        "Yellow": true,
        "Green": true,
        "Blue": true,
        "Purple": true,
        "Pink": true,
        "Monochrome": true
    })

    property bool isAnchorScrolling: false
    property bool _silentFilterChange: false
    property bool _refreshedForDisplay: false
    property string _lastFilterApplied: ""
    property int _lastProxyVersion: -1

    readonly property string srcDir: Wallpaper.wallpaperDir
    property string pickerStyle: Wallpaper.pickerStyle
    readonly property string configuredStyle: Wallpaper.pickerStyle
    onConfiguredStyleChanged: if (window.visible) window.pickerStyle = window.configuredStyle
    readonly property bool isClassic: window.pickerStyle === "classic"
    readonly property var wallpaperModel: displayModel
    readonly property var pickerView: view
    readonly property real toolbarTopMargin: window.isClassic ? window.s(65) : window.contentTop - window.s(48) - window.toolbarGap
    property int gridColumns: 1
    property real contentTop: 0
    readonly property real toolbarGap: window.s(Festive.decorations ? 36 : 8)
    property var toolbarArc: null
    readonly property bool toolbarOnArc: window.toolbarArc !== null

    readonly property var toolbarArcAngles: {
        let a = window.toolbarArc;
        if (!a) return [];
        let items = [];
        for (let i = 0; i < filterRow.children.length; i++) {
            let c = filterRow.children[i];
            if (c.visible && c.width > 0.5) items.push(c);
        }
        let gap = window.s(8);
        function place(start) {
            let out = [];
            let ang = start;
            for (let i = 0; i < items.length; i++) {
                if (i > 0) {
                    let p = items[i - 1], c = items[i];
                    let cosT = Math.max(0.05, Math.abs(Math.sin(ang)));
                    let sinT = Math.max(0.05, Math.abs(Math.cos(ang)));
                    let step = Math.min((p.width + c.width) / 2 / cosT, (p.height + c.height) / 2 / sinT) + gap;
                    ang += step / a.r;
                }
                out.push({ item: items[i], angle: ang });
            }
            return out;
        }
        let first = place(a.mid);
        let span = first.length > 0 ? first[first.length - 1].angle - a.mid : 0;
        return place(a.mid - span / 2);
    }

    function arcShift(item, axis) {
        let a = window.toolbarArc;
        if (!a || !item) return 0;
        let list = window.toolbarArcAngles;
        let ang = a.mid;
        for (let i = 0; i < list.length; i++) {
            if (list[i].item === item) { ang = list[i].angle; break; }
        }
        let cx = item.x + item.width / 2;
        if (axis === 0) return a.cx + a.r * Math.cos(ang) - (filterBarBackground.x + filterRow.x + cx);
        return a.cy + a.r * Math.sin(ang) - (filterBarBackground.y + filterRow.y + filterRow.height / 2);
    }

    signal snapRequested(int index)

    function snapToIndex(idx) {
        view.positionViewAtIndex(idx, ListView.Center);
        window.snapRequested(idx);
    }

    function selectAndApply(idx, fileName, isVideo) {
        window.initialFocusSet = true;
        view.currentIndex = idx;
        window.applyWallpaper(fileName, isVideo);
    }

    function handleWheel(wheel, step) {
        if (window.isScrollingBlocked || window.isApplying || scrollThrottle.running) { wheel.accepted = true; return; }
        let dx = wheel.angleDelta.x; let dy = wheel.angleDelta.y;
        let delta = Math.abs(dx) > Math.abs(dy) ? dx : dy;
        scrollAccum += delta;
        if (Math.abs(scrollAccum) >= scrollThreshold) {
            window.stepToNextValidIndex(scrollAccum > 0 ? -step : step); scrollAccum = 0; scrollThrottle.start();
        }
        wheel.accepted = true;
    }

    function stepVertical(direction) {
        let cols = Math.max(1, window.gridColumns);
        let count = displayModel.count;
        let cur = Math.max(0, view.currentIndex);
        let next = cur + direction * cols;
        if (next >= count) {
            if (Math.floor(cur / cols) >= Math.floor((count - 1) / cols)) return;
            next = count - 1;
        }
        if (next < 0) return;
        window.stepToNextValidIndex(next - cur);
    }

    function removeFailedWallpaper(fn) {
        if (!fn) return;
        for (let i = displayModel.count - 1; i >= 0; i--) {
            if (displayModel.get(i).fileName === fn) {
                displayModel.remove(i);
            }
        }
        window.updateVisibleCount();
        if (view.currentIndex >= displayModel.count) {
            view.currentIndex = Math.max(0, displayModel.count - 1);
        }
        for (let i = searchProxyModel.count - 1; i >= 0; i--) {
            if (searchProxyModel.get(i).fileName === fn) {
                searchProxyModel.remove(i);
            }
        }
        for (let i = localProxyModel.count - 1; i >= 0; i--) {
            if (localProxyModel.get(i).fileName === fn) {
                localProxyModel.remove(i);
            }
        }
        for (let i = videoProxyModel.count - 1; i >= 0; i--) {
            if (videoProxyModel.get(i).fileName === fn) {
                videoProxyModel.remove(i);
            }
        }
    }

    onSrcDirChanged: {
        window.initialFocusSet = false;
        window.syncFromSrcModel();
        window.triggerIndexer();
    }

    Timer {
        id: focusTimer
        interval: 50
        repeat: false
        onTriggered: {
            if (window.currentFilter === "Search" && !window.hasSearched) {
                if (typeof searchInput.forceInputFocus === "function") searchInput.forceInputFocus();
                else searchInput.forceActiveFocus();
            } else {
                view.forceActiveFocus();
            }
        }
    }

    Timer {
        id: anchorScrollTimer
        interval: 450
        onTriggered: window.isAnchorScrolling = false
    }

    readonly property real dynamicCacheBuffer: window.itemWidth * 1.25

    Timer {
        id: applyUnlockTimer
        interval: 150
        onTriggered: window.isApplying = false
    }

    property bool isStartup: srcModel.status === FolderListModel.Loading && localProxyModel.count === 0 && videoProxyModel.count === 0
    property bool isExiting: false
    property bool isReady: visible && !isExiting
    readonly property bool christmasRunning: Festive.decorations && window.visible && !window.isExiting

    function startExit(onFinished) {
        if (isExiting) return;
        isExiting = true;
        exitCallback = onFinished;
        exitAnim.restart();
    }

    SequentialAnimation {
        id: exitAnim
        running: false
        ParallelAnimation {
            NumberAnimation { target: filterBarBackground; property: "anchors.topMargin"; to: window.s(-75); duration: 150; easing.type: Easing.InCubic }
            NumberAnimation { target: filterBarBackground; property: "opacity"; to: 0.0; duration: 160; easing.type: Easing.InQuad }
            NumberAnimation { target: view; property: "opacity"; to: 0.0; duration: 250; easing.type: Easing.InQuad }
            NumberAnimation { target: view; property: "anchors.margins"; to: window.s(45); duration: 250; easing.type: Easing.InCubic }
            NumberAnimation { target: styleLoader; property: "opacity"; to: 0.0; duration: 250; easing.type: Easing.InQuad }
            NumberAnimation { target: styleLoader; property: "scale"; to: 0.96; duration: 250; easing.type: Easing.InCubic }
        }
        ScriptAction {
            script: window.finishExit()
        }
    }

    property bool _rawSearchLoading: searchFolderModel.status === FolderListModel.Loading
    property bool isSearchActive: false
    Timer {
        id: searchActiveDebounce
        interval: 150
        onTriggered: window.isSearchActive = window._rawSearchLoading
    }
    on_RawSearchLoadingChanged: searchActiveDebounce.restart()

    property string lastSearchName: ""
    property bool isModelChanging: false
    property bool searchIndexRestored: false
    property bool trackerResolved: false

    property bool isScrollingBlocked: window.currentFilter === "Search" && window.hasSearched && window.isSearchRunning && window.visibleItemCount === 0 && !window.isSearchPaused
    onIsScrollingBlockedChanged: Qt.callLater(function() { if (!window._destroyed) view.syncSettledIndex(); })
    property bool jumpToLastOnFilterChange: false

    property var historyList: []
    property string recentMode: "applied"
    onRecentModeChanged: if (window.currentFilter === "History") window.applyFilters(true)
    property int _lastSearchFolderCount: 0

    readonly property var filterData: [
        { name: "All", hex: "", label: I18n.t("wallpaper.filters.all"), icon: "󰕰", iconSize: 15 },
        { name: "Favorites", hex: "", label: "", icon: "󰓎", iconSize: 16 },
        { name: "History", hex: "", label: I18n.t("wallpaper.filters.history"), icon: "󰦛", iconSize: 16 },
        { name: "Video", hex: "", label: I18n.t("wallpaper.filters.vid"), icon: "󰐊", iconSize: 14 }
    ].concat(window.pluginFilters.map(part => ({ name: part.entry.key, hex: "", label: part.entry.name, icon: part.entry.icon, iconSize: 16 })), [
        { name: "Red", hex: "#FF4500", label: "", icon: "", iconSize: 0 },
        { name: "Orange", hex: "#FFA500", label: "", icon: "", iconSize: 0 },
        { name: "Yellow", hex: "#FFD700", label: "", icon: "", iconSize: 0 },
        { name: "Green", hex: "#32CD32", label: "", icon: "", iconSize: 0 },
        { name: "Blue", hex: "#1E90FF", label: "", icon: "", iconSize: 0 },
        { name: "Purple", hex: "#8A2BE2", label: "", icon: "", iconSize: 0 },
        { name: "Pink", hex: "#FF69B4", label: "", icon: "", iconSize: 0 },
        { name: "Monochrome", hex: "#A9A9A9", label: "", icon: "", iconSize: 0 }
    ])

    PluginParts {
        id: filterParts
        place: "wallpaper.filter"
        shown: window.visible
    }

    PluginParts {
        id: sourceParts
        place: "wallpaper.source"
        shown: window.visible
    }

    readonly property var pluginFilters: filterParts.ready.slice(0, 4)
    readonly property var pluginWallpapers: {
        let _v = window.cacheVersion;
        if (window.pluginFilters.length === 0) return [];
        let list = [];
        for (let model of [localProxyModel, videoProxyModel]) {
            for (let i = 0; i < model.count; i++) list.push(window.wallpaperItem(model.get(i).fileName));
        }
        return list;
    }

    onPluginFiltersChanged: {
        if (window.isPluginFilter(window.currentFilter) && !window.pluginFilters.some(part => part.entry.key === window.currentFilter)) window.setFilter("All");
    }

    function isPluginFilter(name) {
        return name.startsWith("p:");
    }

    function isListFilter(name) {
        return name === "History" || name === "Favorites" || window.isPluginFilter(name);
    }

    function pluginFilterItems() {
        let part = window.pluginFilters.find(part => part.entry.key === window.currentFilter);
        return part ? window.namedItems(Array.from(part.item.names || []), window.currentFilter) : [];
    }

    function wallpaperItem(fileName) {
        let item = window.thumbLookup[fileName] || window.thumbLookup[window.getCleanBaseName(fileName)] || {};
        let name = window.getOriginalFileName(fileName);
        return {
            "name": name,
            "path": window.srcDir + "/" + name,
            "video": window.isVideoTarget(fileName),
            "color": String(item.hex || ""),
            "group": String(item.bucket || "")
        };
    }

    Instantiator {
        model: window.pluginFilters

        QtObject {
            id: filterLink
            required property var modelData
            readonly property Binding wallpapers: Binding {
                target: filterLink.modelData.item
                property: "wallpapers"
                value: window.pluginWallpapers
            }
            readonly property Connections names: Connections {
                target: filterLink.modelData.item
                function onNamesChanged() {
                    if (window.visible && window.currentFilter === filterLink.modelData.entry.key) window.applyFilters(false);
                }
            }
        }
    }

    FileView {
        id: wallpaperHistoryReader
        path: Caching.getCacheDir("wallpaper") + "/history.txt"
        printErrors: false
        onLoaded: {
            let raw = typeof text === "function" ? text() : text;
            let lines = (raw || "").trim().split("\n").map(s => s.trim()).filter(s => s.length > 0);
            window.historyList = lines;
            if (window.currentFilter === "History" && window.recentMode === "applied") {
                if (!window.reorderHistory()) {
                    window.applyFilters(false);
                }
            }
        }
    }

    property var favoritesList: []
    property var favoriteKeys: ({})

    FileView {
        id: favoritesStore
        path: Caching.getCacheDir("wallpaper") + "/favorites.txt"
        printErrors: false
        onLoaded: {
            let raw = typeof text === "function" ? text() : text;
            window.setFavorites((raw || "").trim().split("\n").map(s => s.trim()).filter(s => s.length > 0), false);
            if (window.currentFilter === "Favorites") window.applyFilters(false);
        }
    }

    function setFavorites(list, persist) {
        let keys = {};
        for (let i = 0; i < list.length; i++) keys[window.getCleanBaseName(list[i])] = true;
        window.favoritesList = list;
        window.favoriteKeys = keys;
        if (persist) favoritesStore.setText(list.join("\n") + "\n");
    }

    property string removingFavoriteKey: ""
    property bool collapsingFavorite: false

    function indexOfDisplayed(key) {
        for (let i = 0; i < displayModel.count; i++) {
            if (window.getCleanBaseName(displayModel.get(i).fileName) === key) return i;
        }
        return -1;
    }

    Timer {
        id: favoriteRemoveTimer
        interval: window.collapsingFavorite ? 300 : 220
        onTriggered: {
            let idx = window.indexOfDisplayed(window.removingFavoriteKey);
            if (!window.collapsingFavorite && idx !== -1) {
                window.collapsingFavorite = true;
                if (displayModel.count > 1) view.currentIndex = idx < displayModel.count - 1 ? idx + 1 : idx - 1;
                favoriteRemoveTimer.restart();
                return;
            }
            if (idx !== -1) {
                displayModel.remove(idx);
                window.updateVisibleCount();
            }
            window.collapsingFavorite = false;
            window.removingFavoriteKey = "";
        }
    }

    function toggleFavorite(fileName) {
        let key = window.getCleanBaseName(fileName);
        if (!key) return;
        let list = window.favoritesList.filter(n => window.getCleanBaseName(n) !== key);
        if (list.length === window.favoritesList.length) {
            list.unshift(window.getCleanName(fileName));
        } else if (window.currentFilter === "Favorites") {
            if (window.removingFavoriteKey !== "") return;
            window.removingFavoriteKey = key;
            favoriteRemoveTimer.restart();
        }
        window.setFavorites(list, true);
    }

    Timer {
        id: downloadErrorTimer
        interval: 3500
        repeat: false
        onTriggered: window.downloadErrorMessage = ""
    }

    Process {
        id: wallpaperDownloader
        running: false
        property string targetDestFile: ""
        property string targetTransition: "fade"
        property int activeToken: 0

        onExited: (exitCode) => {
            if (activeToken !== window.downloadToken) return;
            window.isDownloadingWallpaper = false;
            if (exitCode === 0) {
                window.downloadErrorMessage = "";
                window.setWallpaperOnMonitors(targetDestFile, targetTransition);
            } else {
                window.downloadErrorMessage = I18n.t("wallpaper.notifications.download_failed", "Download failed");
                downloadErrorTimer.restart();
            }
        }
    }

    Timer {
        id: searchBatchTimer
        interval: 45
        repeat: false
        onTriggered: window.flushSearchBatch()
    }

    Process {
        id: searchProcess
        running: false
        stdinEnabled: true
        property int activeSession: 0

        stdout: SplitParser {
            onRead: (data) => {
                let line = String(data || "").trim();
                if (!line) return;
                let msg;
                try {
                    msg = JSON.parse(line);
                } catch (e) {
                    return;
                }
                if (!msg || typeof msg !== "object") return;
                if (msg.sessionId !== undefined && Number(msg.sessionId) !== searchProcess.activeSession) return;
                if (msg.type === "status") {
                    let nextState = String(msg.state || "done");
                    if (nextState !== "searching") {
                        window.flushSearchBatch();
                        window._moreRequested = false;
                    }
                    window.searchStatus = nextState;
                    if (nextState === "waiting") {
                        Qt.callLater(function() { if (!window._destroyed) window.maybeRequestMoreSearch(); });
                    }
                } else if (msg.type === "page") {
                    window.askSource(Number(msg.page), searchProcess.activeSession);
                } else if (msg.type === "item" && msg.item) {
                    window.queueSearchItem(msg.item);
                }
            }
        }

        onExited: (exitCode) => {
            if (activeSession !== window.searchSessionId) return;
            window._moreRequested = false;
            window.flushSearchBatch();
            if (window.searchStatus === "searching" || window.searchStatus === "waiting") {
                window.searchStatus = searchProxyModel.count > 0 ? "done" : (exitCode === 0 ? "empty" : "error");
            }
        }
    }

    Component {
        id: resolutionBadgeComponent
        Rectangle {
            readonly property string key: parent ? (parent.fileNameKey || "") : ""
            readonly property var itemMeta: {
                let _v = window.searchMetaVersion;
                return key ? (window.searchMetaLookup[key] || null) : null;
            }
            readonly property string resolutionText: (itemMeta && itemMeta.width > 0 && itemMeta.height > 0) ? (itemMeta.width + "×" + itemMeta.height) : ""
            visible: resolutionText !== ""
            width: resolutionBadgeText.implicitWidth + window.s(14)
            height: window.s(24)
            radius: window.s(8)
            color: Qt.rgba(ThemeBackend.base.r, ThemeBackend.base.g, ThemeBackend.base.b, 0.72)
            transform: Matrix4x4 { property real s: -window.skewFactor; matrix: Qt.matrix4x4(1, s, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }

            Text {
                id: resolutionBadgeText
                anchors.centerIn: parent
                text: parent.resolutionText
                font.family: ThemeBackend.fontFamily
                font.pixelSize: window.s(10)
                font.bold: true
                color: ThemeBackend.text
            }
        }
    }

    Component {
        id: previewPlayerComponent
        MediaPlayer {
            audioOutput: AudioOutput { muted: true }
            loops: MediaPlayer.Infinite
        }
    }

    property var globalPreviewPlayer: null
    readonly property bool previewPlaying: !!globalPreviewPlayer && globalPreviewPlayer.playbackState === MediaPlayer.PlayingState

    function ensurePreviewPlayer() {
        if (!globalPreviewPlayer) globalPreviewPlayer = previewPlayerComponent.createObject(window);
        return globalPreviewPlayer;
    }

    function resetPreviewPlayer() {
        if (!globalPreviewPlayer) return;
        if (globalPreviewPlayer.playbackState === MediaPlayer.PlayingState) {
            globalPreviewPlayer.stop();
        }
        globalPreviewPlayer.source = "";
        globalPreviewPlayer.videoOutput = null;
    }

    Process {
        id: wallpaperMonitorTracker
        running: false
        command: [
            "bash",
            "-c",
            "cat '" + Caching.getCacheDir("wallpaper") + "/current_" + (masterWindow.screen ? masterWindow.screen.name : "") + "_name' 2>/dev/null || cat '" + Caching.getCacheDir("wallpaper") + "/current_default_name' 2>/dev/null || echo ''"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let activeWallpaper = this.text.trim();
                if (!activeWallpaper) {
                    let scName = masterWindow.screen ? masterWindow.screen.name : "";
                    activeWallpaper = Wallpaper.getWallpaper(scName);
                }
                window.trackerResolved = true;
                let newTarget = (window.widgetArg !== "") ? window.widgetArg : (activeWallpaper !== "" ? activeWallpaper : window.targetWallName);
                let targetChanged = (newTarget !== window.targetWallName);
                if (newTarget !== "") {
                    window.targetWallName = newTarget;
                }
                if (targetChanged || !window.initialFocusSet) {
                    window.initialFocusSet = false;
                    window.selectCurrentWallpaperTabAndFocus();
                }
            }
        }
    }

    function getCleanBaseName(name) {
        if (!name) return "";
        let clean = String(name);
        let slash = clean.lastIndexOf("/");
        if (slash !== -1) clean = clean.substring(slash + 1);
        if (clean.startsWith("000_")) clean = clean.substring(4);
        clean = clean.replace(/\.(jpg|jpeg|png|webp|gif|bmp|mp4|mkv|mov|webm)$/i, "");
        return clean;
    }

    function getCleanName(name) {
        if (!name) return "";
        let clean = String(name);
        let slash = clean.lastIndexOf("/");
        if (slash !== -1) clean = clean.substring(slash + 1);
        return clean.startsWith("000_") ? clean.substring(4) : clean;
    }

    function getOriginalFileName(safeFileName) {
        if (!safeFileName) return "";
        let s = String(safeFileName);
        let slash = s.lastIndexOf("/");
        if (slash !== -1) s = s.substring(slash + 1);
        if (window.srcNameLookup[s]) return window.srcNameLookup[s];
        let clean = window.getCleanName(s);
        if (window.srcNameLookup[clean]) return window.srcNameLookup[clean];
        let base = window.getCleanBaseName(s);
        if (window.srcNameLookup[base]) return window.srcNameLookup[base];
        return clean;
    }

    function getBucketFromHex(hexStr) {
        if (!hexStr) return "Monochrome";
        let hex = String(hexStr).trim().replace("#", "");
        if (hex.length > 6) hex = hex.substring(0, 6);
        if (hex.length !== 6) return "Monochrome";
        let r = parseInt(hex.substring(0, 2), 16) / 255.0;
        let g = parseInt(hex.substring(2, 4), 16) / 255.0;
        let b = parseInt(hex.substring(4, 6), 16) / 255.0;
        if (isNaN(r) || isNaN(g) || isNaN(b)) return "Monochrome";

        let mx = Math.max(r, g, b);
        let mn = Math.min(r, g, b);
        let d = mx - mn;
        let h = 0.0;
        let s = (mx === 0) ? 0.0 : (d / mx);
        let v = mx;

        if (mx !== mn) {
            if (mx === r) {
                h = (g - b) / d + (g < b ? 6.0 : 0.0);
            } else if (mx === g) {
                h = (b - r) / d + 2.0;
            } else {
                h = (r - g) / d + 4.0;
            }
            h /= 6.0;
        }
        h *= 360.0;

        if (s < 0.05 || v < 0.08) return "Monochrome";
        if (h >= 345 || h < 15) return "Red";
        if (h >= 15 && h < 45) return "Orange";
        if (h >= 45 && h < 75) return "Yellow";
        if (h >= 75 && h < 165) return "Green";
        if (h >= 165 && h < 260) return "Blue";
        if (h >= 260 && h < 315) return "Purple";
        if (h >= 315 && h < 345) return "Pink";
        return "Monochrome";
    }

    function isVideoTarget(name) {
        if (!name) return false;
        let s = String(name).toLowerCase();
        let slash = s.lastIndexOf("/");
        if (slash !== -1) s = s.substring(slash + 1);
        if (s.startsWith("000_")) return true;
        if (s.endsWith(".mp4") || s.endsWith(".mkv") || s.endsWith(".mov") || s.endsWith(".webm")) return true;
        let orig = window.getOriginalFileName(name).toLowerCase();
        if (orig.endsWith(".mp4") || orig.endsWith(".mkv") || orig.endsWith(".mov") || orig.endsWith(".webm")) return true;
        let base = window.getCleanBaseName(name);
        let match = window.thumbLookup[base] || window.thumbLookup[s];
        if (match && match.isVideo) return true;
        return false;
    }

    function isDownloaded(safeFileName) {
        if (!safeFileName) return false;
        let clean = window.getCleanName(safeFileName);
        let base = window.getCleanBaseName(safeFileName);
        return !!(window.srcNameLookup[safeFileName] || window.srcNameLookup[clean] || window.srcNameLookup[base]);
    }

    function loadMonitors() {
        monitorSelector.reloadMonitors();
    }

    function getMonitorOutputs() {
        return monitorSelector.getOutputs();
    }

    function setWallpaperOnMonitors(targetFile, transition) {
        let outputs = window.getMonitorOutputs();
        if (outputs === "none") return;

        if (outputs === "all") {
            Wallpaper.setWallpaper("all", targetFile, transition);
        } else {
            let monArr = outputs.split(",");
            for (let i = 0; i < monArr.length; i++) {
                Wallpaper.setWallpaper(monArr[i], targetFile, transition);
            }
        }
    }

    function reorderHistory() {
        if (window.currentFilter !== "History" || window.recentMode !== "applied" || displayModel.count === 0 || !window.targetWallName) {
            return false;
        }

        let cleanTarget = window.getCleanBaseName(window.targetWallName);
        let fullTarget = window.getCleanName(window.targetWallName);
        let foundIdx = -1;

        for (let i = 0; i < displayModel.count; i++) {
            let fn = displayModel.get(i).fileName;
            if (fn === window.targetWallName || window.getCleanName(fn) === fullTarget || window.getCleanBaseName(fn) === cleanTarget) {
                foundIdx = i;
                break;
            }
        }

        if (foundIdx === -1) {
            return false;
        }

        if (foundIdx === 0) {
            view.currentIndex = 0;
            return true;
        }

        let histItems = window.getHistoryItems();
        if (histItems.length !== displayModel.count) {
            return false;
        }

        let displaySet = {};
        for (let i = 0; i < displayModel.count; i++) {
            displaySet[displayModel.get(i).fileName] = true;
        }
        for (let i = 0; i < histItems.length; i++) {
            if (!displaySet[histItems[i].fileName]) {
                return false;
            }
        }

        displayModel.move(foundIdx, 0, 1);
        view.currentIndex = 0;
        return true;
    }

    function applyWallpaper(safeFileName, isVideo) {
        if (!safeFileName || window.isApplying) return;

        let outputs = window.getMonitorOutputs();
        if (outputs === "none") return;

        window.isApplying = true;
        applyUnlockTimer.restart();

        window.targetWallName = safeFileName;
        let realFileName = window.getOriginalFileName(safeFileName);

        const transitionTypes = ["fade"];
        const randomTransition = transitionTypes[Math.floor(Math.random() * transitionTypes.length)];

        if (window.currentFilter === "History") {
            window.reorderHistory();
        }

        wallpaperHistoryReader.reload();

        if (window.currentFilter === "Search" && window.hasSearched) {
            let alreadyExists = window.isDownloaded(safeFileName);
            let existingFile = window.srcDir + "/" + window.getOriginalFileName(safeFileName);
            let targetSaveName = safeFileName.replace(/\.webp$/i, ".jpg");
            let destFile = window.srcDir + "/" + targetSaveName;
            let cacheDir = window.searchRunDir;

            if (alreadyExists) {
                window.setWallpaperOnMonitors(existingFile, randomTransition);
            } else {
                let meta = window.searchMetaLookup[safeFileName] || {};
                window.downloadToken++;
                let token = window.downloadToken;
                window.downloadErrorMessage = "";
                downloadErrorTimer.stop();
                window.isDownloadingWallpaper = true;
                window.currentDownloadName = safeFileName;

                wallpaperDownloader.running = false;
                wallpaperDownloader.activeToken = token;
                wallpaperDownloader.targetDestFile = destFile;
                wallpaperDownloader.targetTransition = randomTransition;
                wallpaperDownloader.command = [
                    "python3",
                    window.scriptDir + "/download_wallpaper.py",
                    "--url", meta.fullUrl || "",
                    "--referer", meta.referer || "",
                    "--cache-dir", cacheDir,
                    "--filename", safeFileName,
                    "--dest", destFile
                ];
                wallpaperDownloader.running = true;
            }
            return;
        }

        let lookup = window.thumbLookup[safeFileName] || window.thumbLookup[window.getCleanBaseName(safeFileName)] || {};
        let finalPath = lookup.filePath || (window.srcDir + "/" + realFileName);

        window.setWallpaperOnMonitors(finalPath, randomTransition);
    }

    property bool _searchSessionActive: false

    QtObject {
        id: searchState
        property string query: ""
        property bool searched: false
        property string lastName: ""
        property int sessionId: 0
        property string _lastSavedJson: ""
        property bool _hasPersistedState: false

        readonly property string filePath: Caching.getCacheDir("wallpaper") + "/search_state.json"

        function serialized() {
            return JSON.stringify({
                query: searchState.query,
                searched: searchState.searched,
                lastName: searchState.lastName,
                sessionId: searchState.sessionId
            });
        }

        function save() {
            let data = searchState.serialized();
            if (data === searchState._lastSavedJson) return;
            searchState._lastSavedJson = data;
            searchState._hasPersistedState = true;
            searchStateFile.setText(data + "\n");
        }
    }

    FileView {
        id: searchStateFile
        path: searchState.filePath
        preload: false
        printErrors: false
    }

    readonly property int maxSearchWallpapers: 200

    function sendSearchCommand(cmd) {
        if (searchProcess.running && searchProcess.stdinEnabled) {
            searchProcess.write(cmd + "\n");
        }
    }

    function askSource(page, session) {
        let answered = false;
        let done = list => {
            if (answered || session !== window.searchSessionId) return;
            answered = true;
            let results = list ? Array.from(list).filter(it => it && /^https?:/.test(it.image)).map(it => ({
                "image": String(it.image),
                "thumb": String(it.thumb || it.image),
                "referer": String(it.referer || ""),
                "width": Number(it.width) || 0,
                "height": Number(it.height) || 0,
                "title": String(it.title || "")
            })) : null;
            window.sendSearchCommand("page " + JSON.stringify(results));
        };
        let part = sourceParts.ready.find(part => part.entry.key === window.activeSource);
        if (!part) {
            done(null);
            return;
        }
        try {
            part.item.search(window.searchQuery, page, done);
        } catch (e) {
            part.entry.context.log.error("wallpaper search failed: " + e);
            done(null);
        }
    }

    function maybeRequestMoreSearch() {
        if (window.currentFilter !== "Search" || !window.hasSearched || window.isSearchPaused) return;
        if (!searchProcess.running || window.searchStatus !== "waiting" || window._moreRequested) return;
        let total = displayModel.count;
        if (total === 0 || total >= window.maxSearchWallpapers) return;
        let remaining = (total - 1) - Math.max(0, view.currentIndex);
        let rate = (Date.now() - window._lastScrollTs > 700) ? 0 : window._scrollRate;
        let threshold = Math.min(30, Math.round(10 + rate * 1.2));
        if (remaining <= threshold) {
            let batchCount = Math.min(rate >= 8 ? 30 : 20, window.maxSearchWallpapers - total);
            window._moreRequested = true;
            window.searchStatus = "searching";
            window.sendSearchCommand("more " + batchCount);
        }
    }

    onIsSearchPausedChanged: {
        if (!searchProcess.running) return;
        window.sendSearchCommand(isSearchPaused ? "pause" : "run");
        Quickshell.execDetached([
            window.scriptDir + "/search_control.sh",
            isSearchPaused ? "pause" : "run",
            Caching.getRunDir("wallpaper")
        ]);
        if (!isSearchPaused) {
            Qt.callLater(function() { if (!window._destroyed) window.maybeRequestMoreSearch(); });
        }
    }

    function selectCurrentWallpaperTabAndFocus() {
        if (!window.targetWallName) {
            window.applyFilters(true);
            return;
        }

        let isVid = window.isVideoTarget(window.targetWallName);
        if (window.currentFilter === "Search") {
            window._silentFilterChange = true;
            window.currentFilter = isVid ? "Video" : "All";
            window._silentFilterChange = false;
        } else if (window.currentFilter === "Video") {
            if (!isVid) {
                window._silentFilterChange = true;
                window.currentFilter = "All";
                window._silentFilterChange = false;
            }
        } else if (window.currentFilter !== "All" && window.currentFilter !== "History" && window.currentFilter !== "Favorites") {
            let b = window.bucketMap[window.targetWallName] || window.bucketMap[window.getCleanName(window.targetWallName)] || window.bucketMap[window.getCleanBaseName(window.targetWallName)] || "";
            if (b && b !== window.currentFilter) {
                window._silentFilterChange = true;
                window.currentFilter = "All";
                window._silentFilterChange = false;
            } else if (window.currentFilter !== "All" && !window.isListFilter(window.currentFilter)) {
                let b = window.bucketMap[window.targetWallName] || window.bucketMap[window.getCleanName(window.targetWallName)] || window.bucketMap[window.getCleanBaseName(window.targetWallName)] || "";
                if (b !== window.currentFilter) {
                    window._silentFilterChange = true;
                    window.currentFilter = "All";
                    window._silentFilterChange = false;
                }
            }
        }
        window.applyFilters(true);
    }

    function refreshForDisplay() {
        window._refreshedForDisplay = true;
        let scName = masterWindow.screen ? masterWindow.screen.name : "";
        let activeWallpaper = Wallpaper.getWallpaper(scName);
        window.initialFocusSet = false;
        if (activeWallpaper !== "") {
            window.trackerResolved = true;
            let newTarget = (window.widgetArg !== "") ? window.widgetArg : activeWallpaper;
            if (newTarget !== "") {
                window.targetWallName = newTarget;
            }
        } else {
            window.trackerResolved = false;
            wallpaperMonitorTracker.running = false;
            wallpaperMonitorTracker.running = true;
        }
        wallpaperHistoryReader.reload();
        window.isFilterAnimating = true;
        filterAnimationTimer.restart();

        if (window.currentFilter !== "Search") {
            if (displayModel.count === 0) {
                window.syncFromSrcModel();
            }
            window.selectCurrentWallpaperTabAndFocus();
        } else if (window.hasSearched) {
            window.searchIndexRestored = false;
            window.isSearchPaused = false;
            window.trySearchFocus();
            window.syncSearchModel();
        }
    }

    onVisibleChanged: {
        if (!visible) {
            window._refreshedForDisplay = false;
            window.isExiting = false;
            exitAnim.stop();
            window.initialFocusSet = false;
            window.allowAddAnimation = false;
            window.searchIndexRestored = false;
            window.isApplying = false;
            window.isMonitorSelectorOpen = false;
            window.resetPreviewPlayer();
            if (window.hasSearched) {
                window.isSearchPaused = true;
                searchState.query = searchInput.text;
                searchState.searched = window.hasSearched;
                searchState.lastName = window.lastSearchName;
                searchState.sessionId = window.searchSessionId;
                searchState.save();
                Quickshell.execDetached([
                    window.scriptDir + "/search_control.sh",
                    "pause",
                    Caching.getRunDir("wallpaper")
                ]);
            } else {
                if (searchState._hasPersistedState) {
                    searchState.save();
                }
                if (searchProcess.running || window._searchSessionActive) {
                    window._searchSessionActive = false;
                    window.sendSearchCommand("stop");
                    searchProcess.running = false;
                    Quickshell.execDetached([
                        window.scriptDir + "/search_control.sh",
                        "stop",
                        Caching.getRunDir("wallpaper")
                    ]);
                }
            }
            Qt.callLater(function() {
                if (!window._destroyed && !window.visible) gc();
            });
        } else {
            window.pickerStyle = window.configuredStyle;
            window.isExiting = false;
            exitAnim.stop();
            window.loadMonitors();
            if (window.hasSearched) window.isSearchPaused = false;
            if (!window._refreshedForDisplay) {
                window.refreshForDisplay();
            } else if (window.currentFilter !== "Search") {
                window.selectCurrentWallpaperTabAndFocus();
            } else if (displayModel.count > 0 && view.currentIndex >= 0) {
                window.snapToIndex(view.currentIndex);
            }
            focusTimer.restart();
        }
    }

    property bool isLoading: srcModel.status === FolderListModel.Loading

    property bool showSpinner: window.isDownloadingWallpaper ||
                               (window.currentFilter === "Search" && window.isSearchRunning && !window.isSearchPaused) ||
                               (window.currentFilter !== "Search" && window.isLoading)

    property string currentNotification: {
        if (window.isDownloadingWallpaper) return I18n.t("wallpaper.notifications.downloading");
        if (window.downloadErrorMessage !== "") return window.downloadErrorMessage;
        if (window.currentFilter === "Search") {
            if (!window.hasSearched) return I18n.t("wallpaper.notifications.type_to_search");
            if (window.isSearchRunning) {
                if (window.visibleItemCount === 0) return I18n.t("wallpaper.notifications.searching_ddg");
                return I18n.t("wallpaper.notifications.generating_thumbnails");
            }
            if (window.searchStatus === "rate_limited") return I18n.t("wallpaper.notifications.search_rate_limited", "Search rate limited, try again soon");
            if (window.searchStatus === "error") return I18n.t("wallpaper.notifications.search_failed", "Search failed");
            if (window.visibleItemCount === 0) return I18n.t("wallpaper.notifications.no_wallpapers_found");
            return "";
        }
        if (isLoading) return I18n.t("wallpaper.notifications.generating_thumbnails");
        if (window.visibleItemCount === 0) return I18n.t("wallpaper.notifications.no_wallpapers_found");
        if (window.currentFilter === "All" || window.currentFilter === "History") return "";
        if (window.currentFilter === "Favorites") return I18n.t("wallpaper.notifications.favorites", "Favorites");
        if (window.currentFilter === "Video") return I18n.t("wallpaper.notifications.videos");
        if (window.isPluginFilter(window.currentFilter)) {
            let part = window.pluginFilters.find(part => part.entry.key === window.currentFilter);
            return part ? part.entry.name : "";
        }
        return window.currentFilter;
    }

    property bool showNotification: !window.isStartup && currentNotification !== ""

    onWidgetArgChanged: {
        if (widgetArg !== "") {
            targetWallName = widgetArg;
            initialFocusSet = false;
            selectCurrentWallpaperTabAndFocus();
        }
    }

    Timer {
        id: allowAddAnimationTimer
        interval: 300
        onTriggered: window.allowAddAnimation = true
    }

    function trySearchFocus() {
        if (window.searchIndexRestored || searchProxyModel.count === 0) return;
        if (window.lastSearchName === "") {
             window.searchIndexRestored = true;
             return;
        }
        window.applyFilters(true);
        window.searchIndexRestored = true;
    }

    function updateVisibleCount() {
        window.visibleItemCount = displayModel.count;
    }

    function triggerOnlineSearch() {
        if (searchInput.text.trim() === "" || window.isApplying) return;

        searchInput.focus = false;
        window.allowAddAnimation = false;
        window.isModelChanging = true;
        window.searchSessionId++;
        view.setSettledIndex(-1, true);
        searchProxyModel.clear();
        displayModel.clear();
        searchBatchTimer.stop();
        window._pendingSearchItems = [];
        window.searchSeenKeys = ({});
        window.searchMetaLookup = ({});
        window.searchMetaVersion++;
        window.downloadErrorMessage = "";
        downloadErrorTimer.stop();
        window._lastSearchFolderCount = 0;
        window.lastSearchName = "";
        searchState.lastName = "";
        searchState.sessionId = window.searchSessionId;
        window.isModelChanging = false;

        window.searchIndexRestored = true;
        window.isOnlineSearch = true;
        window.hasSearched = true;
        window.searchStatus = "searching";
        window.visibleItemCount = 0;
        searchState.searched = true;
        searchState.query = searchInput.text.trim();
        searchState.save();
        window.isSearchPaused = false;
        window.searchQuery = searchInput.text.trim();
        window._lastFilter = window.currentFilter;
        window.currentFilter = "Search";

        let rawSearchDir = decodeURIComponent(window.searchDir.replace(/^file:\/\//, ""));
        let currentSession = window.searchSessionId;
        let provider = Config.getSetting("wallpaperSearchProvider", "ddg");
        window.activeSource = sourceParts.ready.some(part => part.entry.key === provider) ? provider : "";
        if (window.activeSource !== "") provider = "plugin";
        else if (provider !== "wallhaven") provider = "ddg";
        let dpr = (typeof Screen !== "undefined" && Screen.devicePixelRatio > 0) ? Screen.devicePixelRatio : 1;
        let screenW = Math.max(1, Math.round(((typeof Screen !== "undefined" && Screen.width > 0) ? Screen.width : 1920) * dpr));
        let screenH = Math.max(1, Math.round(((typeof Screen !== "undefined" && Screen.height > 0) ? Screen.height : 1080) * dpr));

        window._moreRequested = false;
        window._scrollRate = 0;
        window._lastScrollTs = 0;
        window.sendSearchCommand("stop");
        searchProcess.running = false;
        searchProcess.activeSession = currentSession;
        searchProcess.command = [
            "python3", "-u",
            window.scriptDir + "/search_worker.py",
            "--query", window.searchQuery,
            "--session", String(currentSession),
            "--provider", provider,
            "--search-dir", rawSearchDir,
            "--cache-dir", Caching.getCacheDir("wallpaper"),
            "--run-dir", window.searchRunDir,
            "--width", String(screenW),
            "--height", String(screenH),
            "--max-results", String(window.maxSearchWallpapers),
            "--max-pages", "0",
            "--batch-size", "20",
            "--on-demand"
        ];
        searchProcess.running = true;
        window._searchSessionActive = true;
        view.forceActiveFocus();
    }

    readonly property string homeDir: "file://" + Quickshell.env("HOME")
    readonly property string searchRunDir: Caching.xdgRuntimeDir !== "" ? Caching.getRunDir("wallpaper") : Caching.getCacheDir("wallpaper")
    readonly property string searchDir: "file://" + window.searchRunDir + "/search_thumbs"

    readonly property real itemWidth: window.s(400)
    readonly property real itemHeight: window.s(420)
    readonly property real borderWidth: window.s(3)
    readonly property real spacing: window.s(10)
    readonly property real skewFactor: -0.35
    readonly property real selectedCenterOffset: (window.skewFactor * (window.itemHeight)) / 2
    readonly property real classicImageWidth: (window.itemWidth * 1.5) + ((window.itemHeight + window.s(30)) * Math.abs(window.skewFactor)) + window.s(50)
    readonly property real classicImageHeight: window.itemHeight + window.s(30)
    readonly property int classicDecodeWidth: Math.round((window.itemWidth * 1.5) + ((window.itemHeight + window.s(30)) * 0.35) + window.s(50))
    readonly property int classicDecodeHeight: Math.round(window.itemHeight + window.s(30))

    Timer { id: scrollThrottle; interval: 140 }
    property bool isFilterAnimating: false
    Timer { id: filterAnimationTimer; interval: 300; onTriggered: window.isFilterAnimating = false }
    property bool isItemAnimating: false
    Timer { id: itemAnimationTimer; interval: 400; onTriggered: window.isItemAnimating = false }

    function getHistoryItems() {
        let items = [];
        let seen = {};
        
        let listToUse = window.historyList.slice();
        let currentClean = window.getCleanBaseName(window.targetWallName);
        if (currentClean !== "") {
            let existingIdx = -1;
            for (let k = 0; k < listToUse.length; k++) {
                if (window.getCleanBaseName(listToUse[k]) === currentClean) {
                    existingIdx = k;
                    break;
                }
            }
            if (existingIdx !== -1) {
                listToUse.splice(existingIdx, 1);
            }
            listToUse.unshift(window.targetWallName);
        }

        for (let i = 0; i < listToUse.length; i++) {
            let hName = listToUse[i];
            let cleanH = window.getCleanBaseName(hName);
            if (!cleanH || seen[cleanH]) continue;

            let lookup = window.thumbLookup[cleanH] || window.thumbLookup[hName];
            if (lookup && lookup.fileName && !seen[lookup.fileName]) {
                items.push({
                    "fileName": lookup.fileName,
                    "filePath": lookup.filePath,
                    "fileUrl": String(lookup.fileUrl),
                    "posterPath": lookup.posterPath || "",
                    "posterUrl": String(lookup.posterUrl || ""),
                    "isVideo": !!lookup.isVideo,
                    "hex": lookup.hex || "#808080",
                    "bucket": "History"
                });
                seen[cleanH] = true;
                seen[lookup.fileName] = true;
            }
        }
        return items;
    }

    function getRecentlyAddedItems() {
        let entries = [];
        for (let i = 0; i < srcModel.count; i++) {
            let fn = srcModel.get(i, "fileName");
            if (fn) entries.push({ "name": String(fn), "time": +srcModel.get(i, "fileModified") });
        }
        entries.sort((a, b) => b.time - a.time);

        let items = [];
        let seen = {};
        for (let i = 0; i < entries.length; i++) {
            let name = entries[i].name;
            let lookup = window.thumbLookup[name] || window.thumbLookup[window.getCleanBaseName(name)];
            if (!lookup || !lookup.fileName || seen[lookup.fileName]) continue;
            seen[lookup.fileName] = true;
            items.push({
                "fileName": lookup.fileName,
                "filePath": lookup.filePath,
                "fileUrl": String(lookup.fileUrl),
                "posterPath": lookup.posterPath || "",
                "posterUrl": String(lookup.posterUrl || ""),
                "isVideo": !!lookup.isVideo,
                "hex": lookup.hex || "#808080",
                "bucket": "History"
            });
        }
        return items;
    }

    function namedItems(names, bucket) {
        let items = [];
        let seen = {};
        for (let i = 0; i < names.length; i++) {
            let name = names[i];
            let clean = window.getCleanBaseName(name);
            if (!clean || seen[clean]) continue;
            let lookup = window.thumbLookup[clean] || window.thumbLookup[name];
            if (!lookup || !lookup.fileName) continue;
            seen[clean] = true;
            items.push({
                "fileName": lookup.fileName,
                "filePath": lookup.filePath,
                "fileUrl": String(lookup.fileUrl),
                "posterPath": lookup.posterPath || "",
                "posterUrl": String(lookup.posterUrl || ""),
                "isVideo": !!lookup.isVideo,
                "hex": lookup.hex || "#808080",
                "bucket": bucket
            });
        }
        return items;
    }

    function syncFromSrcModel() {
        if (srcModel.status !== FolderListModel.Ready || srcModel.count === 0) return;

        if ((localProxyModel.count > 0 || videoProxyModel.count > 0) &&
            srcModel.count === (localProxyModel.count + videoProxyModel.count)) {
            return;
        }

        let localItems = [];
        let videoItems = [];
        let seen = {};
        let newSrcLookup = Object.assign({}, window.srcNameLookup);
        let newThumbLookup = Object.assign({}, window.thumbLookup);
        let newColorMap = Object.assign({}, window.colorMap);
        let newBucketMap = Object.assign({}, window.bucketMap);

        for (let i = 0; i < srcModel.count; i++) {
            let fn = srcModel.get(i, "fileName");
            let fu = srcModel.get(i, "fileUrl");
            if (!fn) continue;
            let sFn = String(fn);
            if (seen[sFn]) continue;
            seen[sFn] = true;

            let sFu = String(fu);
            let clean = window.getCleanName(sFn);
            let base = window.getCleanBaseName(sFn);
            let isVid = window.isVideoTarget(sFn) || sFn.toLowerCase().match(/\.(mp4|mkv|mov|webm)$/) !== null;

            let cached = newThumbLookup[sFn] || newThumbLookup[clean] || newThumbLookup[base];
            let itemHex = (cached && cached.hex) ? cached.hex : "#808080";
            let itemBucket = (cached && cached.bucket && cached.bucket !== "Video") ? cached.bucket : window.getBucketFromHex(itemHex);

            let item = cached ? Object.assign({}, cached, { isVideo: isVid, bucket: itemBucket }) : {
                "fileName": sFn,
                "filePath": decodeURIComponent(sFu.replace("file://", "")),
                "fileUrl": sFu,
                "isVideo": isVid,
                "posterPath": "",
                "posterUrl": "",
                "hex": itemHex,
                "bucket": itemBucket
            };

            newSrcLookup[sFn] = sFn;
            newSrcLookup[clean] = sFn;
            newSrcLookup[base] = sFn;

            newThumbLookup[sFn] = item;
            newThumbLookup[clean] = item;
            newThumbLookup[base] = item;

            newColorMap[sFn] = item.hex;
            newBucketMap[sFn] = item.bucket;

            if (isVid) videoItems.push(item);
            localItems.push(item);
        }

        window.srcNameLookup = newSrcLookup;
        window.thumbLookup = newThumbLookup;
        window.colorMap = newColorMap;
        window.bucketMap = newBucketMap;
        window.cacheVersion++;

        if (localProxyModel.count === 0 && videoProxyModel.count === 0) {
            const order = { "Red": 1, "Orange": 2, "Yellow": 3, "Green": 4, "Blue": 5, "Purple": 6, "Pink": 7, "Monochrome": 8 };
            localItems.sort((a, b) => {
                let oA = order[a.bucket] || 10;
                let oB = order[b.bucket] || 10;
                if (oA !== oB) return oA - oB;
                return String(a.fileName).localeCompare(String(b.fileName));
            });
            videoItems.sort((a, b) => String(a.fileName).localeCompare(String(b.fileName)));
            if (localItems.length > 0) localProxyModel.append(localItems);
            if (videoItems.length > 0) videoProxyModel.append(videoItems);
            if (window.currentFilter !== "Search") {
                window.selectCurrentWallpaperTabAndFocus();
            }
        }
    }

    FolderListModel {
        id: srcModel
        folder: Caching.fileUrl(window.srcDir)
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.gif", "*.bmp", "*.mp4", "*.mkv", "*.mov", "*.webm", "*.JPG", "*.JPEG", "*.PNG", "*.WEBP", "*.GIF", "*.BMP", "*.MP4", "*.MKV", "*.MOV", "*.WEBM"]
        caseSensitive: true
        showDirs: false
        onCountChanged: {
            window.syncFromSrcModel();
            if (window.isDownloadingWallpaper && window.isDownloaded(window.currentDownloadName)) {
                window.isDownloadingWallpaper = false;
            }
            indexerDebounceTimer.restart();
        }
        onStatusChanged: {
            if (status === FolderListModel.Ready) {
                window.syncFromSrcModel();
                indexerDebounceTimer.restart();
            }
        }
    }

    Timer {
        id: indexerDebounceTimer
        interval: 150
        repeat: false
        onTriggered: window.triggerIndexer()
    }

    FileView {
        id: searchStateReader
        printErrors: false
        onLoaded: {
            let trimmed = text().trim();
            if (trimmed.length === 0) return;
            try {
                let data = JSON.parse(trimmed);
                if (data && typeof data === "object") {
                    searchState.query = data.query || "";
                    searchState.searched = !!data.searched;
                    searchState.lastName = data.lastName || "";
                    searchState.sessionId = data.sessionId || 0;
                    searchState._lastSavedJson = searchState.serialized();
                    searchState._hasPersistedState = true;

                    if (searchState.searched) {
                        window._searchSessionActive = true;
                        searchInput.text = searchState.query;
                        window.searchQuery = searchState.query;
                        window.hasSearched = true;
                        window.lastSearchName = searchState.lastName;
                        window.searchSessionId = searchState.sessionId;
                        window.searchStatus = "done";
                        window.isSearchPaused = true;
                        searchMetaReader.reload();
                    }
                }
            } catch (e) { console.warn("WallpaperPicker: restoring search state failed", e); }
        }
    }

    FileView {
        id: searchMetaReader
        printErrors: false
        onLoaded: {
            let trimmed = text().trim();
            if (trimmed.length === 0) return;
            try {
                let data = JSON.parse(trimmed);
                if (!data || typeof data !== "object" || !Array.isArray(data.items)) return;
                let map = window.searchMetaLookup || {};
                for (let i = 0; i < data.items.length; i++) {
                    let it = data.items[i];
                    if (it && it.fileName) {
                        map[it.fileName] = {
                            fullUrl: it.fullUrl || "",
                            referer: it.referer || "",
                            width: Number(it.width || 0),
                            height: Number(it.height || 0),
                            title: it.title || ""
                        };
                    }
                }
                window.searchMetaLookup = map;
                window.searchMetaVersion++;
                if (!searchProcess.running && window.hasSearched && searchProxyModel.count === 0) {
                    if (data.sessionId === undefined || Number(data.sessionId) === window.searchSessionId || window.searchSessionId === 0) {
                        window.appendSearchBatch(data.items);
                    }
                }
            } catch (e) { console.warn("WallpaperPicker: parsing search metadata failed", e); }
        }
    }

    FileView {
        id: indexDiskReader
        printErrors: false
        onLoaded: {
            let trimmed = text().trim();
            if (trimmed.length === 0) return;
            try {
                let data = JSON.parse(trimmed);
                if (data && data.srcDir === window.srcDir) {
                    window.loadIndexData(data);
                }
            } catch (e) { console.warn("WallpaperPicker: parsing wallpaper index failed", e); }
        }
    }

    Process {
        id: indexProcess
        running: false
        command: [
            "serpantinum-core",
            "wallpaper",
            "index",
            window.srcDir,
            Caching.getCacheDir("wallpaper"),
            Caching.getRunDir("wallpaper")
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let trimmed = this.text ? this.text.trim() : "";
                if (trimmed.length > 0) {
                    try {
                        let data = JSON.parse(trimmed);
                        window.loadIndexData(data);
                    } catch (e) { console.warn("WallpaperPicker: parsing wallpaper index failed", e); }
                }
            }
        }
    }

    function triggerIndexer() {
        if (indexProcess.running) {
            indexProcess.running = false;
        }
        indexProcess.running = true;
    }

    function itemsEqualToModel(model, newItems) {
        if (model.count !== newItems.length) return false;
        for (let i = 0; i < newItems.length; i++) {
            let e = model.get(i);
            if (e.fileName !== newItems[i].fileName ||
                e.fileUrl !== newItems[i].fileUrl ||
                e.posterUrl !== newItems[i].posterUrl ||
                e.hex !== newItems[i].hex ||
                e.bucket !== newItems[i].bucket ||
                !!e.isVideo !== !!newItems[i].isVideo) {
                return false;
            }
        }
        return true;
    }

    function loadIndexData(data) {
        if (!data || !data.items) return;

        let localItems = [];
        let videoItems = [];
        let seen = {};
        let newSrcLookup = {};
        let newThumbLookup = {};
        let newColorMap = {};
        let newBucketMap = {};

        for (let i = 0; i < data.items.length; i++) {
            let item = data.items[i];
            if (!item || !item.fileName) continue;
            let fname = String(item.fileName);
            if (seen[fname]) continue;
            seen[fname] = true;

            let clean = window.getCleanName(fname);
            let base = window.getCleanBaseName(fname);

            newSrcLookup[fname] = fname;
            newSrcLookup[clean] = fname;
            newSrcLookup[base] = fname;

            newThumbLookup[fname] = item;
            newThumbLookup[clean] = item;
            newThumbLookup[base] = item;

            let isVid = !!item.isVideo || window.isVideoTarget(fname) || fname.toLowerCase().match(/\.(mp4|mkv|mov|webm)$/) !== null;
            item.isVideo = isVid;

            let hexVal = item.hex || "#808080";
            let colorBucket = (item.bucket && item.bucket !== "Video") ? item.bucket : window.getBucketFromHex(hexVal);
            item.bucket = colorBucket;

            newColorMap[fname] = hexVal;
            newBucketMap[fname] = colorBucket;

            if (isVid) {
                videoItems.push(item);
            }
            localItems.push(item);
        }

        const order = { "Red": 1, "Orange": 2, "Yellow": 3, "Green": 4, "Blue": 5, "Purple": 6, "Pink": 7, "Monochrome": 8 };
        localItems.sort((a, b) => {
            let oA = order[a.bucket] || 10;
            let oB = order[b.bucket] || 10;
            if (oA !== oB) return oA - oB;
            return String(a.fileName).localeCompare(String(b.fileName));
        });
        videoItems.sort((a, b) => String(a.fileName).localeCompare(String(b.fileName)));

        let localChanged = !window.itemsEqualToModel(localProxyModel, localItems);
        let videoChanged = !window.itemsEqualToModel(videoProxyModel, videoItems);

        if (!localChanged && !videoChanged) return;

        window.srcNameLookup = newSrcLookup;
        window.thumbLookup = newThumbLookup;
        window.colorMap = newColorMap;
        window.bucketMap = newBucketMap;
        window.cacheVersion++;

        window.isModelChanging = true;
        let wasAllowing = window.allowAddAnimation;
        window.allowAddAnimation = false;

        if (localChanged) {
            localProxyModel.clear();
            if (localItems.length > 0) localProxyModel.append(localItems);
        }
        if (videoChanged) {
            videoProxyModel.clear();
            if (videoItems.length > 0) videoProxyModel.append(videoItems);
        }

        if (window.currentFilter !== "Search") {
            window.selectCurrentWallpaperTabAndFocus();
        }

        if (wasAllowing) allowAddAnimationTimer.restart();
        window.isModelChanging = false;
    }

    function stepToNextValidIndex(direction) {
        if (displayModel.count === 0) return;
        window.initialFocusSet = true;

        let nextIdx = view.currentIndex + direction;
        if (Math.abs(direction) > 1) nextIdx = Math.max(0, Math.min(displayModel.count - 1, nextIdx));
        if (nextIdx >= 0 && nextIdx < displayModel.count) {
            view.currentIndex = nextIdx;
        }
    }

    function cycleFilter(direction) {
        let currentIdx = -1;
        let allFilterNames = window.filterData.map(f => f.name).concat(["Search"]);
        for (let i = 0; i < allFilterNames.length; i++) {
            if (allFilterNames[i] === window.currentFilter) { currentIdx = i; break; }
        }
        if (currentIdx !== -1) {
            let nextIdx = (currentIdx + direction + allFilterNames.length) % allFilterNames.length;
            window.setFilter(allFilterNames[nextIdx]);
        }
    }

    function scrollToAnchor(filter) {
        if (filter === "All") {
            if (displayModel.count > 0) view.currentIndex = 0;
            return;
        }
        for (let i = 0; i < displayModel.count; i++) {
            if (displayModel.get(i).bucket === filter) {
                view.currentIndex = i;
                return;
            }
        }
    }

    function setFilter(newFilter) {
        if (window.isApplying || (window.currentFilter === newFilter && !window._silentFilterChange)) return;
        if (window._silentFilterChange) return;

        let isAnchorSwitch = !!window.localModeMap[window.currentFilter] && !!window.localModeMap[newFilter];

        window.allowAddAnimation = false;

        let returningFromSearch = (window.currentFilter === "Search" && newFilter !== "Search");
        window._lastFilter = window.currentFilter;
        window.currentFilter = newFilter;

        if (newFilter === "History") {
            wallpaperHistoryReader.reload();
        }

        Qt.callLater(() => {
            if (window._destroyed) return;
            if (newFilter === "Search" && !window.hasSearched) {
                if (typeof searchInput.forceInputFocus === "function") searchInput.forceInputFocus();
                else searchInput.forceActiveFocus();
            } else {
                view.forceActiveFocus();
            }
            if (isAnchorSwitch) {
                window.isAnchorScrolling = true;
                anchorScrollTimer.restart();
                window.scrollToAnchor(newFilter);
            } else {
                window.isModelChanging = true;
                window.isFilterAnimating = true; filterAnimationTimer.restart();
                if (returningFromSearch) window.searchIndexRestored = false;
                window.applyFilters(true);
                window.isModelChanging = false;
            }
        });
    }

    function applyFilters(forceSnap) {
        let sourceModel = window.activeModel;

        window.isModelChanging = true;
        window.resetPreviewPlayer();

        let focusName = (window.currentFilter === "Search" && window.hasSearched && !window.trackerResolved) ? window.lastSearchName : window.targetWallName;
        let cleanTarget = window.getCleanBaseName(focusName);
        let fullTarget = window.getCleanName(focusName);
        let keepIndex = window.initialFocusSet || cleanTarget === "" || window.currentFilter === "Search";

        let isLocalMode = !!window.localModeMap[window.currentFilter];
        let wasLocalMode = !!window.localModeMap[window._lastFilterApplied];

        let canReuseDisplay = false;
        if (displayModel.count > 0 && window._lastProxyVersion === window.cacheVersion) {
            if (isLocalMode && wasLocalMode) {
                canReuseDisplay = true;
            } else if (window.currentFilter === window._lastFilterApplied && !window.isListFilter(window.currentFilter)) {
                canReuseDisplay = true;
            }
        }

        if (canReuseDisplay) {
            let targetIndex = -1;
            let anchorIndex = -1;

            if (cleanTarget !== "") {
                for (let i = 0; i < displayModel.count; i++) {
                    let it = displayModel.get(i);
                    let fn = it ? (it.fileName || "") : "";
                    if (fn && (fn === focusName || fn === fullTarget || window.getCleanName(fn) === fullTarget || window.getCleanBaseName(fn) === cleanTarget)) {
                        targetIndex = i;
                        break;
                    }
                }
            }

            if (isLocalMode && window.currentFilter !== "All") {
                for (let i = 0; i < displayModel.count; i++) {
                    let it = displayModel.get(i);
                    if (it && it.bucket === window.currentFilter) {
                        anchorIndex = i;
                        break;
                    }
                }
            }

            let indexToFocus = targetIndex !== -1 ? targetIndex : (anchorIndex !== -1 ? anchorIndex : (keepIndex && view.currentIndex >= 0 && view.currentIndex < displayModel.count ? view.currentIndex : 0));
            window.jumpToLastOnFilterChange = false;

            if (indexToFocus !== -1 && displayModel.count > 0) {
                view.setSettledIndex(window.isScrollingBlocked ? 0 : indexToFocus, true);
                view.currentIndex = indexToFocus;
                if (forceSnap) {
                    window.snapToIndex(indexToFocus);
                    view.currentIndex = indexToFocus;
                }

                if (targetIndex !== -1 || cleanTarget === "") {
                    window.initialFocusSet = true;
                }

                if (indexToFocus >= 0 && indexToFocus < displayModel.count && isLocalMode) {
                    let bucket = displayModel.get(indexToFocus).bucket || "All";
                    if (indexToFocus === 0) bucket = "All";
                    if (window.currentFilter !== bucket && !!window.localModeMap[bucket]) {
                        window._silentFilterChange = true;
                        window.currentFilter = bucket;
                        window._silentFilterChange = false;
                    }
                }

                if (window.currentFilter === "Search") window.searchIndexRestored = true;
                allowAddAnimationTimer.restart();
            }

            window._lastFilterApplied = window.currentFilter;
            window.isModelChanging = false;
            return;
        }

        let newItems = [];
        let seenNames = {};
        let firstValidIndex = -1;
        let lastValidIndex = -1;
        let targetIndex = -1;
        let anchorIndex = -1;

        if (isLocalMode) {
            if (window._cachedLocalVersion !== window.cacheVersion || window._cachedLocalItems.length !== localProxyModel.count) {
                let built = [];
                let builtSeen = {};
                for (let i = 0; i < localProxyModel.count; i++) {
                    let it = localProxyModel.get(i);
                    if (!it || !it.fileName) continue;
                    let fname = it.fileName;
                    if (builtSeen[fname]) continue;
                    builtSeen[fname] = true;
                    built.push({
                        "fileName": fname,
                        "filePath": it.filePath || "",
                        "fileUrl": String(it.fileUrl),
                        "posterPath": it.posterPath || "",
                        "posterUrl": String(it.posterUrl || ""),
                        "isVideo": !!it.isVideo,
                        "hex": it.hex || "#808080",
                        "bucket": it.bucket || "Monochrome"
                    });
                }
                window._cachedLocalItems = built;
                window._cachedLocalVersion = window.cacheVersion;
            }

            newItems = window._cachedLocalItems;
            if (newItems.length > 0) {
                firstValidIndex = 0;
                lastValidIndex = newItems.length - 1;
                for (let i = 0; i < newItems.length; i++) {
                    let fname = newItems[i].fileName;
                    if (targetIndex === -1 && cleanTarget !== "") {
                        if (fname === focusName || fname === fullTarget || window.getCleanName(fname) === fullTarget || window.getCleanBaseName(fname) === cleanTarget) {
                            targetIndex = i;
                        }
                    }
                    if (anchorIndex === -1 && newItems[i].bucket === window.currentFilter) {
                        anchorIndex = i;
                    }
                    if ((targetIndex !== -1 || cleanTarget === "") && (anchorIndex !== -1 || window.currentFilter === "All")) {
                        break;
                    }
                }
            }
        } else if (window.isListFilter(window.currentFilter)) {
            let histItems = window.isPluginFilter(window.currentFilter) ? window.pluginFilterItems() : window.currentFilter !== "History" ? window.namedItems(window.favoritesList, "Favorites") : (window.recentMode === "added" ? window.getRecentlyAddedItems() : window.getHistoryItems());
            for (let h = 0; h < histItems.length; h++) {
                let fname = histItems[h].fileName;
                if (!fname || seenNames[fname]) continue;
                seenNames[fname] = true;

                newItems.push({
                    "fileName": fname,
                    "filePath": histItems[h].filePath || "",
                    "fileUrl": histItems[h].fileUrl,
                    "posterPath": histItems[h].posterPath || "",
                    "posterUrl": histItems[h].posterUrl || "",
                    "isVideo": !!histItems[h].isVideo,
                    "hex": histItems[h].hex || "#808080",
                    "bucket": window.currentFilter
                });

                let currentIndex = newItems.length - 1;
                if (firstValidIndex === -1) firstValidIndex = currentIndex;
                lastValidIndex = currentIndex;

                if (targetIndex === -1 && cleanTarget !== "") {
                    if (fname === focusName || fname === fullTarget || window.getCleanName(fname) === fullTarget || window.getCleanBaseName(fname) === cleanTarget) {
                        targetIndex = currentIndex;
                    }
                }
            }
        } else if (window.currentFilter === "Search" || window.currentFilter === "Video") {
            if (sourceModel && sourceModel.count > 0) {
                for (let i = 0; i < sourceModel.count; i++) {
                    let it = sourceModel.get(i);
                    let fname = it ? (it.fileName || "") : "";
                    if (!fname || seenNames[fname]) continue;
                    seenNames[fname] = true;

                    newItems.push({
                        "fileName": fname,
                        "filePath": it.filePath || "",
                        "fileUrl": String(it.fileUrl),
                        "posterPath": it.posterPath || "",
                        "posterUrl": String(it.posterUrl || ""),
                        "isVideo": !!it.isVideo,
                        "hex": it.hex || "#808080",
                        "bucket": window.currentFilter
                    });

                    let currentIndex = newItems.length - 1;
                    if (firstValidIndex === -1) firstValidIndex = currentIndex;
                    lastValidIndex = currentIndex;

                    if (targetIndex === -1 && cleanTarget !== "") {
                        if (fname === focusName || fname === fullTarget || window.getCleanName(fname) === fullTarget || window.getCleanBaseName(fname) === cleanTarget) {
                            targetIndex = currentIndex;
                        }
                    }
                }
            }
        }

        let isIdentical = (displayModel.count === newItems.length);
        if (isIdentical && newItems.length > 0) {
            let mid = Math.floor(newItems.length / 2);
            let last = newItems.length - 1;
            let d0 = displayModel.get(0);
            let dMid = displayModel.get(mid);
            let dLast = displayModel.get(last);
            if (!d0 || !dMid || !dLast ||
                d0.fileName !== newItems[0].fileName ||
                d0.posterUrl !== newItems[0].posterUrl ||
                dMid.fileName !== newItems[mid].fileName ||
                dLast.fileName !== newItems[last].fileName) {
                isIdentical = false;
            } else {
                for (let i = 0; i < newItems.length; i++) {
                    let d = displayModel.get(i);
                    if (!d ||
                        d.fileName !== newItems[i].fileName ||
                        d.fileUrl !== newItems[i].fileUrl ||
                        d.posterUrl !== newItems[i].posterUrl ||
                        d.bucket !== newItems[i].bucket ||
                        !!d.isVideo !== !!newItems[i].isVideo) {
                        isIdentical = false;
                        break;
                    }
                }
            }
        }

        if (!isIdentical) {
            view.setSettledIndex(-1, true);
            displayModel.clear();
            if (newItems.length > 0) {
                displayModel.append(newItems);
            }
            window.updateVisibleCount();
        }

        window._lastFilterApplied = window.currentFilter;
        window._lastProxyVersion = window.cacheVersion;

        if (window.currentFilter === "History" && window.recentMode === "added") targetIndex = firstValidIndex;
        let indexToFocus = targetIndex !== -1 ? targetIndex : (window.jumpToLastOnFilterChange && lastValidIndex !== -1 ? lastValidIndex : (displayModel.count > 0 ? (keepIndex && view.currentIndex >= 0 && view.currentIndex < displayModel.count ? view.currentIndex : 0) : -1));
        window.jumpToLastOnFilterChange = false;

        if (isLocalMode && anchorIndex !== -1 && targetIndex === -1 && forceSnap) {
             indexToFocus = anchorIndex;
        }

        if (indexToFocus !== -1 && displayModel.count > 0) {
            view.setSettledIndex(window.isScrollingBlocked ? 0 : indexToFocus, true);
            view.currentIndex = indexToFocus;
            if (forceSnap) {
                if (!isIdentical) {
                    view.forceLayout();
                }
                window.snapToIndex(indexToFocus);
                view.currentIndex = indexToFocus;
            }

            if (targetIndex !== -1 || cleanTarget === "") {
                window.initialFocusSet = true;
            }

            if (indexToFocus >= 0 && indexToFocus < displayModel.count && isLocalMode) {
                let bucket = displayModel.get(indexToFocus).bucket || "All";
                if (indexToFocus === 0 && window.currentFilter === "All") bucket = "All";
                if (window.currentFilter !== bucket && !!window.localModeMap[bucket]) {
                    window._silentFilterChange = true;
                    window.currentFilter = bucket;
                    window._silentFilterChange = false;
                }
            }

            if (window.currentFilter === "Search") window.searchIndexRestored = true;
            allowAddAnimationTimer.restart();
        } else {
            view.setSettledIndex(-1, true);
            if (window.currentFilter === "Search") {
                window.searchIndexRestored = true;
            }
        }

        window.isModelChanging = false;
    }

    Shortcut { sequence: "Left"; enabled: window.visible && !searchInput.hasFocus && !window.isScrollingBlocked && !window.isApplying; onActivated: window.stepToNextValidIndex(-1) }
    Shortcut { sequence: "Right"; enabled: window.visible && !searchInput.hasFocus && !window.isScrollingBlocked && !window.isApplying; onActivated: window.stepToNextValidIndex(1) }
    Shortcut { sequence: "Up"; enabled: window.visible && window.pickerStyle === "grid" && !searchInput.hasFocus && !window.isScrollingBlocked && !window.isApplying; onActivated: window.stepVertical(-1) }
    Shortcut { sequence: "Down"; enabled: window.visible && window.pickerStyle === "grid" && !searchInput.hasFocus && !window.isScrollingBlocked && !window.isApplying; onActivated: window.stepVertical(1) }
    Shortcut {
        sequence: "Return"
        enabled: window.visible && !searchInput.hasFocus && !window.isScrollingBlocked && !window.isApplying
        onActivated: {
            if (view.currentIndex >= 0 && view.currentIndex < displayModel.count) {
                let item = displayModel.get(view.currentIndex);
                if (item && item.fileName) window.applyWallpaper(String(item.fileName), !!item.isVideo);
            }
        }
    }
    Shortcut {
        sequence: "F"
        enabled: window.visible && !searchInput.hasFocus && !window.isScrollingBlocked && !window.isApplying && window.currentFilter !== "Search"
        onActivated: {
            if (view.currentIndex >= 0 && view.currentIndex < displayModel.count) {
                let item = displayModel.get(view.currentIndex);
                if (item && item.fileName) window.toggleFavorite(String(item.fileName));
            }
        }
    }
    Shortcut { sequence: "Tab"; enabled: window.visible && !window.isApplying; onActivated: window.cycleFilter(1) }
    Shortcut { sequence: "Backtab"; enabled: window.visible && !window.isApplying; onActivated: window.cycleFilter(-1) }

    ListModel { id: localProxyModel }
    ListModel { id: videoProxyModel }
    ListModel { id: searchProxyModel }
    ListModel { id: displayModel }
    readonly property var activeModel: window.currentFilter === "Search" ? searchProxyModel : (window.currentFilter === "Video" ? videoProxyModel : localProxyModel)

    function queueSearchItem(record) {
        if (!record || !record.fileName || !record.fileUrl) return;
        window._pendingSearchItems.push(record);
        if (searchProxyModel.count === 0 && window._pendingSearchItems.length === 1) {
            window.flushSearchBatch();
        } else if (!searchBatchTimer.running) {
            searchBatchTimer.start();
        }
    }

    function flushSearchBatch() {
        searchBatchTimer.stop();
        if (!window._pendingSearchItems || window._pendingSearchItems.length === 0) return;
        let queued = window._pendingSearchItems;
        window._pendingSearchItems = [];
        window.appendSearchBatch(queued);
    }

    function appendSearchBatch(records) {
        if (!records || records.length === 0) return;
        let batch = [];
        let meta = window.searchMetaLookup || {};
        let seen = window.searchSeenKeys || {};
        let metaUpdated = false;

        for (let i = 0; i < records.length; i++) {
            let record = records[i];
            if (!record || !record.fileName || !record.fileUrl) continue;
            let sFn = String(record.fileName);

            meta[sFn] = {
                fullUrl: record.fullUrl || "",
                referer: record.referer || "",
                width: Number(record.width || 0),
                height: Number(record.height || 0),
                title: record.title || ""
            };
            metaUpdated = true;

            if (seen[sFn]) continue;
            seen[sFn] = true;

            batch.push({
                "fileName": sFn,
                "filePath": record.filePath || decodeURIComponent(String(record.fileUrl).replace("file://", "")),
                "fileUrl": String(record.fileUrl),
                "posterPath": "",
                "posterUrl": "",
                "isVideo": false,
                "hex": "#808080",
                "bucket": "Search"
            });
        }

        if (metaUpdated) {
            window.searchMetaLookup = meta;
            window.searchSeenKeys = seen;
            window.searchMetaVersion++;
        }

        if (batch.length === 0) return;

        searchProxyModel.append(batch);

        if (window.currentFilter === "Search") {
            let isFirst = displayModel.count === 0;
            displayModel.append(batch);
            window.updateVisibleCount();

            if (isFirst) {
                view.setSettledIndex(0, true);
                view.forceLayout();
                view.currentIndex = 0;
                window.snapToIndex(0);
            }
        }
    }

    function syncSearchModel() {
        if (searchProcess.running) return;
        let currentPrefix = "ddg_" + window.searchSessionId + "_";

        if (searchFolderModel.count < window._lastSearchFolderCount) {
            window.isModelChanging = true;
            view.setSettledIndex(-1, true);
            searchProxyModel.clear();
            displayModel.clear();
            window.isModelChanging = false;
        }
        window._lastSearchFolderCount = searchFolderModel.count;

        let existingProxyNames = {};
        for (let i = 0; i < searchProxyModel.count; i++) {
            let item = searchProxyModel.get(i);
            if (item && item.fileName) existingProxyNames[item.fileName] = true;
        }

        let existingDisplayNames = {};
        if (window.currentFilter === "Search") {
            for (let i = 0; i < displayModel.count; i++) {
                let item = displayModel.get(i);
                if (item && item.fileName) existingDisplayNames[item.fileName] = true;
            }
        }

        let batchProxy = [];
        let batchDisplay = [];

        for (let i = 0; i < searchFolderModel.count; i++) {
            let fn = searchFolderModel.get(i, "fileName");
            let fu = searchFolderModel.get(i, "fileUrl");
            if (fn === undefined || String(fn).length === 0 || String(fn) === "search_map.txt") continue;

            let sFn = String(fn);
            if (window.hasSearched && !sFn.startsWith(currentPrefix)) continue;
            if (existingProxyNames[sFn]) continue;

            let item = { "fileName": sFn, "filePath": decodeURIComponent(String(fu).replace("file://", "")), "fileUrl": String(fu), "posterPath": "", "posterUrl": "", "isVideo": false, "hex": "#808080", "bucket": "Search" };

            batchProxy.push(item);
            existingProxyNames[sFn] = true;

            if (window.currentFilter === "Search" && !existingDisplayNames[sFn]) {
                batchDisplay.push(item);
                existingDisplayNames[sFn] = true;
            }
        }

        if (batchProxy.length > 0) {
            searchProxyModel.append(batchProxy);
        }

        if (window.currentFilter === "Search" && batchDisplay.length > 0) {
            let isFirstBatch = displayModel.count === 0;
            displayModel.append(batchDisplay);
            window.updateVisibleCount();

            if (isFirstBatch) {
                view.setSettledIndex(0, true);
                view.forceLayout();
                view.currentIndex = 0;
                window.snapToIndex(0);
            }
        }
    }

    FolderListModel {
        id: searchFolderModel
        folder: window.searchDir
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.gif", "*.bmp", "*.mp4", "*.mkv", "*.mov", "*.webm", "*.JPG", "*.JPEG", "*.PNG", "*.WEBP", "*.GIF", "*.BMP", "*.MP4", "*.MKV", "*.MOV", "*.WEBM"]
        caseSensitive: true
        showDirs: false
        sortField: FolderListModel.Name
        onCountChanged: window.syncSearchModel()
        onStatusChanged: { if (status === FolderListModel.Ready) window.syncSearchModel() }
    }

    Loader {
        id: ambientSnowLoader
        anchors.fill: parent
        z: -1
        active: Festive.decorations && (window.visible || window.isExiting)
        opacity: window.isReady ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
        sourceComponent: Component {
            WallpaperAmbientSnow {
                host: window
            }
        }
    }

    Loader {
        id: classicMaskPoolLoader
        active: window.isClassic && (window.visible || window.isExiting)
        visible: false
        sourceComponent: Component {
            Item {
                id: maskPool
                function maskForDist(d) {
                    let idx = Math.max(0, Math.min(6, d));
                    return maskRep.itemAt(idx);
                }
                Repeater {
                    id: maskRep
                    model: 7
                    delegate: Rectangle {
                        required property int index
                        readonly property bool enlarged: index === 0
                        readonly property real sideScale: Math.max(0.58, Math.pow(0.88, Math.max(0, index - 1)))
                        width: Math.max(0, (enlarged ? (window.itemWidth * 1.5 + window.s(4)) : (window.itemWidth * 0.48 * sideScale)) - 2 * window.borderWidth)
                        height: Math.max(0, (enlarged ? (window.itemHeight + window.s(30)) : (window.itemHeight * Math.max(0.62, Math.pow(0.90, Math.max(0, index - 1))))) - 2 * window.borderWidth)
                        radius: {
                            let baseR = ThemeBackend.borderRadius;
                            if (baseR <= 0) return 0;
                            let k = Math.min(1.0, Math.pow(baseR / 48, 2));
                            let decay = Math.max(0.45, Math.pow(0.85, index));
                            return baseR * (1.0 - k * (1.0 - decay));
                        }
                        visible: false
                        layer.enabled: width > 0 && height > 0
                    }
                }
            }
        }
    }

    ListView {
        id: view
        anchors.fill: parent
        opacity: window.isReady ? 1.0 : 0.0
        anchors.margins: window.isReady ? 0 : window.s(40)
        Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
        Behavior on anchors.margins { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }

        spacing: 0; orientation: ListView.Horizontal; clip: false
        interactive: window.isClassic && !window.isScrollingBlocked && !window.isApplying
        cacheBuffer: (window.isClassic && (window.visible || window.isExiting)) ? window.dynamicCacheBuffer : 0
        reuseItems: true

        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (width / 2) - ((window.itemWidth * 1.5 + window.s(4)) / 2) + window.selectedCenterOffset
        preferredHighlightEnd: (width / 2) + ((window.itemWidth * 1.5 + window.s(4)) / 2) + window.selectedCenterOffset

        highlightMoveDuration: (window.isFilterAnimating || window.isModelChanging) ? 0 : 400
        focus: true

        property int settledIndex: 0
        property int decorSettledIndex: 0
        Timer {
            id: decorSettleTimer
            interval: 120
            repeat: false
            onTriggered: view.decorSettledIndex = view.settledIndex
        }
        function setSettledIndex(idx, immediateDecor) {
            if (view.settledIndex !== idx) view.settledIndex = idx;
            if (immediateDecor || idx < 0) {
                decorSettleTimer.stop();
                if (view.decorSettledIndex !== idx) view.decorSettledIndex = idx;
            } else if (view.decorSettledIndex !== idx) {
                view.decorSettledIndex = -1;
                decorSettleTimer.restart();
            }
        }
        function syncSettledIndex() {
            let next = window.isScrollingBlocked ? 0 : view.currentIndex;
            view.setSettledIndex(next, window.isModelChanging);
        }

        onCurrentIndexChanged: {
            if (!window.isModelChanging) {
                view.syncSettledIndex();
            }
            window.isItemAnimating = true; itemAnimationTimer.restart();

            if (window.currentFilter === "Search") {
                if (!window.isModelChanging && window.hasSearched && window.searchIndexRestored) {
                    let now = Date.now();
                    if (window._lastScrollTs > 0) {
                        let dt = Math.max(16, now - window._lastScrollTs);
                        let instantRate = 1000.0 / dt;
                        window._scrollRate = dt > 600 ? instantRate : (window._scrollRate * 0.6 + instantRate * 0.4);
                    } else {
                        window._scrollRate = 1.0;
                    }
                    window._lastScrollTs = now;
                    if (currentIndex >= 0 && currentIndex < displayModel.count) {
                        let fname = displayModel.get(currentIndex).fileName;
                        if (fname !== undefined && fname !== "") { window.lastSearchName = String(fname); searchState.lastName = String(fname); }
                    }
                    window.maybeRequestMoreSearch();
                }
            } else {
                if (!window.isModelChanging && !window.isFilterAnimating && !window.isAnchorScrolling && !!window.localModeMap[window.currentFilter]) {
                    if (currentIndex >= 0 && currentIndex < displayModel.count) {
                        let bucket = displayModel.get(currentIndex).bucket || "All";
                        if (currentIndex === 0 && window.currentFilter === "All") bucket = "All";
                        if (window.currentFilter !== bucket && !!window.localModeMap[bucket]) {
                            window._silentFilterChange = true;
                            window.currentFilter = bucket;
                            window._silentFilterChange = false;
                        }
                    }
                }
            }
        }

        add: Transition {
            enabled: window.allowAddAnimation && !window.isModelChanging && !window.isFilterAnimating && !(window.currentFilter === "Search" && window.hasSearched && !window.isSearchPaused)
            NumberAnimation { properties: "x,y"; duration: 400; easing.type: Easing.OutCubic }
        }
        addDisplaced: Transition {
            enabled: window.allowAddAnimation && !window.isModelChanging && !window.isFilterAnimating && !(window.currentFilter === "Search" && window.hasSearched && !window.isSearchPaused)
            NumberAnimation { properties: "x,y"; duration: 400; easing.type: Easing.OutCubic }
        }
        move: Transition {
            enabled: !window.isModelChanging && !window.isFilterAnimating && !(window.currentFilter === "Search" && window.hasSearched && !window.isSearchPaused)
            NumberAnimation { properties: "x,y"; duration: 400; easing.type: Easing.OutCubic }
        }
        moveDisplaced: Transition {
            enabled: !window.isModelChanging && !window.isFilterAnimating && !(window.currentFilter === "Search" && window.hasSearched && !window.isSearchPaused)
            NumberAnimation { properties: "x,y"; duration: 400; easing.type: Easing.OutCubic }
        }
        remove: Transition {
            enabled: window.allowAddAnimation && !window.isModelChanging && !window.isFilterAnimating && !(window.currentFilter === "Search" && window.hasSearched && !window.isSearchPaused)
            NumberAnimation { properties: "x,y"; duration: 400; easing.type: Easing.OutCubic }
        }
        removeDisplaced: Transition {
            enabled: window.allowAddAnimation && !window.isModelChanging && !window.isFilterAnimating && !(window.currentFilter === "Search" && window.hasSearched && !window.isSearchPaused)
            NumberAnimation { properties: "x,y"; duration: 400; easing.type: Easing.OutCubic }
        }
        displaced: Transition {
            enabled: window.allowAddAnimation && !window.isModelChanging && !window.isFilterAnimating && !(window.currentFilter === "Search" && window.hasSearched && !window.isSearchPaused)
            NumberAnimation { properties: "x,y"; duration: 400; easing.type: Easing.OutCubic }
        }

        header: Item { width: Math.max(0, (view.width / 2) - ((window.itemWidth * 1.5) / 2) + window.selectedCenterOffset) }
        footer: Item { width: Math.max(0, (view.width / 2) - ((window.itemWidth * 1.5) / 2) - window.selectedCenterOffset) }
        model: displayModel

        MouseArea {
            anchors.fill: parent; acceptedButtons: Qt.NoButton
            enabled: window.isClassic
            onWheel: (wheel) => window.handleWheel(wheel, 1)
        }

        delegate: classicDelegate

        Component {
            id: classicDelegate
            Item {
                id: delegateRoot
                property bool isFailed: false
                property bool isPooled: false
                property bool suppressResizeAnim: false
                property bool isDestroyed: false
                readonly property bool showCardBody: window.isClassic && (window.visible || window.isExiting) && !delegateRoot.isPooled

                Component.onDestruction: {
                    delegateRoot.isDestroyed = true;
                    if (delegateRoot.isPlayingVideo || (window.globalPreviewPlayer && cardBodyLoader.item && cardBodyLoader.item.previewOutput && window.globalPreviewPlayer.videoOutput === cardBodyLoader.item.previewOutput)) {
                        window.resetPreviewPlayer();
                    }
                }

                function handleFailedImage() {
                    if (delegateRoot.isFailed) return;
                    delegateRoot.isFailed = true;
                    if (window.currentFilter === "Search") {
                        window.removeFailedWallpaper(delegateRoot.safeFileName);
                    }
                }

                ListView.onPooled: {
                    delegateRoot.isPooled = true;
                    delegateRoot.suppressResizeAnim = true;
                    if (delegateRoot.isPlayingVideo || (window.globalPreviewPlayer && cardBodyLoader.item && cardBodyLoader.item.previewOutput && window.globalPreviewPlayer.videoOutput === cardBodyLoader.item.previewOutput)) {
                        window.resetPreviewPlayer();
                        delegateRoot.isPlayingVideo = false;
                    }
                }

                ListView.onReused: {
                    delegateRoot.isPooled = false;
                    delegateRoot.isPlayingVideo = false;
                    delegateRoot.isFailed = false;
                    Qt.callLater(() => {
                        if (!delegateRoot.isDestroyed && !delegateRoot.isPooled) delegateRoot.suppressResizeAnim = false;
                    });
                }

                readonly property string safeFileName: fileName !== undefined ? String(fileName) : ""
                readonly property string itemFileUrl: fileUrl !== undefined ? String(fileUrl) : ""
                readonly property string itemPosterUrl: posterUrl !== undefined ? String(posterUrl) : ""
                readonly property bool isVideo: (model.isVideo !== undefined && model.isVideo !== null) ? !!model.isVideo : (safeFileName.toLowerCase().match(/\.(mp4|mkv|mov|webm)$/) !== null || safeFileName.startsWith("000_"))

                readonly property bool isActiveItem: !delegateRoot.isPooled && index >= 0
                readonly property bool isCurrent: isActiveItem && !window.isScrollingBlocked && view.settledIndex >= 0 && index === view.settledIndex
                readonly property bool isFakeSelected: isActiveItem && window.isScrollingBlocked && index === 0
                readonly property bool isVisuallyEnlarged: isActiveItem && view.settledIndex >= 0 && index === view.settledIndex

                readonly property int rawDist: (index >= 0 && view.settledIndex >= 0) ? Math.abs(index - view.settledIndex) : 6
                readonly property int dist: Math.min(6, rawDist)
                readonly property real sideScale: Math.max(0.58, Math.pow(0.88, Math.max(0, dist - 1)))
                readonly property real sideOpacity: 1.0

                readonly property real dynamicRadius: {
                    let baseR = ThemeBackend.borderRadius;
                    if (baseR <= 0) return 0;
                    let k = Math.min(1.0, Math.pow(baseR / 48, 2));
                    let decay = Math.max(0.45, Math.pow(0.85, dist));
                    return baseR * (1.0 - k * (1.0 - decay));
                }

                readonly property real cellWidth: isVisuallyEnlarged ? (window.itemWidth * 1.5 + window.s(4)) : (window.itemWidth * 0.48 * sideScale)
                readonly property real targetWidth: isVisuallyEnlarged ? (window.itemWidth * 1.5) : (window.itemWidth * 0.48 * sideScale)
                readonly property real targetHeight: isVisuallyEnlarged ? (window.itemHeight + window.s(30)) : (window.itemHeight * Math.max(0.62, Math.pow(0.90, Math.max(0, dist - 1))))
                property bool isPlayingVideo: false

                function toggleVideoPlay() {
                    if (isPlayingVideo) {
                        window.resetPreviewPlayer();
                        isPlayingVideo = false;
                    } else {
                        window.resetPreviewPlayer();
                        let player = window.ensurePreviewPlayer();
                        isPlayingVideo = true;
                        player.videoOutput = cardBodyLoader.item ? cardBodyLoader.item.previewOutput : null;
                        player.source = delegateRoot.itemFileUrl !== "" ? delegateRoot.itemFileUrl : Caching.fileUrl(window.srcDir + "/" + window.getOriginalFileName(delegateRoot.safeFileName));
                        player.play();
                    }
                }

                onIsVisuallyEnlargedChanged: {
                    if (!isVisuallyEnlarged) {
                        if (window.globalPreviewPlayer && cardBodyLoader.item && cardBodyLoader.item.previewOutput && window.globalPreviewPlayer.videoOutput === cardBodyLoader.item.previewOutput) {
                            window.resetPreviewPlayer();
                        }
                        isPlayingVideo = false;
                    }
                }

                readonly property bool isRemoving: window.removingFavoriteKey !== "" && window.getCleanBaseName(safeFileName) === window.removingFavoriteKey
                width: !window.isClassic ? view.width : ((isFailed || (isRemoving && window.collapsingFavorite)) ? 0 : cellWidth)
                visible: window.isClassic && (opacity > 0.01) && !isFailed
                opacity: isFailed ? 0.0 : sideOpacity
                height: !window.isClassic ? 1 : (isFailed ? 0 : targetHeight)
                anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                anchors.verticalCenterOffset: window.s(25)
                z: isVisuallyEnlarged ? 100 : Math.max(1, 50 - rawDist)

                Behavior on opacity { enabled: window.isClassic && !delegateRoot.isPooled && !delegateRoot.suppressResizeAnim; NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                Behavior on width { enabled: window.isClassic && !delegateRoot.isPooled && !delegateRoot.suppressResizeAnim && window.initialFocusSet && !window.isModelChanging && !window.isFilterAnimating; NumberAnimation { duration: isRemoving ? 280 : 400; easing.type: Easing.OutCubic } }
                Behavior on height { enabled: window.isClassic && !delegateRoot.isPooled && !delegateRoot.suppressResizeAnim && window.initialFocusSet && !window.isModelChanging && !window.isFilterAnimating; NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

                Loader {
                    id: cardBodyLoader
                    anchors.fill: parent
                    active: delegateRoot.showCardBody
                    sourceComponent: Component {
                        Item {
                            id: skewedWrapper
                            anchors.centerIn: parent
                            readonly property var previewOutput: previewOutputLoader.item

                            anchors.horizontalCenterOffset: -(window.skewFactor * height) / 2

                            width: parent.width
                            height: parent ? parent.height : 0
                            opacity: delegateRoot.isRemoving ? 0.0 : 1.0
                            scale: delegateRoot.isRemoving ? 0.85 : 1.0
                            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.InOutQuad } }
                            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.InOutQuad } }
                            transform: Matrix4x4 { property real s: window.skewFactor; matrix: Qt.matrix4x4(1, s, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }

                            MouseArea {
                                anchors.fill: parent; enabled: !window.isScrollingBlocked && !window.isApplying && !delegateRoot.isFailed
                                onClicked: { window.initialFocusSet = true; view.currentIndex = index; window.applyWallpaper(delegateRoot.safeFileName, delegateRoot.isVideo); }
                            }

                            Item {
                                id: paperContentFrame
                                anchors.fill: parent
                                anchors.margins: window.borderWidth

                                readonly property bool maskActive: delegateRoot.showCardBody && delegateRoot.visible && width > 0 && height > 0 && (paperImage.opacity > 0.001 || delegateRoot.isPlayingVideo || delegateRoot.isVideo)
                                readonly property bool useSharedMask: classicMaskPoolLoader.item !== null && Math.abs(delegateRoot.width - delegateRoot.cellWidth) < 0.5 && Math.abs(delegateRoot.height - delegateRoot.targetHeight) < 0.5
                                readonly property Item activeMask: useSharedMask ? classicMaskPoolLoader.item.maskForDist(delegateRoot.dist) : localPaperMaskLoader.item

                                Rectangle {
                                    anchors.fill: parent
                                    radius: delegateRoot.dynamicRadius
                                    color: delegateRoot.isFailed ? "transparent" : ThemeBackend.surface0
                                }

                                Loader {
                                    id: localPaperMaskLoader
                                    anchors.fill: parent
                                    active: paperContentFrame.maskActive && !paperContentFrame.useSharedMask
                                    sourceComponent: Component {
                                        Rectangle {
                                            anchors.fill: parent
                                            radius: delegateRoot.dynamicRadius
                                            visible: false
                                            layer.enabled: true
                                        }
                                    }
                                }

                                Item {
                                    anchors.fill: parent
                                    layer.enabled: paperContentFrame.maskActive && paperContentFrame.activeMask !== null
                                    layer.effect: MultiEffect {
                                        maskEnabled: true
                                        maskSource: paperContentFrame.activeMask
                                    }

                                    Image {
                                        id: paperImage
                                        anchors.centerIn: parent ? parent : undefined
                                        anchors.horizontalCenterOffset: window.s(-50)
                                        width: window.classicImageWidth
                                        height: window.classicImageHeight
                                        fillMode: Image.PreserveAspectCrop
                                        source: delegateRoot.itemPosterUrl !== "" ? delegateRoot.itemPosterUrl : (delegateRoot.isVideo ? "" : delegateRoot.itemFileUrl)
                                        asynchronous: true
                                        cache: false
                                        opacity: (status === Image.Ready && source.toString() !== "") ? 1.0 : 0.0
                                        Behavior on opacity { enabled: !delegateRoot.isPooled; NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                                        sourceSize.width: window.classicDecodeWidth
                                        sourceSize.height: window.classicDecodeHeight

                                        property int retryCount: 0
                                        onStatusChanged: {
                                            if (status === Image.Error) {
                                                let lookup = window.thumbLookup[delegateRoot.safeFileName] || window.thumbLookup[window.getCleanName(delegateRoot.safeFileName)] || window.thumbLookup[window.getCleanBaseName(delegateRoot.safeFileName)];
                                                if (lookup && lookup.posterUrl && lookup.posterUrl !== "" && paperImage.source.toString() !== lookup.posterUrl) {
                                                    paperImage.source = lookup.posterUrl;
                                                    return;
                                                }
                                                if (retryCount < 2) {
                                                    retryCount++;
                                                    imageRetryTimer.restart();
                                                } else {
                                                    delegateRoot.handleFailedImage();
                                                }
                                            } else if (status === Image.Ready) {
                                                retryCount = 0;
                                                delegateRoot.isFailed = false;
                                            }
                                        }
                                        Timer {
                                            id: imageRetryTimer
                                            interval: 300
                                            onTriggered: {
                                                if (paperImage.status === Image.Error) {
                                                    let currentSrc = paperImage.source;
                                                    paperImage.source = "";
                                                    paperImage.source = currentSrc;
                                                }
                                            }
                                        }
                                        transform: Matrix4x4 { property real s: -window.skewFactor; matrix: Qt.matrix4x4(1, s, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                                    }

                                    Loader {
                                        id: previewOutputLoader
                                        anchors.centerIn: parent ? parent : undefined
                                        anchors.horizontalCenterOffset: window.s(-50)
                                        width: window.classicImageWidth
                                        height: window.classicImageHeight
                                        active: delegateRoot.isPlayingVideo
                                        visible: delegateRoot.isPlayingVideo && window.previewPlaying
                                        sourceComponent: Component {
                                            VideoOutput {
                                                fillMode: VideoOutput.PreserveAspectCrop
                                                transform: Matrix4x4 { property real s: -window.skewFactor; matrix: Qt.matrix4x4(1, s, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                                            }
                                        }
                                    }

                                    Loader {
                                        id: videoControlsLoader
                                        anchors.fill: parent
                                        active: delegateRoot.isVideo
                                        sourceComponent: Component {
                                            Item {
                                                anchors.fill: parent

                                                Loader {
                                                    id: videoBtnGlowLoader
                                                    active: Festive.decorations
                                                    visible: videoActionButton.visible
                                                    opacity: videoActionButton.opacity
                                                    readonly property real cu: Math.max(0.5, videoActionButton.height / 44)
                                                    anchors.centerIn: videoActionButton
                                                    width: videoActionButton.width + 42 * cu
                                                    height: videoActionButton.height + 42 * cu
                                                    transform: Matrix4x4 { property real s: -window.skewFactor; matrix: Qt.matrix4x4(1, s, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                                                    sourceComponent: Component {
                                                        WallpaperControlGlow {
                                                            anchors.fill: parent
                                                            targetWidth: videoActionButton.width
                                                            targetHeight: videoActionButton.height
                                                            padX: 42 * videoBtnGlowLoader.cu
                                                            padY: 42 * videoBtnGlowLoader.cu
                                                            tintColor: (delegateRoot.isPlayingVideo && window.previewPlaying) ? Festive.gold : Festive.red
                                                            active: delegateRoot.isPlayingVideo && window.previewPlaying
                                                            running: window.christmasRunning && delegateRoot.isVisuallyEnlarged
                                                            peakAlpha: 0.42
                                                            midAlpha: 0.18
                                                        }
                                                    }
                                                }

                                                IconButton {
                                                    glassShadow: 0
                                                    id: videoActionButton
                                                    anchors.centerIn: parent
                                                    size: window.s(50)
                                                    cornerRadius: window.s(16)
                                                    iconFontSize: window.s(20)
                                                    buttonIcon: delegateRoot.isPlayingVideo && window.previewPlaying ? "󰏤" : "󰐊"
                                                    accentColor: Festive.decorations
                                                        ? (delegateRoot.isPlayingVideo && window.previewPlaying
                                                            ? Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.72)
                                                            : Qt.rgba(Qt.darker(Festive.red, 1.45).r, Qt.darker(Festive.red, 1.45).g, Qt.darker(Festive.red, 1.45).b, 0.76))
                                                        : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65)
                                                    textColor: Festive.decorations ? Festive.cream : ThemeBackend.text
                                                    opacity: (delegateRoot.isPlayingVideo && window.previewPlaying) ? (isHoveredOrHighlighted ? 0.9 : 0.18) : 0.88
                                                    Behavior on opacity { NumberAnimation { duration: 250 } }
                                                    enabled: !window.isApplying
                                                    onClicked: delegateRoot.toggleVideoPlay()
                                                    transform: Matrix4x4 { property real s: -window.skewFactor; matrix: Qt.matrix4x4(1, s, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                                                }

                                                Loader {
                                                    id: videoBtnDecorLoader
                                                    active: Festive.decorations
                                                    visible: videoActionButton.visible
                                                    opacity: videoActionButton.opacity
                                                    anchors.fill: videoActionButton
                                                    transform: Matrix4x4 { property real s: -window.skewFactor; matrix: Qt.matrix4x4(1, s, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                                                    sourceComponent: Component {
                                                        WallpaperButtonChristmasDecor {
                                                            anchors.fill: parent
                                                            cornerRadius: videoActionButton.cornerRadius
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                Loader {
                                    id: cardChristmasLoader
                                    anchors.fill: parent
                                    active: Festive.decorations && delegateRoot.isVisuallyEnlarged && index === view.decorSettledIndex
                                    opacity: status === Loader.Ready ? 1.0 : 0.0
                                    Behavior on opacity { enabled: !delegateRoot.isPooled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                    sourceComponent: Component {
                                        WallpaperCardChristmasDecor {
                                            host: window
                                            cardRadius: delegateRoot.dynamicRadius
                                            skewFactor: window.skewFactor
                                            restWidth: window.itemWidth * 1.5 + window.s(4) - 2 * window.borderWidth
                                            restHeight: window.itemHeight + window.s(30) - 2 * window.borderWidth
                                            running: window.christmasRunning && delegateRoot.isVisuallyEnlarged
                                        }
                                    }
                                }

                                Loader {
                                    id: favoriteButtonLoader
                                    active: window.currentFilter !== "Search" && delegateRoot.isCurrent
                                    anchors.left: parent ? parent.left : undefined
                                    anchors.top: parent ? parent.top : undefined
                                    anchors.leftMargin: window.s(4)
                                    anchors.topMargin: window.s(8)
                                    width: window.s(30)
                                    height: window.s(30)
                                    sourceComponent: Component {
                                        Item {
                                            id: favoriteButton
                                            readonly property bool isFavorite: window.favoriteKeys[window.getCleanBaseName(delegateRoot.safeFileName)] === true
                                            anchors.fill: parent
                                            scale: favoriteMouse.pressed ? 0.9 : (favoriteMouse.containsMouse ? 1.15 : 1.0)
                                            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
                                            transform: Matrix4x4 { property real s: -window.skewFactor; matrix: Qt.matrix4x4(1, s, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }

                                            Loader {
                                                active: Festive.decorations && favoriteButton.isFavorite
                                                anchors.centerIn: parent
                                                width: favoriteButton.width + 18 * Math.max(0.5, favoriteButton.height / 30)
                                                height: width
                                                sourceComponent: Component {
                                                    WallpaperControlGlow {
                                                        anchors.fill: parent
                                                        targetWidth: favoriteButton.width
                                                        targetHeight: favoriteButton.height
                                                        padX: 18 * Math.max(0.5, favoriteButton.height / 30)
                                                        padY: 18 * Math.max(0.5, favoriteButton.height / 30)
                                                        tintColor: Festive.gold
                                                        active: true
                                                        running: window.christmasRunning && favoriteButton.visible
                                                        peakAlpha: 0.45
                                                        midAlpha: 0.18
                                                    }
                                                }
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                text: favoriteButton.isFavorite ? "󰓎" : "󰓒"
                                                font.family: ThemeBackend.iconFont
                                                font.pixelSize: window.s(20)
                                                color: favoriteButton.isFavorite ? (Festive.decorations ? Festive.gold : ThemeBackend.primary) : ThemeBackend.text
                                                style: Text.Outline
                                                styleColor: Qt.rgba(0, 0, 0, 0.45)
                                            }

                                            MouseArea {
                                                id: favoriteMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                enabled: !window.isApplying
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: window.toggleFavorite(delegateRoot.safeFileName)
                                            }
                                        }
                                    }
                                }

                                Loader {
                                    active: favoriteButtonLoader.active
                                    anchors.left: favoriteButtonLoader.right
                                    anchors.top: favoriteButtonLoader.top
                                    anchors.leftMargin: window.s(4)
                                    sourceComponent: Component {
                                        WallpaperItemButtons {
                                            host: window
                                            fileName: delegateRoot.safeFileName
                                            isVideo: delegateRoot.isVideo
                                            transform: Matrix4x4 { property real s: -window.skewFactor; matrix: Qt.matrix4x4(1, s, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                                        }
                                    }
                                }

                                Loader {
                                    id: resolutionBadgeLoader
                                    active: delegateRoot.isCurrent && index === view.decorSettledIndex && window.currentFilter === "Search" && window.hasSearched && model.bucket === "Search"
                                    anchors.left: parent ? parent.left : undefined
                                    anchors.top: parent ? parent.top : undefined
                                    anchors.leftMargin: window.s(4)
                                    anchors.topMargin: window.s(10)
                                    sourceComponent: resolutionBadgeComponent
                                    property string fileNameKey: delegateRoot.safeFileName
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Loader {
        id: styleLoader
        anchors.fill: parent
        active: !window.isClassic && (window.visible || window.isExiting)
        opacity: window.isReady ? 1.0 : 0.0
        scale: window.isReady ? 1.0 : 0.97
        Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
        sourceComponent: window.pickerStyle === "grid" ? gridStyleComponent : galleryStyleComponent
    }

    Component {
        id: gridStyleComponent
        WallpaperGridStyle { host: window }
    }

    Component {
        id: galleryStyleComponent
        WallpaperGalleryStyle { host: window }
    }

    Rectangle {
        id: filterBarBackground; anchors.top: parent.top
        anchors.topMargin: window.isReady ? window.toolbarTopMargin : window.s(-75)
        opacity: window.isReady ? 1.0 : 0.0
        Behavior on anchors.topMargin { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        anchors.horizontalCenter: parent.horizontalCenter; z: 200; height: window.s(48); width: filterRow.width + window.s(20); radius: ThemeBackend.borderRadius
        color: window.toolbarOnArc ? "transparent" : Qt.alpha(Festive.decorations ? Qt.tint(ThemeBackend.base, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.12)) : ThemeBackend.base, ThemeBackend.elementOpacity)
        readonly property Item glassBackdropItem: filterBarBlur
        onYChanged: filterBarBlur.pokeTrack()

        WallpaperBlur {
            id: filterBarBlur
            surfaceEnabled: window.visible && !window.toolbarOnArc
            z: -1
            anchors.fill: parent
            radius: parent.radius
        }

        Loader {
            id: barChristmasUnderLoader
            anchors.fill: parent
            z: 0
            active: Festive.decorations && !window.toolbarOnArc
            sourceComponent: Component {
                WallpaperBarChristmasUnder {
                    host: window
                    barRadius: filterBarBackground.radius
                }
            }
        }

        Row {
            id: filterRow; z: 1; anchors.centerIn: parent ? parent : undefined; spacing: window.s(8)

            Rectangle {
                id: notifDrawer; height: window.s(34)
                transform: Translate { x: window.arcShift(notifDrawer, 0); y: window.arcShift(notifDrawer, 1) }
                property real paddingLeft: window.showSpinner ? window.s(36) : window.s(12)
                property real targetWidth: window.showNotification ? Math.min(notifTextDrawer.implicitWidth + paddingLeft + window.s(16), window.s(300)) : 0
                width: targetWidth; visible: width > 0.1; radius: ThemeBackend.borderRadius; clip: true; anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                color: Qt.alpha(Festive.decorations ? Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.12)) : ThemeBackend.surface0, ThemeBackend.elementOpacity)
                Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 250 } }

                Item {
                    visible: window.showSpinner
                    width: window.s(34)
                    height: window.s(34)
                    anchors.left: parent ? parent.left : undefined
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

                    Loader {
                        anchors.centerIn: parent
                        width: window.s(16)
                        height: window.s(16)
                        active: window.visible && window.showSpinner && window.showNotification
                        sourceComponent: Component {
                            LoaderIcon {
                                anchors.fill: parent
                                accentColor: Festive.decorations ? Festive.gold : ThemeBackend.text
                                running: window.showSpinner && window.showNotification
                                morphSpeed: 1.2
                            }
                        }
                    }
                }
                Text {
                    id: notifTextDrawer; anchors.left: parent ? parent.left : undefined; anchors.leftMargin: window.showSpinner ? window.s(36) : window.s(12); anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    width: Math.min(implicitWidth, window.s(300) - anchors.leftMargin - window.s(12)); text: window.currentNotification; color: ThemeBackend.text; font.family: ThemeBackend.fontFamily; font.pixelSize: window.s(12); font.bold: true; elide: Text.ElideRight
                    opacity: window.showNotification ? 0.9 : 0.0; Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutQuart } }
                    Behavior on anchors.leftMargin { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                }
            }

            Rectangle {
                id: monitorDrawer; visible: monitorSelector.monitors.length > 1; height: window.s(34)
                transform: Translate { x: window.arcShift(monitorDrawer, 0); y: window.arcShift(monitorDrawer, 1) }
                property real expandedWidth: window.s(34) + monitorSelector.implicitWidth + window.s(6)
                width: visible ? (window.isMonitorSelectorOpen ? expandedWidth : window.s(34)) : 0
                radius: ThemeBackend.borderRadius; clip: true; anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                color: Qt.alpha(
                    Festive.decorations
                        ? (window.isMonitorSelectorOpen
                            ? Qt.tint(ThemeBackend.surface2, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.18))
                            : Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.10)))
                        : (window.isMonitorSelectorOpen ? ThemeBackend.surface2 : ThemeBackend.surface0),
                    ThemeBackend.elementOpacity
                )
                Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 250 } }

                CanvasIconButton {
                    glassShadow: 0
                    id: monitorToggleBtn
                    size: window.s(34)
                    cornerRadius: window.s(10)
                    iconSize: window.s(14)
                    accentColor: "transparent"
                    bgOpacity: ThemeBackend.elementOpacity
                    textColor: window.isMonitorSelectorOpen ? (Festive.decorations ? Festive.gold : ThemeBackend.text) : ThemeBackend.subtext0
                    anchors.left: parent ? parent.left : undefined
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    paintCanvas: function(ctx, canvas) {
                        var s = window.s;
                        ctx.lineWidth = s(2);
                        ctx.strokeStyle = monitorToggleBtn.textColor;
                        ctx.lineJoin = "round";
                        ctx.lineCap = "round";
                        ctx.beginPath(); ctx.rect(s(1), s(2), s(12), s(8)); ctx.stroke();
                        ctx.beginPath(); ctx.moveTo(s(7), s(10)); ctx.lineTo(s(7), s(13)); ctx.moveTo(s(4), s(13)); ctx.lineTo(s(10), s(13)); ctx.stroke();
                    }
                    onClicked: {
                        if (!window.isApplying) {
                            window.isMonitorSelectorOpen = !window.isMonitorSelectorOpen;
                        }
                    }
                }

                MonitorSelector {
                    id: monitorSelector
                    anchors.left: monitorToggleBtn.right
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    opacity: window.isMonitorSelectorOpen ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 250 } }
                    interactive: window.isMonitorSelectorOpen && !window.isApplying
                    buttonHeight: window.s(26)
                    buttonCornerRadius: window.s(6)
                    buttonHorizontalPadding: window.s(8)
                    textFontSize: Math.round(window.s(10))
                    spacing: window.s(6)
                    bgOpacity: ThemeBackend.elementOpacity
                    activeColor: Festive.decorations ? Festive.green : ThemeBackend.text
                    activeTextColor: Festive.decorations ? Festive.cream : ThemeBackend.base
                    inactiveColor: Festive.decorations ? Qt.tint(ThemeBackend.surface1, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.12)) : ThemeBackend.surface1
                }
            }

            Repeater {
                model: window.filterData
                delegate: Item {
                    id: filterDelegate
                    readonly property bool isHistory: modelData.name === "History"
                    readonly property bool isIconFilter: modelData.icon !== ""
                    readonly property bool isColorFilter: modelData.hex !== ""
                    readonly property real recentExtraWidth: recentModeHostLoader.item ? recentModeHostLoader.item.width : 0
                    transform: Translate { x: window.arcShift(filterDelegate, 0); y: window.arcShift(filterDelegate, 1) }
                    width: isHistory ? (window.s(34) + recentExtraWidth) : ((isIconFilter || isColorFilter) ? window.s(34) : (filterItemLoader.item ? filterItemLoader.item.implicitWidth : window.s(34)))
                    height: window.s(34); anchors.verticalCenter: parent ? parent.verticalCenter : undefined

                    Loader {
                        id: filterBtnGlowLoader
                        active: Festive.decorations && window.currentFilter === modelData.name && !filterDelegate.isColorFilter
                        readonly property real cu: Math.max(0.5, filterDelegate.height / 34)
                        readonly property real btnW: filterDelegate.isIconFilter ? window.s(34) : filterDelegate.width
                        width: btnW + 26 * cu
                        height: filterDelegate.height + 22 * cu
                        x: (btnW - width) / 2
                        anchors.verticalCenter: parent.verticalCenter
                        sourceComponent: Component {
                            WallpaperControlGlow {
                                anchors.fill: parent
                                targetWidth: filterBtnGlowLoader.btnW
                                targetHeight: filterDelegate.height
                                padX: 26 * filterBtnGlowLoader.cu
                                padY: 22 * filterBtnGlowLoader.cu
                                tintColor: Qt.tint(Festive.green, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.25))
                                active: true
                                running: window.christmasRunning
                                peakAlpha: 0.36
                                midAlpha: 0.16
                            }
                        }
                    }

                    Loader {
                        id: filterItemLoader
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: filterDelegate.isHistory ? window.s(34) : parent.width
                        height: parent.height
                        sourceComponent: filterDelegate.isIconFilter ? iconFilterComp : (filterDelegate.isColorFilter ? colorFilterComp : textFilterComp)
                    }

                    Component {
                        id: iconFilterComp
                        IconButton {
                            glassShadow: 0
                            anchors.fill: parent
                            size: window.s(34)
                            cornerRadius: window.s(10)
                            buttonIcon: modelData.icon
                            iconFontSize: window.s(modelData.iconSize)
                            accentColor: Festive.decorations
                                ? (window.currentFilter === modelData.name ? Festive.green : Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.10)))
                                : (window.currentFilter === modelData.name ? ThemeBackend.surface2 : ThemeBackend.surface0)
                            bgOpacity: ThemeBackend.elementOpacity
                            textColor: window.currentFilter === modelData.name ? (Festive.decorations && !ThemeBackend.liquidGlass ? Festive.cream : ThemeBackend.text) : ThemeBackend.subtext0
                            action_highlight: window.currentFilter === modelData.name
                            onClicked: window.setFilter(modelData.name)
                        }
                    }

                    Component {
                        id: colorFilterComp
                        Rectangle {
                            anchors.fill: parent
                            radius: ThemeBackend.borderRadius
                            color: modelData.hex
                            scale: window.currentFilter === modelData.name ? 1.05 : (colorMouse.containsMouse ? 1.03 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

                            MouseArea {
                                id: colorMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !window.isApplying
                                cursorShape: Qt.PointingHandCursor
                                onClicked: window.setFilter(modelData.name)
                            }
                        }
                    }

                    Component {
                        id: textFilterComp
                        Rectangle {
                            anchors.fill: parent
                            implicitWidth: filterText.contentWidth + window.s(16)
                            radius: ThemeBackend.borderRadius
                            color: Qt.alpha(window.currentFilter === modelData.name ? ThemeBackend.surface2 : (filterMouse.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0), ThemeBackend.elementOpacity)
                            scale: window.currentFilter === modelData.name ? 1.05 : (filterMouse.containsMouse ? 1.03 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                            Behavior on color { ColorAnimation { duration: 250 } }

                            Text {
                                id: filterText
                                text: modelData.label
                                anchors.centerIn: parent
                                color: window.currentFilter === modelData.name ? ThemeBackend.text : ThemeBackend.subtext0
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: window.s(12)
                                font.bold: window.currentFilter === modelData.name
                                Behavior on color { ColorAnimation { duration: 250 } }
                            }

                            MouseArea {
                                id: filterMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !window.isApplying
                                cursorShape: Qt.PointingHandCursor
                                onClicked: window.setFilter(modelData.name)
                            }
                        }
                    }

                    Loader {
                        id: recentModeHostLoader
                        active: filterDelegate.isHistory
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: window.s(34)
                        sourceComponent: Component {
                            Item {
                                id: recentModeContainer
                                property bool shouldShow: window.currentFilter === "History"
                                readonly property real switchWidth: recentModeSwitchLoader.item ? recentModeSwitchLoader.item.width : 0
                                width: shouldShow ? (window.s(8) + switchWidth) : 0
                                height: window.s(34)
                                clip: !Festive.decorations || width < (window.s(8) + switchWidth - 0.5)
                                visible: width > 0.1
                                Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                                Loader {
                                    id: recentModeSwitchLoader
                                    active: recentModeContainer.shouldShow || recentModeContainer.width > 0.1
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: window.s(34)
                                    sourceComponent: Component {
                                        Item {
                                            id: switchWrapper
                                            width: recentModeSwitch.width
                                            height: window.s(34)

                                            readonly property var activeSwitchSegment: {
                                                let opts = recentModeSwitch.options;
                                                let count = opts ? opts.length : 0;
                                                let idx = recentModeSwitch.currentIndex;
                                                let totalW = recentModeSwitch.width;
                                                if (count <= 0 || idx < 0 || idx >= count || totalW <= 0) {
                                                    return { x: 0, w: 0 };
                                                }
                                                let alloc = recentModeSwitch.allocatedWidths;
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
                                                id: switchGlowLoader
                                                active: Festive.decorations
                                                visible: recentModeContainer.visible && recentModeSwitch.opacity > 0.01
                                                opacity: recentModeSwitch.opacity
                                                readonly property real cu: Math.max(0.5, recentModeSwitch.height / 34)
                                                property real glideX: switchWrapper.activeSwitchSegment.x
                                                property real glideW: switchWrapper.activeSwitchSegment.w
                                                Behavior on glideX { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
                                                Behavior on glideW { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
                                                width: glideW + 38 * cu
                                                height: recentModeSwitch.height + 24 * cu
                                                x: recentModeSwitch.x + glideX - 19 * cu
                                                anchors.verticalCenter: recentModeSwitch.verticalCenter
                                                sourceComponent: Component {
                                                    WallpaperControlGlow {
                                                        anchors.fill: parent
                                                        targetWidth: switchGlowLoader.glideW
                                                        targetHeight: recentModeSwitch.height
                                                        padX: 38 * switchGlowLoader.cu
                                                        padY: 24 * switchGlowLoader.cu
                                                        tintColor: Qt.tint(Festive.green, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.28))
                                                        active: true
                                                        running: window.christmasRunning && recentModeContainer.shouldShow
                                                        peakAlpha: 0.38
                                                        midAlpha: 0.17
                                                    }
                                                }
                                            }

                                            Switch {
                                                id: recentModeSwitch
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: implicitWidth
                                                height: window.s(34)
                                                horizontalPadding: window.s(12)
                                                opacity: recentModeContainer.shouldShow ? 1.0 : 0.0
                                                Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                                                options: [I18n.t("wallpaper.notifications.history"), I18n.t("wallpaper.notifications.recently_added", "Recently added")]
                                                currentIndex: window.recentMode === "added" ? 1 : 0
                                                enabled: !window.isApplying
                                                cornerRadius: ThemeBackend.borderRadius
                                                fontPixelSize: window.s(12)
                                                baseColor: Festive.decorations ? Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.18)) : ThemeBackend.surface0
                                                bgOpacity: ThemeBackend.elementOpacity
                                                accentColor: Festive.decorations ? Festive.green : ThemeBackend.mauve
                                                textColor: ThemeBackend.subtext0
                                                activeTextColor: Festive.decorations ? Festive.cream : ThemeBackend.crust
                                                onValueChanged: function(index, value) {
                                                    window.recentMode = index === 1 ? "added" : "applied";
                                                }
                                            }

                                            Loader {
                                                id: switchDecorLoader
                                                active: Festive.decorations
                                                visible: recentModeContainer.visible && recentModeSwitch.opacity > 0.01
                                                opacity: recentModeSwitch.opacity
                                                anchors.fill: recentModeSwitch
                                                sourceComponent: Component {
                                                    WallpaperSwitchChristmasDecor {
                                                        anchors.fill: parent
                                                        segX: switchWrapper.activeSwitchSegment.x
                                                        segW: switchWrapper.activeSwitchSegment.w
                                                        running: window.christmasRunning && recentModeContainer.shouldShow
                                                        cornerRadius: recentModeSwitch.cornerRadius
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
            }

            Item {
                id: searchContainer
                transform: Translate { x: window.arcShift(searchContainer, 0); y: window.arcShift(searchContainer, 1) }
                property bool isSearchOpen: window.currentFilter === "Search"
                property real openWidth: window.s(34) + window.s(6) + window.s(220) + window.s(6) + window.s(34)
                property real closedWidth: window.s(34)
                width: isSearchOpen ? openWidth : closedWidth
                height: window.s(34)
                clip: !Festive.decorations || width < (openWidth - 0.5)
                anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                Loader {
                    id: searchToggleGlowLoader
                    active: Festive.decorations && searchContainer.isSearchOpen
                    readonly property real cu: Math.max(0.5, searchToggleBtn.height / 34)
                    anchors.centerIn: searchToggleBtn
                    width: searchToggleBtn.width + 26 * cu
                    height: searchToggleBtn.height + 22 * cu
                    sourceComponent: Component {
                        WallpaperControlGlow {
                            anchors.fill: parent
                            targetWidth: searchToggleBtn.width
                            targetHeight: searchToggleBtn.height
                            padX: 26 * searchToggleGlowLoader.cu
                            padY: 22 * searchToggleGlowLoader.cu
                            tintColor: Qt.tint(Festive.green, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.25))
                            active: true
                            running: window.christmasRunning
                            peakAlpha: 0.36
                            midAlpha: 0.16
                        }
                    }
                }

                CanvasIconButton {
                    glassShadow: 0
                    id: searchToggleBtn
                    size: window.s(34)
                    cornerRadius: window.s(10)
                    iconSize: window.s(14)
                    accentColor: Festive.decorations
                        ? (searchContainer.isSearchOpen ? Festive.green : Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.10)))
                        : (searchContainer.isSearchOpen ? ThemeBackend.surface2 : ThemeBackend.surface0)
                    bgOpacity: ThemeBackend.elementOpacity
                    textColor: searchContainer.isSearchOpen ? (Festive.decorations && !ThemeBackend.liquidGlass ? Festive.cream : ThemeBackend.text) : ThemeBackend.subtext0
                    action_highlight: searchContainer.isSearchOpen
                    paintCanvas: function(ctx, canvas) {
                        var s = window.s;
                        ctx.lineWidth = s(1.5);
                        ctx.lineCap = "round";
                        ctx.strokeStyle = searchToggleBtn.textColor;
                        ctx.beginPath();
                        ctx.arc(s(5.5), s(5.5), s(3.5), 0, Math.PI * 2);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.moveTo(s(8), s(8));
                        ctx.lineTo(s(12.5), s(12.5));
                        ctx.stroke();
                    }
                    onClicked: {
                        if (window.currentFilter === "Search") {
                            window.setFilter("All");
                        } else {
                            window.setFilter("Search");
                        }
                    }
                }

                Loader {
                    id: searchGlowLoader
                    active: Festive.decorations
                    visible: searchInput.visible
                    opacity: searchInput.opacity
                    readonly property real cu: Math.max(0.5, searchInput.height / 34)
                    anchors.centerIn: searchInput
                    width: searchInput.width + 44 * cu
                    height: searchInput.height + 28 * cu
                    sourceComponent: Component {
                        WallpaperControlGlow {
                            anchors.fill: parent
                            targetWidth: searchInput.width
                            targetHeight: searchInput.height
                            padX: 44 * searchGlowLoader.cu
                            padY: 28 * searchGlowLoader.cu
                            tintColor: searchInput.hasFocus
                                ? Qt.tint(Festive.gold, Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.22))
                                : Festive.green
                            active: searchInput.hasFocus
                            running: window.christmasRunning && searchContainer.isSearchOpen
                            peakAlpha: 0.38
                            midAlpha: 0.17
                        }
                    }
                }

                Input {
                    id: searchInput
                    anchors.left: searchToggleBtn.right
                    anchors.leftMargin: window.s(6)
                    anchors.verticalCenter: parent.verticalCenter
                    width: window.s(220)
                    implicitWidth: window.s(220)
                    implicitHeight: window.s(34)
                    height: window.s(34)
                    opacity: searchContainer.isSearchOpen ? 1.0 : 0.0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                    cornerRadius: ThemeBackend.borderRadius
                    baseColor: Qt.alpha(Festive.decorations ? Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.16)) : ThemeBackend.surface0, ThemeBackend.elementOpacity)
                    borderColor: Festive.decorations ? (searchInput.hasFocus ? Festive.gold : Qt.alpha(Festive.red, 0.7)) : ThemeBackend.text
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    accentColor: Festive.decorations ? Festive.gold : ThemeBackend.text
                    fontFamily: ThemeBackend.fontFamily
                    fontPixelSize: window.s(12)
                    placeholderText: I18n.t("wallpaper.notifications.type_to_search")
                    showClearButton: true

                    onTextEdited: function(newText) {
                        window.hasSearched = false;
                        window.searchStatus = "idle";
                        searchState.searched = false;
                        searchState.save();
                    }

                    onAccepted: function(finalText) {
                        searchInput.focus = false;
                        window.triggerOnlineSearch();
                        view.forceActiveFocus();
                    }
                }

                Loader {
                    id: searchDecorLoader
                    active: Festive.decorations
                    visible: searchInput.visible
                    opacity: searchInput.opacity
                    anchors.fill: searchInput
                    sourceComponent: Component {
                        WallpaperInputChristmasDecor {
                            anchors.fill: parent
                            focused: searchInput.hasFocus
                            hasText: searchInput.text.length > 0
                            running: window.christmasRunning && searchContainer.isSearchOpen
                            cornerRadius: searchInput.cornerRadius
                        }
                    }
                }

                CanvasIconButton {
                    glassShadow: 0
                    id: submitBtn
                    anchors.left: searchInput.right
                    anchors.leftMargin: window.s(6)
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: searchContainer.isSearchOpen ? 1.0 : 0.0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                    size: window.s(34)
                    cornerRadius: ThemeBackend.borderRadius
                    iconSize: window.s(34)
                    accentColor: Festive.decorations ? Festive.red : ThemeBackend.surface1
                    bgOpacity: ThemeBackend.elementOpacity
                    textColor: Festive.decorations ? Festive.cream : ThemeBackend.text
                    paintCanvas: function(ctx, canvas) {
                        var s = window.s;
                        ctx.lineWidth = s(1.5);
                        ctx.lineCap = "round";
                        ctx.lineJoin = "round";
                        ctx.strokeStyle = submitBtn.textColor;
                        ctx.beginPath();
                        ctx.moveTo(s(12), s(17));
                        ctx.lineTo(s(22), s(17));
                        ctx.moveTo(s(18), s(13));
                        ctx.lineTo(s(22), s(17));
                        ctx.lineTo(s(18), s(21));
                        ctx.stroke();
                    }
                    onClicked: {
                        if (!window.isApplying) {
                            searchInput.focus = false;
                            window.triggerOnlineSearch();
                            view.forceActiveFocus();
                        }
                    }
                }
            }
        }

        Loader {
            id: barChristmasOverLoader
            anchors.fill: parent
            z: 5
            active: Festive.decorations && !window.toolbarOnArc
            sourceComponent: Component {
                WallpaperBarChristmasOver {
                    host: window
                    barRadius: filterBarBackground.radius
                }
            }
        }
    }

    Component.onCompleted: {
        Quickshell.execDetached(["mkdir", "-p", decodeURIComponent(window.searchDir.replace("file://", ""))]);

        searchStateReader.path = Caching.getCacheDir("wallpaper") + "/search_state.json";
        searchMetaReader.path = window.searchRunDir + "/search_meta.json";
        indexDiskReader.path = Caching.getCacheDir("wallpaper") + "/current_index.json";
        window.syncFromSrcModel();
        indexerDebounceTimer.restart();

        if (visible) {
            window.loadMonitors();
            window.refreshForDisplay();
            focusTimer.restart();
        }
    }

    Component.onDestruction: {
        window._destroyed = true;
        window.resetPreviewPlayer();
        if (window.globalPreviewPlayer) {
            window.globalPreviewPlayer.destroy();
            window.globalPreviewPlayer = null;
        }
        focusTimer.stop();
        anchorScrollTimer.stop();
        applyUnlockTimer.stop();
        searchActiveDebounce.stop();
        favoriteRemoveTimer.stop();
        downloadErrorTimer.stop();
        searchBatchTimer.stop();
        allowAddAnimationTimer.stop();
        scrollThrottle.stop();
        filterAnimationTimer.stop();
        itemAnimationTimer.stop();
        indexerDebounceTimer.stop();
        decorSettleTimer.stop();
    }
}
