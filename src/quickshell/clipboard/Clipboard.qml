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
import "."

ShellOverlayWindow {
    id: clipboardWindow

    screen: ClipboardController.screen

    WlrLayershell.namespace: "qs-clipboard"
    overlayOpen: ClipboardController.isVisible
    carveBarHole: true
    barHoleThickness: SurfaceRegistry.barThickness
    dismissOnOutsideClick: true
    focusTarget: searchInput
    focusRetryInterval: 80
    maxFocusRetries: 3

    onOutsideClicked: closeClipboard()
    onEscapeDismissed: closeClipboard()

    function closeClipboard() {
        ClipboardController.hide();
    }

    readonly property bool isVisible: ClipboardController.isVisible
    readonly property bool christmasRunning: Festive.decorations && clipboardWindow.visible && container.animProgress > 0.01
    readonly property real panelRadius: container.dynamicCornerRadius
    readonly property real cornerTopLeft: bgCard.topLeftRadius
    readonly property real cornerTopRight: bgCard.topRightRadius
    readonly property real cornerBottomLeft: bgCard.bottomLeftRadius
    readonly property real cornerBottomRight: bgCard.bottomRightRadius
    property bool isDirty: true
    property bool _destroyed: false

    Component.onDestruction: {
        _destroyed = true;
    }

    Connections {
        target: (typeof Config !== "undefined") ? Config : null
        function onSettingsLoaded() {
            if (clipboardWindow.isVisible) {
                ClipboardController.hide();
            }
        }
    }

    readonly property string barPosition: SurfaceRegistry.barPosition

    readonly property string attachEdge: {
        if (barPosition === "bottom") return "top";
        if (barPosition === "left") return "right";
        if (barPosition === "right") return "left";
        return "bottom";
    }

    onBarPositionChanged: {
        if (mountedReady) ClipboardController.hide();
    }

    property bool isSideAttached: attachEdge === "left" || attachEdge === "right"

    property real cornerRadius: ThemeBackend.borderRadius <= 16 ? ThemeBackend.borderRadius * 2 : Math.min(32, 32 - 16 * Math.exp(-(ThemeBackend.borderRadius - 16) / 12))
    property real outerCornerRadius: cornerRadius

    property real baseLauncherWidth: isSideAttached ? Math.round(s(460) / 1.1) : Math.round(s(680) / 1.15)
    property int maxVisibleClips: isSideAttached ? 7 : 6

    property real targetLauncherHeight: {
        let count = Math.min(clipBoxModel.count, maxVisibleClips);
        if (count <= 0) {
            return s(64);
        }
        let hasPinned = false;
        let hasUnpinned = false;
        for (let i = 0; i < count; i++) {
            let item = clipBoxModel.get(i);
            if (item) {
                if (item.pinned) hasPinned = true;
                else hasUnpinned = true;
            }
        }
        let sectionCount = (hasPinned ? 1 : 0) + (hasUnpinned ? 1 : 0);
        let sectionH = sectionCount === 2 ? s(48) : (sectionCount === 1 ? s(22) : 0);
        return s(70) + sectionH + (count * s(56));
    }

    property real animatedLauncherHeight: targetLauncherHeight
    Behavior on animatedLauncherHeight {
        enabled: clipboardWindow.visible
        NumberAnimation {
            duration: 250
            easing.type: Easing.OutCubic
        }
    }

    visible: clipboardReveal.active
    onVisibleChanged: {
        if (!visible) {
            clipboardWindow.expandedClipFullText = "";
            Qt.callLater(function() {
                if (!clipboardWindow._destroyed) gc();
            });
        }
    }

    property var allFetchedClips: []
    property int clipPageSize: 60
    property int clipOffset: 0
    property bool hasMoreClips: true
    property bool fetchPending: false

    property string expandedClipId: ""
    property string expandedClipFullText: ""
    property bool isClearingClips: false

    property bool isKeyboardNav: false
    property string pendingQuery: ""

    function grabInputFocus() {
        if (searchInput.hasFocus) return;
        searchInput.forceActiveFocus();
        if (typeof searchInput.forceInputFocus === "function") {
            searchInput.forceInputFocus();
        }
    }

    function toggleExpandCurrent() {
        if (clipList.currentIndex >= 0 && clipList.currentItem && typeof clipList.currentItem.toggleExpand === "function") {
            clipList.currentItem.toggleExpand();
        }
    }

    ListModel {
        id: clipBoxModel
    }

    Connections {
        target: ClipboardController
        function onRevisionChanged() {
            if (clipboardWindow.isVisible) {
                clipWatchDebounce.restart();
            } else {
                clipboardWindow.isDirty = true;
            }
        }
    }

    Timer {
        id: clipWatchDebounce
        interval: 150
        repeat: false
        onTriggered: {
            clipboardWindow.refreshClips();
        }
    }

    Process {
        id: fullTextFetcher
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (clipboardWindow._destroyed) return;
                let t = this.text;
                clipboardWindow.expandedClipFullText = (t && t.length > 0) ? t : "";
            }
        }
    }

    function fetchFullText(id) {
        clipboardWindow.expandedClipFullText = "";
        clipboardWindow.expandedClipId = id ? id.toString() : "";
        if (clipboardWindow.expandedClipId !== "") {
            fullTextFetcher.command = ["serpantinum-core", "clipboard", "text", clipboardWindow.expandedClipId];
            fullTextFetcher.running = true;
        }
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

    function syncClipBoxModel(targetItems) {
        for (let i = 0; i < targetItems.length; i++) {
            let item = targetItems[i];
            if (i < clipBoxModel.count) {
                let cur = clipBoxModel.get(i);
                if (cur.id !== item.id || cur.pinned !== item.pinned || cur.content !== item.content || cur.type !== item.type || cur.sectionCategory !== item.sectionCategory || cur.score !== item.score) {
                    clipBoxModel.set(i, item);
                }
            } else {
                clipBoxModel.append(item);
            }
        }

        while (clipBoxModel.count > targetItems.length) {
            clipBoxModel.remove(clipBoxModel.count - 1);
        }
    }

    function executeClipFilter(query) {
        clipboardWindow.isKeyboardNav = false;
        if (keyboardNavTimer.running) keyboardNavTimer.stop();

        let rawTrimmed = (query || "").trim();
        let q = rawTrimmed.toLowerCase();
        let filtered = [];

        let pinnedLabel = typeof I18n !== "undefined" ? I18n.t("clipboard.pinned", "Pinned") : "Pinned";
        let recentLabel = typeof I18n !== "undefined" ? I18n.t("clipboard.recent", "Recent") : "Recent";

        for (let i = 0; i < clipboardWindow.allFetchedClips.length; i++) {
            let item = clipboardWindow.allFetchedClips[i];
            let contentLower = item.contentLower !== undefined ? item.contentLower : (item.content || "").toLowerCase();
            let matchQuality = 0;
            let matches = false;

            if (q.length === 0) {
                matches = true;
            } else {
                if (contentLower === q) {
                    matchQuality = 100000;
                    matches = true;
                } else if (contentLower.startsWith(q)) {
                    matchQuality = 50000;
                    matches = true;
                } else if (contentLower.includes(q)) {
                    matchQuality = 10000;
                    matches = true;
                } else if (isSubsequence(q, contentLower)) {
                    matchQuality = 1000;
                    matches = true;
                }
            }

            if (matches) {
                filtered.push({
                    id: item.id,
                    pinned: Boolean(item.pinned),
                    content: item.content || "",
                    type: item.type || "text",
                    sectionCategory: item.pinned ? pinnedLabel : recentLabel,
                    score: (item.pinned ? 500000 : 0) + matchQuality
                });
            }
        }

        if (q.length > 0) {
            filtered.sort(function(a, b) {
                if (a.score !== b.score) {
                    return b.score - a.score;
                }
                return 0;
            });
        } else {
            let pinnedItems = [];
            let unpinnedItems = [];
            for (let i = 0; i < filtered.length; i++) {
                if (filtered[i].pinned) pinnedItems.push(filtered[i]);
                else unpinnedItems.push(filtered[i]);
            }
            filtered = pinnedItems.concat(unpinnedItems);
        }

        syncClipBoxModel(filtered);

        clipList.resetScroll();

        if (clipBoxModel.count > 0) {
            clipList.currentIndex = 0;
        } else {
            clipList.currentIndex = -1;
        }
    }

    function filterClips(query) {
        clipboardWindow.pendingQuery = query;
        filterDebounceTimer.restart();
    }

    Timer {
        id: filterDebounceTimer
        interval: 80
        repeat: false
        onTriggered: {
            clipboardWindow.executeClipFilter(clipboardWindow.pendingQuery);
        }
    }

    Process {
        id: clipFetcherProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (clipboardWindow._destroyed) return;
                if (clipboardWindow.fetchPending) {
                    clipboardWindow.fetchPending = false;
                    clipboardWindow.clipOffset = 0;
                    clipboardWindow.hasMoreClips = true;
                    clipboardWindow.fetchNextClipPage();
                    return;
                }

                try {
                    let txt = this.text.trim();
                    if (txt.length > 0) {
                        let items = JSON.parse(txt);
                        for (let i = 0; i < items.length; i++) {
                            items[i].contentLower = (items[i].content || "").toLowerCase();
                        }
                        if (items.length < clipboardWindow.clipPageSize) {
                            clipboardWindow.hasMoreClips = false;
                        }

                        if (clipboardWindow.clipOffset === 0) {
                            clipboardWindow.allFetchedClips = items;
                        } else {
                            let existingIds = {};
                            for (let i = 0; i < clipboardWindow.allFetchedClips.length; i++) {
                                existingIds[clipboardWindow.allFetchedClips[i].id] = true;
                            }
                            for (let i = 0; i < items.length; i++) {
                                if (!existingIds[items[i].id]) {
                                    clipboardWindow.allFetchedClips.push(items[i]);
                                    existingIds[items[i].id] = true;
                                }
                            }
                        }
                        clipboardWindow.clipOffset = clipboardWindow.allFetchedClips.length;
                        clipboardWindow.executeClipFilter(searchInput.text);
                    } else {
                        clipboardWindow.hasMoreClips = false;
                        if (clipboardWindow.clipOffset === 0) {
                            clipboardWindow.allFetchedClips = [];
                            clipboardWindow.executeClipFilter(searchInput.text);
                        }
                    }
                } catch(e) {
                    clipboardWindow.hasMoreClips = false;
                }
            }
        }
    }

    function refreshClips() {
        clipboardWindow.clipOffset = 0;
        clipboardWindow.hasMoreClips = true;
        if (clipFetcherProc.running) {
            clipboardWindow.fetchPending = true;
            return;
        }
        fetchNextClipPage();
    }

    function fetchNextClipPage() {
        if (clipFetcherProc.running || !clipboardWindow.hasMoreClips) return;
        let cacheDir = (typeof Caching !== "undefined" && Caching.getCacheDir) ? Caching.getCacheDir("clipboard") : "";
        let command = ["serpantinum-core", "clipboard", "list", clipboardWindow.clipOffset.toString(), clipboardWindow.clipPageSize.toString()];
        clipFetcherProc.command = cacheDir ? command.concat(["--cache-dir", cacheDir]) : command;
        clipFetcherProc.running = true;
    }

    function copyClip(id) {
        if (typeof Sounds !== "undefined") Sounds.playSfx("system/quick_click.wav");
        Quickshell.execDetached(["serpantinum-core", "clipboard", "copy", id.toString()]);
        closeClipboard();
    }

    function pinClip(id, index) {
        let cacheDir = (typeof Caching !== "undefined" && Caching.getCacheDir) ? Caching.getCacheDir("clipboard") : "";
        let cmd = ["serpantinum-core", "clipboard", "pin", id.toString()];
        Quickshell.execDetached(cacheDir ? cmd.concat(["--cache-dir", cacheDir]) : cmd);
        for (let i = 0; i < clipboardWindow.allFetchedClips.length; i++) {
            if (clipboardWindow.allFetchedClips[i].id.toString() === id.toString()) {
                clipboardWindow.allFetchedClips[i].pinned = !clipboardWindow.allFetchedClips[i].pinned;
                break;
            }
        }
        clipboardWindow.executeClipFilter(searchInput.text);
    }

    function deleteClip(id) {
        let cacheDir = (typeof Caching !== "undefined" && Caching.getCacheDir) ? Caching.getCacheDir("clipboard") : "";
        let cmd = ["serpantinum-core", "clipboard", "delete", id.toString()];
        Quickshell.execDetached(cacheDir ? cmd.concat(["--cache-dir", cacheDir]) : cmd);
        clipboardWindow.allFetchedClips = clipboardWindow.allFetchedClips.filter(item => item.id.toString() !== id.toString());
        for (let i = clipBoxModel.count - 1; i >= 0; i--) {
            if (clipBoxModel.get(i).id.toString() === id.toString()) {
                clipBoxModel.remove(i);
                break;
            }
        }
    }

    function clearAllClips() {
        clipboardWindow.allFetchedClips = [];
        clipBoxModel.clear();
        clipList.resetScroll();
        let cacheDir = (typeof Caching !== "undefined" && Caching.getCacheDir) ? Caching.getCacheDir("clipboard") : "";
        let cmd = ["serpantinum-core", "clipboard", "wipe"];
        Quickshell.execDetached(cacheDir ? cmd.concat(["--cache-dir", cacheDir]) : cmd);
    }

    Timer {
        id: clearFinishTimer
        interval: 300
        repeat: false
        onTriggered: {
            clipboardWindow.clearAllClips();
            clipboardWindow.isClearingClips = false;
        }
    }

    function animateClear() {
        if (clipboardWindow.isClearingClips || clipBoxModel.count === 0) return;
        clipboardWindow.isClearingClips = true;

        let visibleDelegates = [];
        for (let i = 0; i < clipList.contentItem.children.length; i++) {
            let child = clipList.contentItem.children[i];
            if (child && typeof child.triggerClearSlide === "function") {
                if (child.y + child.height >= clipList.contentY && child.y <= clipList.contentY + clipList.height) {
                    visibleDelegates.push(child);
                }
            }
        }

        visibleDelegates.sort((a, b) => a.y - b.y);

        if (visibleDelegates.length === 0) {
            clipboardWindow.clearAllClips();
            clipboardWindow.isClearingClips = false;
            return;
        }

        let step = 50;
        let totalTime = 0;
        for (let i = 0; i < visibleDelegates.length; i++) {
            let d = i * step;
            visibleDelegates[i].triggerClearSlide(d);
            totalTime = d + 220;
        }

        clearFinishTimer.interval = totalTime + 40;
        clearFinishTimer.start();
    }

    function activateIndex(index) {
        if (index < 0 || index >= clipBoxModel.count) return;
        let item = clipBoxModel.get(index);
        if (!item) return;
        copyClip(item.id);
    }

    Timer {
        id: keyboardNavTimer
        interval: 500
        repeat: false
        onTriggered: {
            clipboardWindow.isKeyboardNav = false;
        }
    }

    function applyVisibleState() {
        if (isVisible) {
            searchInput.clear();
            filterDebounceTimer.stop();
            if (clipboardWindow.isDirty || clipboardWindow.allFetchedClips.length === 0) {
                clipboardWindow.isDirty = false;
                refreshClips();
            } else {
                executeClipFilter("");
            }
            clipboardWindow.acquireFocus();
        } else {
            if (clipWatchDebounce.running) {
                clipWatchDebounce.stop();
                clipboardWindow.isDirty = true;
            }
            clipList.resetScroll();
            clipboardWindow.expandedClipId = "";
            filterDebounceTimer.stop();
            clipboardWindow.stopFocusAcquire();
            searchInput.releaseFocus();
            keyboardNavTimer.stop();
        }
    }

    onIsVisibleChanged: {
        if (mountedReady) applyVisibleState();
    }

    onMountedReadyChanged: {
        if (mountedReady && clipboardWindow.isVisible) clipboardWindow.applyVisibleState();
    }

    AttachedSurface {
        id: clipboardSurface
        kind: "clipboard"
        visible: container.animProgress > 0.001 && container.width > 0 && container.height > 0
        opacity: container.opacity
        rects: [{ x: container.x, y: container.y, w: container.width, h: container.height, r: [bgCard.topLeftRadius, bgCard.topRightRadius, bgCard.bottomRightRadius, bgCard.bottomLeftRadius] }]
        filletRadius: container.dynamicCornerRadius
        edges: [clipboardWindow.attachEdge]
    }

    Item {
        id: container
        readonly property Item glassBackdropItem: clipboardSurface.backdrop

        MouseArea {
            anchors.fill: parent
        }

        SpringProgress {
            id: clipboardReveal
            open: clipboardWindow.mountedReady && clipboardWindow.isVisible
            openDuration: 520
            closeDuration: 200
        }

        readonly property real animProgress: clipboardReveal.value

        property real dynamicCornerRadius: Math.round(Math.max(0, Math.min(clipboardWindow.outerCornerRadius, (clipboardWindow.isSideAttached ? width : height))))

        x: {
            if (clipboardWindow.attachEdge === "left") return 0;
            if (clipboardWindow.attachEdge === "right") return clipboardWindow.width - width;
            return Math.floor((clipboardWindow.width - width) / 2);
        }
        y: {
            if (clipboardWindow.attachEdge === "top") return 0;
            if (clipboardWindow.attachEdge === "bottom") return clipboardWindow.height - height;
            return Math.floor((clipboardWindow.height - height) / 2);
        }
        width: clipboardWindow.isSideAttached
               ? (clipboardWindow.baseLauncherWidth * animProgress)
               : clipboardWindow.baseLauncherWidth
        height: !clipboardWindow.isSideAttached
                ? (clipboardWindow.animatedLauncherHeight * animProgress)
                : clipboardWindow.animatedLauncherHeight

        opacity: (clipboardWindow.isVisible || animProgress > 0.001) ? 1.0 : 0.0

        Rectangle {
            id: bgCard
            anchors.fill: parent
            radius: clipboardWindow.cornerRadius
            topLeftRadius: (clipboardWindow.attachEdge === "top" || clipboardWindow.attachEdge === "left") ? 0 : clipboardWindow.cornerRadius
            topRightRadius: (clipboardWindow.attachEdge === "top" || clipboardWindow.attachEdge === "right") ? 0 : clipboardWindow.cornerRadius
            bottomLeftRadius: (clipboardWindow.attachEdge === "bottom" || clipboardWindow.attachEdge === "left") ? 0 : clipboardWindow.cornerRadius
            bottomRightRadius: (clipboardWindow.attachEdge === "bottom" || clipboardWindow.attachEdge === "right") ? 0 : clipboardWindow.cornerRadius
            color: "transparent"
            clip: true

            Loader {
                id: christmasUnderLoader
                anchors.fill: parent
                z: 0
                active: Festive.decorations && clipboardWindow.visible
                sourceComponent: Component {
                    ClipboardChristmasUnder {
                        host: clipboardWindow
                    }
                }
            }

            Loader {
                id: searchGlowLoader
                z: 1
                active: Festive.decorations && clipboardWindow.visible
                visible: contentContainer.height >= searchRow.height && searchInput.width > 0
                readonly property real cu: Math.max(0.5, searchInput.height / 36)
                width: searchInput.width + 44 * cu
                height: searchInput.height + 28 * cu
                x: contentContainer.x + searchRow.x + searchInput.x + (searchInput.width - width) / 2
                y: contentContainer.y + searchRow.y + searchInput.y + (searchInput.height - height) / 2
                sourceComponent: Component {
                    ClipboardControlGlow {
                        anchors.fill: parent
                        targetWidth: searchInput.width
                        targetHeight: searchInput.height
                        padX: 44 * searchGlowLoader.cu
                        padY: 28 * searchGlowLoader.cu
                        tintColor: searchInput.hasFocus
                            ? Qt.tint(Festive.gold, Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.22))
                            : Festive.green
                        active: searchInput.hasFocus
                        running: clipboardWindow.christmasRunning
                        peakAlpha: 0.36
                        midAlpha: 0.16
                    }
                }
            }

            Loader {
                id: clearGlowLoader
                z: 1
                active: Festive.decorations && clipboardWindow.visible
                visible: contentContainer.height >= searchRow.height && clearBtn.width > 0 && clearBtn.enabled
                readonly property real cu: Math.max(0.5, clearBtn.height / 36)
                width: clearBtn.width + 36 * cu
                height: clearBtn.height + 26 * cu
                x: contentContainer.x + searchRow.x + clearBtn.x + (clearBtn.width - width) / 2
                y: contentContainer.y + searchRow.y + clearBtn.y + (clearBtn.height - height) / 2
                sourceComponent: Component {
                    ClipboardControlGlow {
                        anchors.fill: parent
                        targetWidth: clearBtn.width
                        targetHeight: clearBtn.height
                        padX: 36 * clearGlowLoader.cu
                        padY: 26 * clearGlowLoader.cu
                        tintColor: clearBtn.isHoveredOrHighlighted ? Festive.red : Qt.darker(Festive.red, 1.35)
                        active: clearBtn.isHoveredOrHighlighted
                        running: clipboardWindow.christmasRunning
                        peakAlpha: 0.34
                        midAlpha: 0.15
                        inactiveOpacity: 0.48
                    }
                }
            }

            Item {
                id: contentContainer
                z: 2
                x: clipboardWindow.attachEdge === "right" ? (parent.width - width - clipboardWindow.s(14)) : clipboardWindow.s(14)
                y: clipboardWindow.s(14)
                width: clipboardWindow.baseLauncherWidth - (clipboardWindow.s(14) * 2)
                height: Math.max(0, parent.height - (clipboardWindow.s(14) * 2))

                readonly property bool isSearchAtBottom: clipboardWindow.attachEdge === "bottom"

                RowLayout {
                    id: searchRow
                    z: 10
                    anchors.left: parent.left
                    anchors.right: parent.right
                    y: contentContainer.isSearchAtBottom ? (parent.height - height) : 0
                    height: clipboardWindow.s(36)
                    spacing: clipboardWindow.s(8)

                    Input {
                        id: searchInput
                        focus: true
                        isWidgetVisible: clipboardWindow.visible
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: clipboardWindow.s(36)

                        baseColor: Festive.decorations ? Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.16)) : ThemeBackend.surface0
                        bgOpacity: ThemeBackend.glassActive ? 0.0 : 1.0
                        accentColor: Festive.decorations ? Festive.gold : ThemeBackend.mauve
                        textColor: ThemeBackend.text
                        subTextColor: ThemeBackend.subtext0
                        borderColor: Festive.decorations ? Qt.alpha(Festive.gold, 0.45) : Qt.alpha(ThemeBackend.surface2, 0.6)
                        cornerRadius: Math.min(ThemeBackend.borderRadius, clipboardWindow.s(10))
                        fontPixelSize: clipboardWindow.s(12)
                        charSpacing: 1

                        placeholderText: typeof I18n !== "undefined" ? I18n.t("clipboard.search", "Search clipboard") : "Search clipboard"
                        showClearButton: true

                        onHasFocusChanged: {
                            if (!searchInput.hasFocus && clipboardWindow.isVisible) {
                                clipList.forceActiveFocus();
                            }
                        }

                        onTextEdited: function(newText) {
                            filterClips(newText);
                        }
                        onCleared: filterClips("")

                        Keys.onDownPressed: function(event) {
                            clipboardWindow.isKeyboardNav = true;
                            keyboardNavTimer.restart();
                            if (clipList.currentIndex < clipBoxModel.count - 1) {
                                clipList.currentIndex++;
                            }
                            event.accepted = true;
                        }
                        Keys.onUpPressed: function(event) {
                            clipboardWindow.isKeyboardNav = true;
                            keyboardNavTimer.restart();
                            if (clipList.currentIndex > 0) {
                                clipList.currentIndex--;
                            }
                            event.accepted = true;
                        }
                        Keys.onTabPressed: function(event) {
                            clipboardWindow.toggleExpandCurrent();
                            event.accepted = true;
                        }
                        Keys.onBacktabPressed: function(event) {
                            clipboardWindow.toggleExpandCurrent();
                            event.accepted = true;
                        }
                        Keys.onReturnPressed: function(event) {
                            activateIndex(clipList.currentIndex);
                            event.accepted = true;
                        }
                        Keys.onDeletePressed: function(event) {
                            if (clipList.currentIndex >= 0 && clipList.currentIndex < clipBoxModel.count) {
                                let item = clipBoxModel.get(clipList.currentIndex);
                                if (item) {
                                    deleteClip(item.id);
                                }
                            }
                            event.accepted = true;
                        }
                        Keys.onEscapePressed: function(event) {
                            closeClipboard();
                            event.accepted = true;
                        }
                    }

                    ClickButton {
                        id: clearBtn
                        enabled: !clipboardWindow.isClearingClips && clipBoxModel.count > 0
                        Layout.preferredWidth: clipboardWindow.s(80)
                        Layout.preferredHeight: clipboardWindow.s(36)
                        horizontalPadding: clipboardWindow.s(10)
                        cornerRadius: Math.min(ThemeBackend.borderRadius, clipboardWindow.s(10))
                        buttonText: typeof I18n !== "undefined" ? (I18n.t("clipboard.clear") || "Clear") : "Clear"
                        textFontSize: clipboardWindow.s(11)
                        buttonIcon: "󰆴"
                        iconFontSize: clipboardWindow.s(14)
                        accentColor: Festive.decorations ? Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, clearBtn.enabled ? 0.22 : 0.08)) : ThemeBackend.surface0
                        bgOpacity: ThemeBackend.glassActive ? 0.0 : 1.0
                        textColor: ThemeBackend.text
                        visible: true

                        onTriggered: {
                            clipboardWindow.animateClear();
                        }
                    }
                }

                Item {
                    id: listContainer
                    z: 1
                    anchors.left: parent.left
                    anchors.right: parent.right
                    y: contentContainer.isSearchAtBottom ? 0 : (searchRow.height + clipboardWindow.s(10))
                    height: Math.max(0, parent.height - searchRow.height - clipboardWindow.s(10))
                    clip: true

                    NumberAnimation {
                        id: scrollAnim
                        target: clipList
                        property: "contentY"
                        duration: 250
                        easing.type: Easing.OutCubic
                    }

                    Text {
                        id: sharedTextMeasure
                        visible: false
                        width: Math.max(10, clipboardWindow.baseLauncherWidth - clipboardWindow.s(96))
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: clipboardWindow.s(12)
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                    }

                    function textNeedsExpand(str) {
                        if (!str || str.length === 0) return false;
                        if (str.indexOf("\n") !== -1 || str.length > 45) return true;
                        sharedTextMeasure.text = str;
                        return sharedTextMeasure.lineCount >= 2 || sharedTextMeasure.paintedHeight > clipboardWindow.s(18);
                    }

                    Component {
                        id: rowGlassComp
                        GlassFill {
                            anchors.fill: parent
                            radius: parent ? parent.cardRadius : 0
                            allowed: true
                            forceClear: parent ? parent.selected : false
                            tintColor: (parent && parent.selected) ? (Festive.decorations ? Festive.green : ThemeBackend.text) : ThemeBackend.surface1
                            tintAmount: (parent && parent.selected) ? (Festive.decorations ? 0.2 : 0.1) : 0.3
                            tintStrength: 1.0
                            press: parent ? (parent.pressed ? 0.8 : (parent.selected ? 0.6 : (parent.hovered ? 0.25 : 0))) : 0
                            pulse: parent ? parent.flash : 0
                        }
                    }

                    Component {
                        id: iconGlassComp
                        GlassFill {
                            anchors.fill: parent
                            radius: parent ? parent.iconRadius : 0
                            allowed: true
                            forceClear: parent ? parent.selected : false
                            tintColor: (parent && parent.selected) ? ThemeBackend.text : ThemeBackend.surface2
                            tintAmount: (parent && parent.selected) ? 0.1 : 0.3
                            tintStrength: 1.0
                        }
                    }

                    Component {
                        id: imageCardComp
                        Item {
                            id: imgHost
                            anchors.fill: parent
                            readonly property var hostLoader: parent

                            Image {
                                id: clipCardImgSource
                                anchors.centerIn: parent
                                width: 1
                                height: 1
                                opacity: 0.001
                                source: (imgHost.hostLoader && imgHost.hostLoader.imgContent && (imgHost.hostLoader.imgContent.startsWith("file://") || imgHost.hostLoader.imgContent.startsWith("/"))) ? (imgHost.hostLoader.imgContent.startsWith("file://") ? imgHost.hostLoader.imgContent : "file://" + imgHost.hostLoader.imgContent) : ""
                                asynchronous: true
                                smooth: true
                                cache: false
                                sourceSize: Qt.size(Math.round(clipboardWindow.baseLauncherWidth * (Screen.devicePixelRatio || 1)), Math.round(clipboardWindow.s(250) * (Screen.devicePixelRatio || 1)))
                            }

                            ShaderEffect {
                                anchors.fill: parent
                                visible: clipCardImgSource.status === Image.Ready && clipCardImgSource.implicitWidth > 0 && clipCardImgSource.implicitHeight > 0
                                property variant src: clipCardImgSource
                                property vector2d itemSize: Qt.vector2d(width, height)
                                property vector2d texSize: Qt.vector2d(clipCardImgSource.implicitWidth, clipCardImgSource.implicitHeight)
                                property real radius: imgHost.hostLoader ? imgHost.hostLoader.cardRadius : 0
                                property real expandProgress: imgHost.hostLoader ? imgHost.hostLoader.expandProgress : 0
                                property real fitMargin: clipboardWindow.s(6) * expandProgress
                                property real dpr: Screen.devicePixelRatio || 1
                                fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/rounded_image.frag.qsb"
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: imgHost.hostLoader ? imgHost.hostLoader.cardRadius : 0
                                color: Qt.rgba(0, 0, 0, (imgHost.hostLoader && imgHost.hostLoader.hovered) ? 0.15 : 0.0)
                                Behavior on color { enabled: clipboardWindow.visible; ColorAnimation { duration: 150 } }
                            }
                        }
                    }

                    Component {
                        id: imageSelectBorderComp
                        Rectangle {
                            anchors.fill: parent
                            radius: parent ? parent.cardRadius : 0
                            color: (parent && parent.selected) ? Qt.alpha(Qt.tint(Festive.decorations ? Festive.green : ThemeBackend.mauve, Qt.alpha(ThemeBackend.text, 0.22)), 0.10) : "transparent"
                            Behavior on color { enabled: clipboardWindow.visible; ColorAnimation { duration: 150 } }
                        }
                    }

                    Component {
                        id: clipSantaHatComp
                        SantaHat {
                            u: clipboardWindow.s(0.4)
                            swaying: clipboardWindow.christmasRunning
                            baseRotation: I18n.rtl ? -16 : 16
                            x: parent ? (I18n.rtl ? (parent.iconX - width * 0.22) : (parent.iconX + parent.iconW - width * 0.72)) : 0
                            y: parent ? (parent.iconY - clipboardWindow.s(5.0)) : 0
                            enabled: false
                        }
                    }

                    Component {
                        id: clipExpandIconComp
                        FlipIcon {
                            readonly property var hostLoader: parent
                            size: hostLoader ? hostLoader.iconSize : clipboardWindow.s(26.4)
                            cornerRadius: clipboardWindow.s(6.6)
                            accentColor: ThemeBackend.surface2
                            iconColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.subtext1
                            autoToggle: false
                            glassAllowed: hostLoader ? hostLoader.allowGlass : false
                            flipped: hostLoader ? hostLoader.isFlipped : false
                            onClicked: {
                                if (hostLoader) hostLoader.triggerExpand();
                            }
                        }
                    }

                    Component {
                        id: clipSummaryComp
                        Text {
                            anchors.fill: parent
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent ? parent.summaryText : ""
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: clipboardWindow.s(12)
                            font.weight: (parent && parent.selected) ? Font.Bold : Font.Normal
                            color: ThemeBackend.text
                            horizontalAlignment: I18n.textAlignment
                            elide: Text.ElideRight
                            maximumLineCount: 2
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                            verticalAlignment: Text.AlignVCenter
                        }
                    }

                    Component {
                        id: clipExpandAreaComp
                        Flickable {
                            id: clipFlickable
                            anchors.fill: parent
                            readonly property var hostLoader: parent
                            contentWidth: width
                            contentHeight: clipPreviewText.implicitHeight
                            boundsBehavior: Flickable.StopAtBounds
                            interactive: contentHeight > height
                            clip: true

                            ScrollBar.vertical: ScrollBar {
                                width: clipboardWindow.s(3)
                                policy: ScrollBar.AsNeeded
                                contentItem: Rectangle { radius: clipboardWindow.s(1.5); color: ThemeBackend.surface2 }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: (mouse) => {
                                    if (!clipFlickable.hostLoader) return;
                                    let idx = clipFlickable.hostLoader.delegateIndex;
                                    let cid = clipFlickable.hostLoader.clipId;
                                    clipList.currentIndex = idx;
                                    if (mouse.button === Qt.RightButton) {
                                        clipboardWindow.pinClip(cid, idx);
                                    } else {
                                        clipboardWindow.copyClip(cid);
                                    }
                                }
                            }

                            Text {
                                id: clipPreviewText
                                width: clipFlickable.width
                                horizontalAlignment: I18n.textAlignment
                                text: clipFlickable.hostLoader ? ((clipboardWindow.expandedClipId === clipFlickable.hostLoader.clipId && clipboardWindow.expandedClipFullText !== "") ? clipboardWindow.expandedClipFullText : clipFlickable.hostLoader.fallbackContent) : ""
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: clipboardWindow.s(12)
                                font.weight: Font.Normal
                                color: ThemeBackend.text
                                wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                            }
                        }
                    }

                    ListView {
                        id: clipList
                        anchors.fill: parent
                        clip: true
                        model: (clipboardWindow.visible || clipboardWindow.isVisible) ? clipBoxModel : null
                        spacing: clipboardWindow.s(4)
                        currentIndex: 0
                        boundsBehavior: Flickable.StopAtBounds
                        cacheBuffer: clipboardWindow.s(260)
                        interactive: !clipboardWindow.isClearingClips && (contentHeight > height)

                        highlightFollowsCurrentItem: false

                        Keys.forwardTo: [searchInput]

                        Keys.onPressed: function(event) {
                            if (event.key === Qt.Key_Backspace) {
                                clipboardWindow.grabInputFocus();
                                if (searchInput.text.length > 0) {
                                    searchInput.text = searchInput.text.slice(0, -1);
                                }
                                event.accepted = true;
                                return;
                            }
                            if (event.text && event.text.length > 0 && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Escape && event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab && event.key !== Qt.Key_Delete) {
                                clipboardWindow.grabInputFocus();
                                searchInput.text += event.text;
                                event.accepted = true;
                            }
                        }

                        function resetScroll() {
                            scrollAnim.stop();
                            positionViewAtBeginning();
                            contentY = 0;
                        }

                        function getItemBounds(idx) {
                            if (idx < 0 || idx >= clipBoxModel.count) return null;
                            let secH = clipboardWindow.s(22);
                            let defaultH = clipboardWindow.s(52);
                            let itemObj = itemAtIndex(idx);
                            let isFirstInSection = false;
                            let curItem = clipBoxModel.get(idx);
                            if (curItem) {
                                if (idx === 0) {
                                    isFirstInSection = (curItem.sectionCategory !== undefined && curItem.sectionCategory !== "");
                                } else {
                                    let prevItem = clipBoxModel.get(idx - 1);
                                    if (prevItem && curItem.sectionCategory !== prevItem.sectionCategory) {
                                        isFirstInSection = true;
                                    }
                                }
                            }

                            if (itemObj) {
                                let topY = Math.max(0, itemObj.y - (isFirstInSection ? secH : 0));
                                let botY = itemObj.y + itemObj.height;
                                return { top: topY, bottom: botY };
                            }

                            let curY = 0;
                            let prevSec = "";
                            for (let i = 0; i <= idx; i++) {
                                let m = clipBoxModel.get(i);
                                if (!m) break;
                                let sec = m.sectionCategory || "";
                                let hasSec = (sec !== "" && sec !== prevSec);
                                if (hasSec) {
                                    curY += secH;
                                    prevSec = sec;
                                }
                                let h = defaultH;
                                let obj = itemAtIndex(i);
                                if (obj) {
                                    h = obj.height;
                                }
                                if (i === idx) {
                                    let topY = Math.max(0, curY - (hasSec ? secH : 0));
                                    let botY = curY + h;
                                    return { top: topY, bottom: botY };
                                }
                                curY += h + spacing;
                            }
                            return { top: Math.max(0, curY), bottom: curY + defaultH };
                        }

                        function ensureVisible(idx, animated) {
                            if (idx < 0 || clipBoxModel.count === 0 || height <= 0) return;
                            let bounds = getItemBounds(idx);
                            if (!bounds) return;

                            let curContentY = scrollAnim.running ? scrollAnim.to : contentY;
                            let maxScroll = Math.max(0, Math.max(contentHeight, bounds.bottom) - height);
                            let newContentY = curContentY;

                            if (bounds.top < curContentY || (bounds.bottom - bounds.top) > height) {
                                newContentY = bounds.top;
                            } else if (bounds.bottom > curContentY + height) {
                                newContentY = bounds.bottom - height;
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

                        onMovementStarted: {
                            scrollAnim.stop();
                        }

                        onCurrentIndexChanged: {
                            if (currentIndex >= 0) {
                                ensureVisible(currentIndex, clipboardWindow.isKeyboardNav);
                            }
                        }

                        section.property: "sectionCategory"
                        section.criteria: ViewSection.FullString
                        section.delegate: Item {
                            width: ListView.view ? ListView.view.width : 0
                            height: clipboardWindow.s(22)
                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: clipboardWindow.s(4)
                                anchors.rightMargin: clipboardWindow.s(4)
                                verticalAlignment: Text.AlignVCenter
                                horizontalAlignment: I18n.textAlignment
                                text: section
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Bold
                                font.pixelSize: clipboardWindow.s(10.5)
                                color: ThemeBackend.subtext0
                                opacity: 0.85
                            }
                        }

                        add: Transition {
                            NumberAnimation {
                                property: "scale"
                                from: 0.96
                                to: 1.0
                                duration: 270
                                easing.type: Easing.OutCubic
                            }
                        }

                        remove: Transition {
                            NumberAnimation {
                                property: "opacity"
                                to: 0.0
                                duration: 170
                                easing.type: Easing.OutCubic
                            }
                            NumberAnimation {
                                property: "scale"
                                to: 0.96
                                duration: 170
                                easing.type: Easing.OutCubic
                            }
                        }

                        displaced: null

                        onContentYChanged: {
                            if (ThemeBackend.liquidGlass && clipboardSurface.backdrop) {
                                clipboardSurface.backdrop.pokeTrack();
                            }
                            if (contentY < 0 && !moving && !flicking) {
                                contentY = 0;
                            }
                            if (clipboardWindow.hasMoreClips && !clipFetcherProc.running && searchInput.text.trim().length === 0) {
                                if (contentY + height >= contentHeight - clipboardWindow.s(450)) {
                                    clipboardWindow.fetchNextClipPage();
                                }
                            }
                        }

                        ScrollBar.vertical: ScrollBar {
                            active: clipList.moving || clipList.movingVertically
                            width: clipboardWindow.s(4)
                            policy: ScrollBar.AsNeeded
                            contentItem: Rectangle { implicitWidth: clipboardWindow.s(4); radius: clipboardWindow.s(2); color: ThemeBackend.surface2 }
                        }

                        delegate: Item {
                            id: clipDelegateWrapper
                            width: ListView.view ? ListView.view.width : 0
                            height: clipDelegateCard.height
                            z: isSelected ? 2 : 1

                            property bool isSelected: index === clipList.currentIndex
                            property real selectFlash: 0.0
                            readonly property real effectiveViewH: Math.max(clipList.height, clipboardWindow.targetLauncherHeight - searchRow.height - clipboardWindow.s(38))
                            readonly property bool inViewport: clipboardWindow.visible && effectiveViewH > 0 && (y + height) > clipList.contentY && y < (clipList.contentY + effectiveViewH)

                            opacity: 0.0
                            Component.onCompleted: appearAnim.start()

                            NumberAnimation {
                                id: appearAnim
                                target: clipDelegateWrapper
                                property: "opacity"
                                to: 1.0
                                duration: 250
                                easing.type: Easing.OutCubic
                            }

                            onIsSelectedChanged: {
                                if (isSelected && rowGlassLoader.item && rowGlassLoader.item.active) selectFlashAnim.restart();
                            }

                            NumberAnimation {
                                id: selectFlashAnim
                                target: clipDelegateWrapper
                                property: "selectFlash"
                                from: 1.0
                                to: 0.0
                                duration: 520
                                easing.type: Easing.OutCubic
                            }

                            scale: clipCardMa.pressed ? 0.98 : 1.0
                            Behavior on scale { enabled: clipboardWindow.visible && clipDelegateWrapper.inViewport; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

                            property bool itemExpanded: false
                            property real itemExpandProgress: itemExpanded ? 1.0 : 0.0
                            onItemExpandProgressChanged: {
                                if (ThemeBackend.liquidGlass && clipboardSurface.backdrop) {
                                    clipboardSurface.backdrop.pokeTrack();
                                }
                            }
                            Behavior on itemExpandProgress {
                                enabled: !clipCardMa.draggingV
                                NumberAnimation {
                                    duration: 250
                                    easing.type: Easing.OutQuart
                                    onRunningChanged: {
                                        if (!running && clipDelegateWrapper.isSelected) {
                                            clipList.ensureVisible(clipList.currentIndex, true);
                                        }
                                    }
                                }
                            }

                            property string clipIdString: (typeof model !== "undefined" && model && model.id !== undefined) ? model.id.toString() : (clipBoxModel.get(index) ? clipBoxModel.get(index).id.toString() : "")

                            onClipIdStringChanged: {
                                itemExpanded = false;
                                dragX = 0;
                            }

                            property real dragX: 0
                            property bool isDismissing: false

                            property real clearDelay: 0
                            SequentialAnimation {
                                id: clearSlideAnim
                                PauseAnimation { duration: clipDelegateWrapper.clearDelay }
                                NumberAnimation {
                                    target: clipDelegateWrapper
                                    property: "dragX"
                                    to: clipList.width * 1.2
                                    duration: 250
                                    easing.type: Easing.OutQuad
                                }
                            }
                            function triggerClearSlide(delayMs) {
                                clearDelay = delayMs;
                                clearSlideAnim.restart();
                            }

                            function toggleExpand() {
                                if (!clipDelegateCard.canExpand) return;
                                if (!itemExpanded && model.type !== "image") {
                                    clipboardWindow.fetchFullText(clipDelegateWrapper.clipIdString);
                                }
                                itemExpanded = !itemExpanded;
                                itemExpandProgress = Qt.binding(() => itemExpanded ? 1.0 : 0.0);
                            }

                            onItemExpandedChanged: {
                                if (itemExpanded) {
                                    clipList.currentIndex = index;
                                    if (model.type !== "image" && clipboardWindow.expandedClipId !== clipIdString) {
                                        clipboardWindow.fetchFullText(clipIdString);
                                    }
                                    clipList.ensureVisible(index, true);
                                }
                            }

                            NumberAnimation {
                                id: clipDragAnim
                                target: clipDelegateWrapper
                                property: "dragX"
                                duration: 250
                                onFinished: {
                                    if (clipDelegateWrapper.isDismissing) {
                                        clipboardWindow.deleteClip(clipDelegateWrapper.clipIdString);
                                    }
                                }
                            }

                            Rectangle {
                                id: clipDelegateCard
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top

                                readonly property bool isImage: model.type === "image"
                                readonly property bool canExpand: {
                                    if (isImage) return true;
                                    let _w = clipboardWindow.baseLauncherWidth;
                                    let _f = ThemeBackend.fontFamily;
                                    let _s = clipboardWindow.s(12);
                                    let c = (model && model.content) ? model.content : "";
                                    return listContainer.textNeedsExpand(c);
                                }
                                readonly property real baseH: clipboardWindow.s(52)
                                readonly property real expandedH: isImage ? clipboardWindow.s(250) : clipboardWindow.s(172)
                                height: baseH + (expandedH - baseH) * clipDelegateWrapper.itemExpandProgress

                                transform: Translate { x: clipDelegateWrapper.dragX }
                                opacity: Math.max(0.0, 1.0 - (Math.abs(clipDelegateWrapper.dragX) / (clipDelegateCard.width * 0.75)))

                                radius: Math.min(ThemeBackend.borderRadius, clipboardWindow.s(12))
                                readonly property bool glassRow: !isImage && ThemeBackend.liquidGlass
                                color: {
                                    if (glassRow) return "transparent";
                                    if (clipDelegateWrapper.isSelected) {
                                        let accent = Festive.decorations ? Festive.green : ThemeBackend.mauve;
                                        return isImage ? ThemeBackend.surface0 : Qt.tint(ThemeBackend.surface1, Qt.alpha(Qt.tint(accent, Qt.alpha(ThemeBackend.text, 0.22)), 0.15));
                                    }
                                    return isImage ? ThemeBackend.surface0 : (clipCardMa.containsMouse ? Qt.lighter(ThemeBackend.surface1, 1.04) : ThemeBackend.surface1);
                                }
                                clip: true

                                Behavior on color { enabled: clipboardWindow.visible && clipDelegateWrapper.inViewport; ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                                Loader {
                                    id: rowGlassLoader
                                    anchors.fill: parent
                                    active: clipDelegateCard.glassRow && clipDelegateWrapper.inViewport
                                    readonly property real cardRadius: clipDelegateCard.radius
                                    readonly property bool selected: clipDelegateWrapper.isSelected
                                    readonly property bool pressed: clipCardMa.pressed
                                    readonly property bool hovered: clipCardMa.containsMouse
                                    readonly property real flash: clipDelegateWrapper.selectFlash
                                    sourceComponent: rowGlassComp
                                }

                                Loader {
                                    id: imageCardLoader
                                    anchors.fill: parent
                                    active: clipDelegateCard.isImage
                                    readonly property string imgContent: (clipDelegateCard.isImage && model && model.content) ? model.content : ""
                                    readonly property real cardRadius: clipDelegateCard.radius
                                    readonly property real expandProgress: clipDelegateWrapper.itemExpandProgress
                                    readonly property bool hovered: clipCardMa.containsMouse
                                    sourceComponent: imageCardComp
                                }

                                Loader {
                                    id: imageSelectBorderLoader
                                    anchors.fill: parent
                                    z: 10
                                    active: clipDelegateCard.isImage
                                    readonly property real cardRadius: clipDelegateCard.radius
                                    readonly property bool selected: clipDelegateWrapper.isSelected
                                    sourceComponent: imageSelectBorderComp
                                }

                                MouseArea {
                                    id: clipCardMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !clipboardWindow.isClearingClips
                                    cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton

                                    property real startRootX: 0
                                    property real startRootY: 0
                                    property bool draggingH: false
                                    property bool draggingV: false

                                    onPressed: (mouse) => {
                                        clipList.currentIndex = index;
                                        let pt = mapToItem(container, mouse.x, mouse.y);
                                        startRootX = pt.x;
                                        startRootY = pt.y;
                                        draggingH = false;
                                        draggingV = false;
                                        clipDragAnim.stop();
                                        clipDelegateWrapper.isDismissing = false;
                                        if (model.type !== "image" && clipDelegateCard.canExpand) {
                                            clipboardWindow.fetchFullText(clipDelegateWrapper.clipIdString);
                                        }
                                    }

                                    onPositionChanged: (mouse) => {
                                        if (!pressed) return;
                                        let pt = mapToItem(container, mouse.x, mouse.y);
                                        let dx = pt.x - startRootX;
                                        let dy = pt.y - startRootY;

                                        if (!draggingH && !draggingV) {
                                            if (Math.abs(dx) > clipboardWindow.s(6) && Math.abs(dx) > Math.abs(dy)) {
                                                draggingH = true;
                                                clipCardMa.preventStealing = true;
                                            } else if (clipDelegateCard.canExpand && Math.abs(dy) > clipboardWindow.s(6) && Math.abs(dy) >= Math.abs(dx)) {
                                                draggingV = true;
                                                clipCardMa.preventStealing = true;
                                                if (model.type !== "image" && clipboardWindow.expandedClipId !== clipDelegateWrapper.clipIdString) {
                                                    clipboardWindow.fetchFullText(clipDelegateWrapper.clipIdString);
                                                }
                                            }
                                        }

                                        if (draggingH) {
                                            clipDelegateWrapper.dragX = dx;
                                        } else if (draggingV && clipDelegateCard.canExpand) {
                                            let dragDist = clipboardWindow.s(120);
                                            let targetProg = clipDelegateWrapper.itemExpanded
                                                ? Math.max(0.0, Math.min(1.0, 1.0 + (dy / dragDist)))
                                                : Math.max(0.0, Math.min(1.0, dy / dragDist));
                                            clipDelegateWrapper.itemExpandProgress = targetProg;
                                        }
                                    }

                                    onReleased: (mouse) => {
                                        clipCardMa.preventStealing = false;
                                        if (draggingH) {
                                            let threshold = clipDelegateCard.width * 0.25;
                                            if (Math.abs(clipDelegateWrapper.dragX) > threshold) {
                                                clipDelegateWrapper.isDismissing = true;
                                                clipDragAnim.easing.type = Easing.OutQuad;
                                                clipDragAnim.from = clipDelegateWrapper.dragX;
                                                clipDragAnim.to = clipDelegateWrapper.dragX > 0 ? clipDelegateCard.width * 1.2 : -clipDelegateCard.width * 1.2;
                                                clipDragAnim.start();
                                            } else {
                                                clipDelegateWrapper.isDismissing = false;
                                                clipDragAnim.easing.type = Easing.OutCubic;
                                                clipDragAnim.from = clipDelegateWrapper.dragX;
                                                clipDragAnim.to = 0;
                                                clipDragAnim.start();
                                            }
                                            draggingH = false;
                                        } else if (draggingV && clipDelegateCard.canExpand) {
                                            if (!clipDelegateWrapper.itemExpanded && clipDelegateWrapper.itemExpandProgress > 0.35) {
                                                clipDelegateWrapper.itemExpanded = true;
                                            } else if (clipDelegateWrapper.itemExpanded && clipDelegateWrapper.itemExpandProgress < 0.65) {
                                                clipDelegateWrapper.itemExpanded = false;
                                            }
                                            clipDelegateWrapper.itemExpandProgress = Qt.binding(() => clipDelegateWrapper.itemExpanded ? 1.0 : 0.0);
                                            draggingV = false;
                                        } else {
                                            let expandItem = clipExpandIconLoader.item;
                                            let inE = false;
                                            if (expandItem && expandItem.visible) {
                                                let ptE = mapToItem(expandItem, mouse.x, mouse.y);
                                                inE = ptE.x >= 0 && ptE.y >= 0 && ptE.x <= expandItem.width && ptE.y <= expandItem.height;
                                            }
                                            if (!inE) {
                                                if (mouse.button === Qt.RightButton) {
                                                    clipboardWindow.pinClip(clipDelegateWrapper.clipIdString, index);
                                                } else {
                                                    clipboardWindow.copyClip(clipDelegateWrapper.clipIdString);
                                                }
                                            }
                                        }
                                    }

                                    onCanceled: {
                                        clipCardMa.preventStealing = false;
                                        if (draggingH) {
                                            clipDelegateWrapper.isDismissing = false;
                                            clipDragAnim.easing.type = Easing.OutCubic;
                                            clipDragAnim.from = clipDelegateWrapper.dragX;
                                            clipDragAnim.to = 0;
                                            clipDragAnim.start();
                                            draggingH = false;
                                        }
                                        if (draggingV && clipDelegateCard.canExpand) {
                                            clipDelegateWrapper.itemExpandProgress = Qt.binding(() => clipDelegateWrapper.itemExpanded ? 1.0 : 0.0);
                                            draggingV = false;
                                        }
                                    }
                                }

                                Rectangle {
                                    id: clipTypeIcon
                                    x: I18n.rtl ? (parent.width - width - clipboardWindow.s(8)) : clipboardWindow.s(8)
                                    y: clipboardWindow.s(11)
                                    width: clipboardWindow.s(30)
                                    height: clipboardWindow.s(30)
                                    radius: clipboardWindow.s(8)
                                    color: clipDelegateCard.glassRow ? "transparent" : ThemeBackend.surface2
                                    clip: true
                                    z: 3
                                    visible: (clipDelegateCard.isImage || clipDelegateWrapper.itemExpandProgress < 0.99) && opacity > 0.001
                                    opacity: clipDelegateCard.isImage ? 1.0 : Math.max(0.0, 1.0 - clipDelegateWrapper.itemExpandProgress * 2.0)

                                    Behavior on color { enabled: clipboardWindow.visible && clipDelegateWrapper.inViewport; ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                                    Loader {
                                        id: iconGlassLoader
                                        anchors.fill: parent
                                        active: rowGlassLoader.item !== null && clipTypeIcon.visible
                                        readonly property real iconRadius: clipTypeIcon.radius
                                        readonly property bool selected: clipDelegateWrapper.isSelected
                                        sourceComponent: iconGlassComp
                                    }

                                    Text {
                                        id: delegateFontIcon
                                        anchors.centerIn: parent
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: clipboardWindow.s(14)
                                        color: (!clipDelegateCard.isImage && clipDelegateWrapper.isSelected) || ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.subtext0
                                        text: model.type === "image" ? "󰋩" : "󰈙"

                                        Behavior on color { enabled: clipboardWindow.visible && clipDelegateWrapper.inViewport; ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                    }
                                }

                                Loader {
                                    z: 5
                                    active: Festive.decorations && clipDelegateWrapper.isSelected && !clipDelegateCard.isImage && clipDelegateWrapper.itemExpandProgress < 0.05
                                    readonly property real iconX: clipTypeIcon.x
                                    readonly property real iconY: clipTypeIcon.y
                                    readonly property real iconW: clipTypeIcon.width
                                    sourceComponent: clipSantaHatComp
                                }

                                Loader {
                                    id: clipExpandIconLoader
                                    z: 4
                                    active: clipDelegateCard.canExpand
                                    readonly property int iconSize: clipboardWindow.s(26.4)
                                    x: I18n.rtl ? clipboardWindow.s(8) : (parent.width - iconSize - clipboardWindow.s(8))
                                    y: clipboardWindow.s(12.8)
                                    readonly property bool allowGlass: clipDelegateWrapper.inViewport && (!clipDelegateCard.glassRow || rowGlassLoader.item !== null)
                                    readonly property bool isFlipped: clipDelegateWrapper.itemExpandProgress > 0.5
                                    function triggerExpand() {
                                        clipList.currentIndex = index;
                                        clipDelegateWrapper.toggleExpand();
                                    }
                                    sourceComponent: clipExpandIconComp
                                }

                                Loader {
                                    id: clipSummaryLoader
                                    z: 2
                                    x: !I18n.rtl ? (clipTypeIcon.x + clipTypeIcon.width + clipboardWindow.s(8)) : (clipDelegateCard.canExpand ? clipboardWindow.s(38) : clipboardWindow.s(12))
                                    width: Math.max(0, parent.width - x - (!I18n.rtl ? (clipDelegateCard.canExpand ? clipboardWindow.s(38) : clipboardWindow.s(12)) : (clipTypeIcon.width + clipboardWindow.s(16))))
                                    y: clipboardWindow.s(10)
                                    height: clipboardWindow.s(32)
                                    active: !clipDelegateCard.isImage
                                    visible: active && clipDelegateWrapper.itemExpandProgress < 0.99 && opacity > 0.001
                                    opacity: Math.max(0.0, 1.0 - clipDelegateWrapper.itemExpandProgress * 2.0)
                                    clip: true
                                    readonly property string summaryText: model.content || ""
                                    readonly property bool selected: clipDelegateWrapper.isSelected
                                    sourceComponent: clipSummaryComp
                                }

                                Loader {
                                    id: clipExpandAreaLoader
                                    z: 3
                                    active: !clipDelegateCard.isImage && clipDelegateWrapper.itemExpandProgress > 0.01
                                    visible: active
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    anchors.leftMargin: I18n.rtl ? (clipDelegateCard.canExpand ? clipboardWindow.s(42) : clipboardWindow.s(10)) : clipboardWindow.s(10)
                                    anchors.topMargin: clipboardWindow.s(10)
                                    anchors.bottomMargin: clipboardWindow.s(10)
                                    anchors.rightMargin: I18n.rtl ? clipboardWindow.s(10) : (clipDelegateCard.canExpand ? clipboardWindow.s(42) : clipboardWindow.s(10))
                                    clip: true
                                    opacity: Math.max(0.0, (clipDelegateWrapper.itemExpandProgress - 0.15) / 0.85)
                                    readonly property int delegateIndex: index
                                    readonly property string clipId: clipDelegateWrapper.clipIdString
                                    readonly property string fallbackContent: (model && model.content) ? model.content : ""
                                    sourceComponent: clipExpandAreaComp
                                }
                            }
                        }
                    }
                }
            }

            Loader {
                id: searchOverLoader
                z: 15
                active: Festive.decorations && clipboardWindow.visible
                visible: contentContainer.height >= searchRow.height && searchInput.width > 0
                x: contentContainer.x + searchRow.x + searchInput.x
                y: contentContainer.y + searchRow.y + searchInput.y
                width: searchInput.width
                height: searchInput.height
                sourceComponent: Component {
                    ClipboardInputChristmasDecor {
                        anchors.fill: parent
                        cornerRadius: searchInput.cornerRadius
                    }
                }
            }

            Loader {
                id: clearOverLoader
                z: 15
                active: Festive.decorations && clipboardWindow.visible
                visible: contentContainer.height >= searchRow.height && clearBtn.width > 0
                x: contentContainer.x + searchRow.x + clearBtn.x
                y: contentContainer.y + searchRow.y + clearBtn.y
                width: clearBtn.width
                height: clearBtn.height
                sourceComponent: Component {
                    ClipboardButtonChristmasDecor {
                        anchors.fill: parent
                        cornerRadius: clearBtn.cornerRadius
                        outerOnLeft: clearBtn.x < searchInput.x
                    }
                }
            }

            Loader {
                id: christmasOverLoader
                anchors.fill: parent
                z: 20
                active: Festive.decorations && clipboardWindow.visible
                sourceComponent: Component {
                    ClipboardChristmasOver {
                        host: clipboardWindow
                    }
                }
            }
        }
    }
}
