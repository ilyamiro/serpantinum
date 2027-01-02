import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../"
import "../reusables"
import "."

Variants {
    model: Quickshell.screens

    delegate: Component {
        PanelWindow {
            id: floatingWidget
            required property var modelData
            screen: modelData

            WlrLayershell.namespace: "qs-floating-overlay"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: shouldHaveKeyboardFocus ? Compositor.interactiveKeyboardFocus : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            visible: surfaceNeeded

            Component.onCompleted: FloatingController.registerInstance(floatingWidget)
            Component.onDestruction: FloatingController.unregisterInstance(floatingWidget)

            readonly property real screenWidth: (screen && screen.width > 0) ? screen.width : width
            readonly property real screenHeight: (screen && screen.height > 0) ? screen.height : height

            readonly property bool surfaceActive: isSidebarVisible || isPeekVisible || isPinned || isExpanded
                || visibleProgress > 0.001 || expandProgress > 0.001
                || pendingMode !== "" || edgeTransitionTimer.running || teleportTimer.running
            readonly property bool surfaceNeeded: surfaceActive || surfaceLingerTimer.running
            readonly property bool christmasRunning: Festive.decorations && floatingWidget.visible && (isSidebarVisible || visibleProgress > 0.001)
            readonly property bool peekChristmasRunning: Festive.decorations && floatingWidget.visible && isPeekVisible
            readonly property real christmasCornerTL: (activeEdge === "right" || activeEdge === "bottom") ? containerRadius : 0
            readonly property real christmasCornerTR: (activeEdge === "left" || activeEdge === "bottom") ? containerRadius : 0
            readonly property real christmasCornerBR: (activeEdge === "left" || activeEdge === "top") ? containerRadius : 0
            readonly property real christmasCornerBL: (activeEdge === "right" || activeEdge === "top") ? containerRadius : 0

            onSurfaceActiveChanged: {
                if (!surfaceActive) surfaceLingerTimer.restart();
            }

            Timer {
                id: surfaceLingerTimer
                interval: 2000
            }

            readonly property bool shouldHaveKeyboardFocus: isSidebarVisible && (isExpanded || hasInputFocus)

            readonly property bool hasInputFocus: {
                let loader = (typeof moduleRepeater !== "undefined" && activeIndex >= 0 && activeIndex < moduleRepeater.count)
                    ? moduleRepeater.itemAt(activeIndex)
                    : null;
                let mod = (loader && loader.status === Loader.Ready && loader.item) ? loader.item : null;
                if (mod && mod.hasInputFocus !== undefined) {
                    return Boolean(mod.hasInputFocus);
                }
                return false;
            }

            onHasInputFocusChanged: {
                if (hasInputFocus) {
                    hideTimer.stop();
                    floatingWidget.useGraceTimer = false;
                }
            }

            readonly property bool isPopupHovered: {
                let loader = (typeof moduleRepeater !== "undefined" && activeIndex >= 0 && activeIndex < moduleRepeater.count)
                    ? moduleRepeater.itemAt(activeIndex)
                    : null;
                let mod = (loader && loader.status === Loader.Ready && loader.item) ? loader.item : null;
                return !!(mod && mod.hasHoveredPopup !== undefined && mod.hasHoveredPopup);
            }

            onIsPopupHoveredChanged: {
                if (isPopupHovered) {
                    floatingWidget.useGraceTimer = false;
                    hideTimer.stop();
                } else {
                    floatingWidget.kickTimer();
                }
            }

            function grabKeyboardFocus() {
                if (!shouldHaveKeyboardFocus) return;
                if (typeof floatingWidget.requestActivate === "function") {
                    floatingWidget.requestActivate();
                }
                if (!hasInputFocus) {
                    focusTracker.forceActiveFocus();
                }
            }

            anchors {
                top: true; bottom: true; left: true; right: true
            }

            onShouldHaveKeyboardFocusChanged: {
                if (shouldHaveKeyboardFocus) {
                    grabKeyboardFocus();
                    Qt.callLater(grabKeyboardFocus);
                }
            }

            property bool modulesWarm: false

            onIsPeekVisibleChanged: {
                if (isPeekVisible) modulesWarm = true;
            }

            onIsSidebarVisibleChanged: {
                if (isSidebarVisible) {
                    modulesWarm = true;
                    SysData.prewarm();
                    grabKeyboardFocus();
                    Qt.callLater(grabKeyboardFocus);
                }
            }

            property int configRevision: 0

            property string barPosition: SurfaceRegistry.barPosition
            property bool barAutohide: SurfaceRegistry.barAutohide

            property real barInset: (barAutohide || !SurfaceRegistry.isBarEnabledOnScreen(floatingWidget.screen)) ? 0 : s(48)
            property real topBound: barPosition === "top" ? barInset : 0
            property real bottomBound: floatingWidget.screenHeight - (barPosition === "bottom" ? barInset : 0)
            property real leftBound: barPosition === "left" ? barInset : 0
            property real rightBound: floatingWidget.screenWidth - (barPosition === "right" ? barInset : 0)

            property bool freeFullscreenEdges: Config.getSetting("general.quickactionsFreeFullscreenEdges", false) === true
            property real edgeHitSize: freeFullscreenEdges && Compositor.isFullscreenOn(floatingWidget.screen) ? 0 : Math.max(2, Math.round(s(3)))

            property var defaultDockSettings: ({
                "enabled": true,
                "position": "bottom",
                "elementSize": 44,
                "floating": false,
                "editing": false,
                "apps": []
            })

            property var rawDockSettings: {
                let dummy = configRevision;
                if (Config.rawSettings && Config.rawSettings.dock) {
                    return Config.rawSettings.dock;
                }
                if (typeof Config.getSetting === "function") {
                    return Config.getSetting("dock", defaultDockSettings);
                }
                return defaultDockSettings;
            }

            property bool dockEnabled: (rawDockSettings && rawDockSettings.enabled !== undefined) ? rawDockSettings.enabled : true
            property string dockPosition: (rawDockSettings && rawDockSettings.position !== undefined) ? rawDockSettings.position : "bottom"
            property int dockElementSize: (rawDockSettings && rawDockSettings.elementSize !== undefined) ? rawDockSettings.elementSize : 44
            property bool dockEditMode: (rawDockSettings && rawDockSettings.editing !== undefined) ? rawDockSettings.editing : false

            property bool enableScrolling: (rawDockSettings && rawDockSettings.enableScrolling !== undefined) ? Boolean(rawDockSettings.enableScrolling) : false
            property int dockVisibleElements: (rawDockSettings && rawDockSettings.visibleElements !== undefined && !isNaN(rawDockSettings.visibleElements) && rawDockSettings.visibleElements > 0) ? rawDockSettings.visibleElements : 7

            property var dockAppsList: (rawDockSettings && rawDockSettings.apps && Array.isArray(rawDockSettings.apps)) ? rawDockSettings.apps : []
            property int dockItemCount: {
                if (dockAppsList.length > 0) return dockAppsList.length;
                if (dockEditMode) return 6;
                return 0;
            }
            property int effectiveDockItemCount: {
                if (enableScrolling && dockItemCount > 0) {
                    return Math.min(dockItemCount, Math.max(1, dockVisibleElements));
                }
                return dockItemCount;
            }
            property bool isDockActive: dockEnabled && (dockItemCount > 0 || dockEditMode)

            property real dockOuterCornerRadius: {
                let br = (ThemeBackend.borderRadius !== undefined) ? ThemeBackend.borderRadius : 8;
                return br <= 16 ? br * 2 : Math.min(32, 32 - 16 * Math.exp(-(br - 16) / 12));
            }

            property real dockLength: {
                if (!isDockActive) return 0;
                let spacing = dockEditMode ? s(10) : s(8);
                let count = effectiveDockItemCount;
                let contentLen = count * s(dockElementSize) + Math.max(0, count - 1) * spacing;
                let baseLen = contentLen + s(20) + (dockOuterCornerRadius * 2) + s(12);
                return baseLen * 1.2;
            }

            property real dockHStart: Math.max(leftBound, Math.round((floatingWidget.screenWidth - dockLength) / 2))
            property real dockHEnd: Math.min(rightBound, Math.round((floatingWidget.screenWidth + dockLength) / 2))

            property real dockVStart: Math.max(topBound, Math.round((floatingWidget.screenHeight - dockLength) / 2))
            property real dockVEnd: Math.min(bottomBound, Math.round((floatingWidget.screenHeight + dockLength) / 2))

            readonly property bool isDockOnTop: isDockActive && dockPosition === "top"
            readonly property real topEdgeA_x: leftBound
            readonly property real topEdgeA_w: (barPosition === "top") ? 0 : (isDockOnTop ? Math.max(0, dockHStart - leftBound) : (rightBound - leftBound))
            readonly property real topEdgeB_x: isDockOnTop ? dockHEnd : rightBound
            readonly property real topEdgeB_w: (barPosition === "top" || !isDockOnTop) ? 0 : Math.max(0, rightBound - dockHEnd)

            readonly property bool isDockOnBottom: isDockActive && dockPosition === "bottom"
            readonly property real bottomEdgeA_x: leftBound
            readonly property real bottomEdgeA_w: (barPosition === "bottom") ? 0 : (isDockOnBottom ? Math.max(0, dockHStart - leftBound) : (rightBound - leftBound))
            readonly property real bottomEdgeB_x: isDockOnBottom ? dockHEnd : rightBound
            readonly property real bottomEdgeB_w: (barPosition === "bottom" || !isDockOnBottom) ? 0 : Math.max(0, rightBound - dockHEnd)

            readonly property bool isDockOnLeft: isDockActive && dockPosition === "left"
            readonly property real leftEdgeA_y: topBound
            readonly property real leftEdgeA_h: (barPosition === "left") ? 0 : (isDockOnLeft ? Math.max(0, dockVStart - topBound) : (bottomBound - topBound))
            readonly property real leftEdgeB_y: isDockOnLeft ? dockVEnd : bottomBound
            readonly property real leftEdgeB_h: (barPosition === "left" || !isDockOnLeft) ? 0 : Math.max(0, bottomBound - dockVEnd)

            readonly property bool isDockOnRight: isDockActive && dockPosition === "right"
            readonly property real rightEdgeA_y: topBound
            readonly property real rightEdgeA_h: (barPosition === "right") ? 0 : (isDockOnRight ? Math.max(0, dockVStart - topBound) : (bottomBound - topBound))
            readonly property real rightEdgeB_y: isDockOnRight ? dockVEnd : bottomBound
            readonly property real rightEdgeB_h: (barPosition === "right" || !isDockOnRight) ? 0 : Math.max(0, bottomBound - dockVEnd)

            readonly property bool isAnyEdgeHovered: topEdgeA.containsMouse || topEdgeB.containsMouse ||
                                                     bottomEdgeA.containsMouse || bottomEdgeB.containsMouse ||
                                                     leftEdgeA.containsMouse || leftEdgeB.containsMouse ||
                                                     rightEdgeA.containsMouse || rightEdgeB.containsMouse ||
                                                     topTrigger.hovered || bottomTrigger.hovered ||
                                                     leftTrigger.hovered || rightTrigger.hovered

            FloatingEdgeTrigger {
                id: topTrigger
                screen: floatingWidget.screen
                host: floatingWidget
                edge: "top"
                visible: !floatingWidget.visible && thickness > 0 && (lengthA > 0 || lengthB > 0)
                inset: floatingWidget.topBound
                thickness: floatingWidget.edgeHitSize
                startA: floatingWidget.topEdgeA_x
                lengthA: floatingWidget.topEdgeA_w
                startB: floatingWidget.topEdgeB_x
                lengthB: floatingWidget.topEdgeB_w
            }

            FloatingEdgeTrigger {
                id: bottomTrigger
                screen: floatingWidget.screen
                host: floatingWidget
                edge: "bottom"
                visible: !floatingWidget.visible && thickness > 0 && (lengthA > 0 || lengthB > 0)
                inset: floatingWidget.screenHeight - floatingWidget.bottomBound
                thickness: floatingWidget.edgeHitSize
                startA: floatingWidget.bottomEdgeA_x
                lengthA: floatingWidget.bottomEdgeA_w
                startB: floatingWidget.bottomEdgeB_x
                lengthB: floatingWidget.bottomEdgeB_w
            }

            FloatingEdgeTrigger {
                id: leftTrigger
                screen: floatingWidget.screen
                host: floatingWidget
                edge: "left"
                visible: !floatingWidget.visible && thickness > 0 && (lengthA > 0 || lengthB > 0)
                inset: floatingWidget.leftBound
                thickness: floatingWidget.edgeHitSize
                startA: floatingWidget.leftEdgeA_y
                lengthA: floatingWidget.leftEdgeA_h
                startB: floatingWidget.leftEdgeB_y
                lengthB: floatingWidget.leftEdgeB_h
            }

            FloatingEdgeTrigger {
                id: rightTrigger
                screen: floatingWidget.screen
                host: floatingWidget
                edge: "right"
                visible: !floatingWidget.visible && thickness > 0 && (lengthA > 0 || lengthB > 0)
                inset: floatingWidget.screenWidth - floatingWidget.rightBound
                thickness: floatingWidget.edgeHitSize
                startA: floatingWidget.rightEdgeA_y
                lengthA: floatingWidget.rightEdgeA_h
                startB: floatingWidget.rightEdgeB_y
                lengthB: floatingWidget.rightEdgeB_h
            }

            function handleEdgeEntered(edge, mousePos) {
                SysData.prewarm();
                peekHideTimer.stop();
                if (floatingWidget.isSidebarVisible || floatingWidget.pendingMode === "sidebar") {
                    floatingWidget.showSidebar(edge, mousePos);
                } else if (floatingWidget.isPeekVisible) {
                    floatingWidget.showPeek(edge, mousePos);
                } else {
                    peekShowTimer.pendingShowEdge = edge;
                    peekShowTimer.pendingShowPos = mousePos;
                    peekShowTimer.restart();
                }
            }

            function handleEdgePositionChanged(edge, mousePos) {
                if (floatingWidget.isSidebarVisible || floatingWidget.pendingMode === "sidebar") {
                    floatingWidget.showSidebar(edge, mousePos);
                } else if (floatingWidget.isPeekVisible) {
                    floatingWidget.showPeek(edge, mousePos);
                } else {
                    peekShowTimer.pendingShowPos = mousePos;
                }
            }

            function handleEdgeExited() {
                peekShowTimer.stop();
                peekHideTimer.restart();
            }

            function handleEdgeHandoff() {
                edgeHandoffTimer.restart();
            }

            Timer {
                id: edgeHandoffTimer
                interval: 400
                onTriggered: peekHideTimer.restart()
            }

            Connections {
                target: Config
                function onDataReadyChanged() { floatingWidget.configRevision++; }
                function onRawSettingsChanged() { floatingWidget.configRevision++; }
            }

            Timer {
                id: initAnimTimer
                interval: 500
                running: true
                onTriggered: floatingWidget.disableAnim = false
            }

            Timer {
                id: positionChangeAnimTimer
                interval: 350
                onTriggered: {
                    if (!edgeTransitionTimer.running && !teleportTimer.running) {
                        floatingWidget.disableAnim = false;
                    }
                }
            }

            onBarPositionChanged: {
                floatingWidget.disableAnim = true;
                if (activeEdge === barPosition) {
                    if (barPosition === "top") activeEdge = "bottom";
                    else if (barPosition === "bottom") activeEdge = "top";
                    else if (barPosition === "left") activeEdge = "right";
                    else if (barPosition === "right") activeEdge = "left";
                }
                positionChangeAnimTimer.restart();
            }

            onActiveEdgeChanged: {
                if (!isSidebarVisible && !isPeekVisible) {
                    floatingWidget.disableAnim = true;
                    positionChangeAnimTimer.restart();
                }
            }

            function cycleTab(direction) {
                let step = activeEdge === "top" ? -direction : direction;
                activeIndex = (activeIndex + step + tabCount) % tabCount;
                kickTimer();
            }

            Item {
                id: focusTracker
                focus: true
                Keys.onTabPressed: event => {
                    if (!floatingWidget.hasInputFocus && !floatingWidget.childIntercepts("Tab")) {
                        floatingWidget.cycleTab(1);
                        event.accepted = true;
                    }
                }
                Keys.onBacktabPressed: event => {
                    if (!floatingWidget.hasInputFocus && !floatingWidget.childIntercepts("Backtab")) {
                        floatingWidget.cycleTab(-1);
                        event.accepted = true;
                    }
                }
                Keys.onPressed: event => {
                    if (event.accepted) return;
                    if (event.key === Qt.Key_Tab) {
                        if (!floatingWidget.hasInputFocus && !floatingWidget.childIntercepts("Tab")) {
                            floatingWidget.cycleTab(1);
                            event.accepted = true;
                        }
                    } else if (event.key === Qt.Key_Backtab) {
                        if (!floatingWidget.hasInputFocus && !floatingWidget.childIntercepts("Backtab")) {
                            floatingWidget.cycleTab(-1);
                            event.accepted = true;
                        }
                    }
                }
            }

            property bool isPinned: false
            property bool useGraceTimer: false
            property bool heldOpen: false
            readonly property bool isOpen: (isSidebarVisible && isExpanded) || (pendingMode === "sidebar" && pendingWasExpanded)

            onIsPinnedChanged: {
                if (!isPinned) kickTimer();
            }

            property int hoveredBars: 0

            readonly property var tabModules: PluginManager.quickActionTabs.length === 0 ? builtinTabModules : builtinTabModules.concat(PluginManager.quickActionTabs.map(t => ({ id: t.key, source: t.url, name: t.name, icon: t.icon, eager: false, tabId: t.id })))

            readonly property var builtinTabModules: [
                { id: "draw", source: "actions/DrawAction.qml", labelKey: "quickactions.tabs.draw", icon: "󰽉", eager: false },
                { id: "system", source: "actions/SystemUsage.qml", labelKey: "quickactions.tabs.system", icon: "󰍛", eager: false },
                { id: "timer", source: "actions/Timer.qml", labelKey: "quickactions.tabs.timer", icon: "󰔛", eager: true },
                { id: "notes", source: "actions/Notes.qml", labelKey: "quickactions.tabs.notes", icon: "󰈙", eager: false },
                { id: "calculator", source: "actions/Calculator.qml", labelKey: "quickactions.tabs.calculator", icon: "󰃬", eager: false }
            ]

            property int tabCount: Math.max(1, tabModules.length)

            onTabCountChanged: {
                if (activeIndex >= tabCount) activeIndex = 0;
            }

            function getTabInfo(index) {
                let mod = (index >= 0 && index < tabModules.length) ? tabModules[index] : null;
                if (mod) return { name: mod.tabId !== undefined ? mod.name : I18n.t(mod.labelKey), icon: mod.icon };
                return { name: I18n.t("quickactions.tabs.tab"), icon: "󰍜" };
            }

            function getTabName(index) {
                return getTabInfo(index).name;
            }

            function getTabIcon(index) {
                return getTabInfo(index).icon;
            }

            function activeModuleItem() {
                if (typeof moduleRepeater === "undefined" || activeIndex < 0 || activeIndex >= moduleRepeater.count) return null;
                let loader = moduleRepeater.itemAt(activeIndex);
                return (loader && loader.status === Loader.Ready && loader.item) ? loader.item : null;
            }

            TextMetrics {
                id: activeTabMetrics
                font.family: ThemeBackend.fontFamily
                font.pixelSize: floatingWidget.s(10)
                font.weight: Font.Bold
                text: floatingWidget.getTabName(floatingWidget.activeIndex)
            }

            function matchesScreen(targetScreen) {
                return targetScreen && floatingWidget.screen
                    && (targetScreen === floatingWidget.screen || targetScreen.name === floatingWidget.screen.name);
            }

            function setIndex(index) {
                let newIndex = parseInt(index);
                if (!isNaN(newIndex) && newIndex >= 0 && newIndex < floatingWidget.tabCount) {
                    floatingWidget.activeIndex = newIndex;
                }
            }

            function showSystemUsage() {
                floatingWidget.showTab("system", 1);
            }

            function showNotes() {
                floatingWidget.showTab("notes", 3);
            }

            function showTab(key, fallbackIndex) {
                let needle = String(key || "").trim().toLowerCase();
                let tabIndex = fallbackIndex !== undefined ? fallbackIndex : 0;
                for (let i = 0; i < floatingWidget.tabModules.length; i++) {
                    let mod = floatingWidget.tabModules[i];
                    if (mod.id === needle || (mod.tabId === undefined && mod.source.toLowerCase().indexOf(needle) !== -1)) {
                        tabIndex = i;
                        break;
                    }
                }
                floatingWidget.activeIndex = tabIndex;
                let sideEdge = (floatingWidget.barPosition === "left") ? "right" : "left";
                let centerPos = floatingWidget.screenHeight / 2;
                floatingWidget.useGraceTimer = true;
                floatingWidget.showSidebar(sideEdge, centerPos, true);
                hideTimer.restart();
            }

            function openPanel() {
                if (floatingWidget.isPinned) {
                    floatingWidget.isExpanded = true;
                    return;
                }
                if (floatingWidget.isOpen) return;
                floatingWidget.useGraceTimer = false;
                if (floatingWidget.isSidebarVisible && floatingWidget.pendingMode === "") {
                    floatingWidget.isExpanded = true;
                } else {
                    let sideEdge = (floatingWidget.barPosition === "left") ? "right" : "left";
                    floatingWidget.showSidebar(sideEdge, floatingWidget.screenHeight / 2, true);
                    if (floatingWidget.pendingMode === "sidebar") floatingWidget.pendingWasExpanded = true;
                }
                floatingWidget.heldOpen = floatingWidget.isOpen;
            }

            function closePanel() {
                let wasOpen = floatingWidget.isOpen;
                if (floatingWidget.hasInputFocus) floatingWidget.unfocusAllInputs();
                if (floatingWidget.isPinned) {
                    floatingWidget.isExpanded = false;
                    return wasOpen;
                }
                edgeTransitionTimer.stop();
                teleportTimer.stop();
                peekShowTimer.stop();
                if (floatingWidget.pendingMode !== "") {
                    floatingWidget.pendingMode = "";
                    floatingWidget.disableAnim = false;
                }
                hideTimer.stop();
                floatingWidget.heldOpen = false;
                floatingWidget.useGraceTimer = false;
                floatingWidget.isExpanded = false;
                floatingWidget.isSidebarVisible = false;
                floatingWidget.isPeekVisible = false;
                return wasOpen;
            }

            function childIntercepts(sequenceStr) {
                if (!isExpanded) return false;

                if (typeof moduleRepeater !== "undefined" && activeIndex >= 0 && activeIndex < moduleRepeater.count) {
                    let loader = moduleRepeater.itemAt(activeIndex);
                    if (loader && loader.status === Loader.Ready && loader.item) {
                        if (loader.item.interceptedShortcuts !== undefined) {
                            if (loader.item.interceptedShortcuts.includes(sequenceStr)) return true;
                            if ((sequenceStr === "Backtab" || sequenceStr === "Shift+Tab") &&
                                (loader.item.interceptedShortcuts.includes("Backtab") || loader.item.interceptedShortcuts.includes("Shift+Tab"))) {
                                return true;
                            }
                        }
                    }
                }
                return false;
            }

            function kickTimer() {
                if (!isPinned && !floatingWidget.hasInputFocus) {
                    if ((typeof mainHoverTracker !== "undefined" && mainHoverTracker.hovered) ||
                        (typeof sidebarDragArea !== "undefined" && (sidebarDragArea.containsMouse || sidebarDragArea.pressed)) ||
                        (typeof gridMouseArea !== "undefined" && (gridMouseArea.containsMouse || gridMouseArea.pressed)) ||
                        (typeof peekMouse !== "undefined" && (peekMouse.containsMouse || peekMouse.pressed)) ||
                        (typeof pinMouse !== "undefined" && pinMouse.containsMouse) ||
                        (typeof expandMouse !== "undefined" && expandMouse.containsMouse) ||
                        floatingWidget.isPopupHovered ||
                        floatingWidget.hoveredBars > 0) {
                        return;
                    }
                    hideTimer.restart();
                }
            }

            Shortcut { enabled: floatingWidget.isSidebarVisible && !floatingWidget.hasInputFocus && !floatingWidget.childIntercepts("Tab"); sequence: "Tab"; onActivated: floatingWidget.cycleTab(1) }
            Shortcut {
                enabled: floatingWidget.isSidebarVisible && !floatingWidget.hasInputFocus && !floatingWidget.childIntercepts("Backtab")
                sequence: "Backtab"
                onActivated: floatingWidget.cycleTab(-1)
                onActivatedAmbiguously: floatingWidget.cycleTab(-1)
            }
            Shortcut { enabled: floatingWidget.isSidebarVisible && !floatingWidget.hasInputFocus && !floatingWidget.childIntercepts("Return"); sequence: "Return"; onActivated: { floatingWidget.isExpanded = !floatingWidget.isExpanded; floatingWidget.kickTimer(); } }
            Shortcut { enabled: floatingWidget.isSidebarVisible && !floatingWidget.hasInputFocus && !floatingWidget.childIntercepts("Enter"); sequence: "Enter"; onActivated: { floatingWidget.isExpanded = !floatingWidget.isExpanded; floatingWidget.kickTimer(); } }

            Shortcut {
                enabled: floatingWidget.isSidebarVisible && !floatingWidget.hasInputFocus && (floatingWidget.activeEdge === "bottom" || floatingWidget.activeEdge === "top") && !floatingWidget.childIntercepts("Left")
                sequence: "Left"
                onActivated: {
                    let step = floatingWidget.activeEdge === "top" ? 1 : -1;
                    floatingWidget.activeIndex = Math.max(0, Math.min(floatingWidget.tabCount - 1, floatingWidget.activeIndex + step));
                    floatingWidget.kickTimer();
                }
            }
            Shortcut {
                enabled: floatingWidget.isSidebarVisible && !floatingWidget.hasInputFocus && (floatingWidget.activeEdge === "bottom" || floatingWidget.activeEdge === "top") && !floatingWidget.childIntercepts("Right")
                sequence: "Right"
                onActivated: {
                    let step = floatingWidget.activeEdge === "top" ? -1 : 1;
                    floatingWidget.activeIndex = Math.max(0, Math.min(floatingWidget.tabCount - 1, floatingWidget.activeIndex + step));
                    floatingWidget.kickTimer();
                }
            }
            Shortcut {
                enabled: floatingWidget.isSidebarVisible && !floatingWidget.hasInputFocus && (floatingWidget.activeEdge === "left" || floatingWidget.activeEdge === "right") && !floatingWidget.childIntercepts("Up")
                sequence: "Up"
                onActivated: {
                    let step = floatingWidget.activeEdge === "right" ? 1 : -1;
                    floatingWidget.activeIndex = Math.max(0, Math.min(floatingWidget.tabCount - 1, floatingWidget.activeIndex + step));
                    floatingWidget.kickTimer();
                }
            }
            Shortcut {
                enabled: floatingWidget.isSidebarVisible && !floatingWidget.hasInputFocus && (floatingWidget.activeEdge === "left" || floatingWidget.activeEdge === "right") && !floatingWidget.childIntercepts("Down")
                sequence: "Down"
                onActivated: {
                    let step = floatingWidget.activeEdge === "right" ? -1 : 1;
                    floatingWidget.activeIndex = Math.max(0, Math.min(floatingWidget.tabCount - 1, floatingWidget.activeIndex + step));
                    floatingWidget.kickTimer();
                }
            }

            Shortcut {
                enabled: floatingWidget.isSidebarVisible && !floatingWidget.childIntercepts("Escape")
                sequence: "Escape"
                onActivated: {
                    let mod = floatingWidget.isExpanded ? floatingWidget.activeModuleItem() : null;
                    if (mod && typeof mod.handleEscape === "function" && mod.handleEscape()) {
                        return;
                    }
                    if (floatingWidget.hasInputFocus) {
                        floatingWidget.unfocusAllInputs();
                        return;
                    }
                    if (floatingWidget.heldOpen) {
                        floatingWidget.closePanel();
                        return;
                    }
                    if (floatingWidget.isExpanded) {
                        floatingWidget.isExpanded = false;
                        floatingWidget.kickTimer();
                    } else if (!floatingWidget.isPinned) {
                        floatingWidget.isSidebarVisible = false;
                        floatingWidget.isPeekVisible = true;
                        peekHideTimer.restart();
                    }
                }
            }

            function unfocusAllInputs() {
                if (typeof moduleRepeater !== "undefined") {
                    for (let i = 0; i < moduleRepeater.count; i++) {
                        let ldr = moduleRepeater.itemAt(i);
                        if (ldr && ldr.item && typeof ldr.item.unfocusInputs === "function") {
                            ldr.item.unfocusInputs();
                        }
                    }
                }
                if (isExpanded) {
                    focusTracker.forceActiveFocus();
                }
            }

            property real baseScale: Scaler.baseScale
            function s(val) {
                let res = Scaler.s(val);
                return isNaN(res) ? val : res;
            }

            property int activeIndex: 0
            onActiveIndexChanged: {
                unfocusAllInputs();
            }
            property bool isExpanded: false
            onIsExpandedChanged: {
                if (isExpanded) {
                    grabKeyboardFocus();
                    Qt.callLater(grabKeyboardFocus);
                } else if (pendingMode !== "sidebar") {
                    heldOpen = false;
                }
            }

            property var currentLayoutTemplate: [{x: 0, y: 0, w: 1, h: 1}]

            function evaluateDrag(gpStartX, gpStartY, gpMouseX, gpMouseY) {
                let delta = 0;
                if (activeEdge === "left") delta = gpMouseX - gpStartX;
                else if (activeEdge === "right") delta = gpStartX - gpMouseX;
                else if (activeEdge === "bottom") delta = gpStartY - gpMouseY;
                else if (activeEdge === "top") delta = gpMouseY - gpStartY;

                if (delta > s(30) && !isExpanded) {
                    isExpanded = true;
                } else if (delta < -s(30) && (isExpanded || isSidebarVisible)) {
                    isExpanded = false;
                    if (!isPinned) {
                        isSidebarVisible = false;
                        isPeekVisible = true;
                        peekHideTimer.restart();
                    }
                }
            }

            property real containerRadius: s(16)
            property real outerCornerRadius: s(24)
            property real edgeBleed: Math.max(2, Math.ceil(s(2)))

            property real h_in: Math.round(s(27))
            property real h_ac: Math.max(Math.round(s(54)), Math.round(activeTabMetrics.width + s(20)))
            property real itemSpacing: s(7)

            property real buttonSize: s(20)
            property real controlAreaHeight: buttonSize * 2 + s(10)

            property real barOffsetY: activeEdge === "left" ? (controlAreaHeight + itemSpacing) : 0

            function getTargetY(idx, activeIdx) {
                let y = 0;
                for (let i = 0; i < idx; i++) {
                    y += (i === activeIdx ? h_ac : h_in) + itemSpacing;
                }
                return y;
            }

            property real baseExpandedWidth: s(340)
            property real baseExpandedExtraLength: s(200)
            property real expandedPadding: s(4)

            property real targetExpandedExtraLength: baseExpandedExtraLength

            property real expandedWidth: baseExpandedWidth
            property real expandedExtraLength: baseExpandedExtraLength

            Behavior on expandedWidth { enabled: !floatingWidget.disableAnim; NumberAnimation { duration: 400; easing.type: Easing.OutQuart } }
            Behavior on expandedExtraLength { enabled: !floatingWidget.disableAnim; NumberAnimation { duration: 400; easing.type: Easing.OutQuart } }

            property real expandProgress: isExpanded ? 1.0 : 0.0
            Behavior on expandProgress {
                enabled: !floatingWidget.disableAnim
                NumberAnimation { duration: 400; easing.type: Easing.OutQuart }
            }

            property real visibleProgress: isSidebarVisible ? 1.0 : 0.0
            Behavior on visibleProgress {
                enabled: !floatingWidget.disableAnim
                NumberAnimation { duration: 380; easing.type: Easing.OutQuart }
            }

            property real currentExtraWidth: (expandedWidth + expandedPadding) * expandProgress
            property real currentExtraLength: expandedExtraLength * expandProgress

            property real totalSidebarWidth: sidebarW + currentExtraWidth

            property var activeMaskAABB: {
                if (!floatingWidget.isSidebarVisible && floatingWidget.visibleProgress <= 0.001) return Qt.rect(0, 0, 0, 0);
                let cw = sidebarContainer.width;
                let ch = sidebarContainer.height;
                let cx = sidebarContainer.x + cw / 2;
                let cy = sidebarContainer.y + ch / 2;

                let innerW = floatingWidget.sidebarW + floatingWidget.currentExtraWidth;
                let innerH = floatingWidget.baseSidebarH + floatingWidget.currentExtraLength;

                let outerR = floatingWidget.outerCornerRadius;
                let buffer = floatingWidget.s(6);

                let relMinX = -cw / 2 - buffer;
                let relMaxX = -cw / 2 + innerW + buffer;
                let relMinY = -innerH / 2 - outerR - buffer;
                let relMaxY = innerH / 2 + outerR + buffer;

                let rot = floatingWidget.targetRotation;
                let aabbX = 0, aabbY = 0, aabbW = 0, aabbH = 0;

                if (rot === 0) {
                    aabbX = cx + relMinX;
                    aabbY = cy + relMinY;
                    aabbW = relMaxX - relMinX;
                    aabbH = relMaxY - relMinY;
                } else if (rot === 180) {
                    aabbX = cx - relMaxX;
                    aabbY = cy - relMaxY;
                    aabbW = relMaxX - relMinX;
                    aabbH = relMaxY - relMinY;
                } else if (rot === -90) {
                    aabbX = cx + relMinY;
                    aabbY = cy - relMaxX;
                    aabbW = relMaxY - relMinY;
                    aabbH = relMaxX - relMinX;
                } else if (rot === 90) {
                    aabbX = cx - relMaxY;
                    aabbY = cy + relMinX;
                    aabbW = relMaxY - relMinY;
                    aabbH = relMaxX - relMinX;
                } else {
                    aabbW = innerW + buffer * 2;
                    aabbH = innerH + outerR * 2 + buffer * 2;
                    aabbX = cx - aabbW / 2;
                    aabbY = cy - aabbH / 2;
                }

                return Qt.rect(aabbX, aabbY, aabbW, aabbH);
            }

            mask: Region {
                Region {
                    x: floatingWidget.topEdgeA_x
                    y: topBound
                    width: floatingWidget.topEdgeA_w
                    height: floatingWidget.topEdgeA_w > 0 ? floatingWidget.edgeHitSize : 0
                }
                Region {
                    x: floatingWidget.topEdgeB_x
                    y: topBound
                    width: floatingWidget.topEdgeB_w
                    height: floatingWidget.topEdgeB_w > 0 ? floatingWidget.edgeHitSize : 0
                }
                Region {
                    x: floatingWidget.bottomEdgeA_x
                    y: bottomBound - floatingWidget.edgeHitSize
                    width: floatingWidget.bottomEdgeA_w
                    height: floatingWidget.bottomEdgeA_w > 0 ? floatingWidget.edgeHitSize : 0
                }
                Region {
                    x: floatingWidget.bottomEdgeB_x
                    y: bottomBound - floatingWidget.edgeHitSize
                    width: floatingWidget.bottomEdgeB_w
                    height: floatingWidget.bottomEdgeB_w > 0 ? floatingWidget.edgeHitSize : 0
                }
                Region {
                    x: leftBound
                    y: floatingWidget.leftEdgeA_y
                    width: floatingWidget.edgeHitSize
                    height: floatingWidget.leftEdgeA_h
                }
                Region {
                    x: leftBound
                    y: floatingWidget.leftEdgeB_y
                    width: floatingWidget.edgeHitSize
                    height: floatingWidget.leftEdgeB_h
                }
                Region {
                    x: rightBound - floatingWidget.edgeHitSize
                    y: floatingWidget.rightEdgeA_y
                    width: floatingWidget.edgeHitSize
                    height: floatingWidget.rightEdgeA_h
                }
                Region {
                    x: rightBound - floatingWidget.edgeHitSize
                    y: floatingWidget.rightEdgeB_y
                    width: floatingWidget.edgeHitSize
                    height: floatingWidget.rightEdgeB_h
                }

                Region {
                    x: floatingWidget.isPeekVisible ? peekBar.x - floatingWidget.s(8) : 0
                    y: floatingWidget.isPeekVisible ? peekBar.y - floatingWidget.s(8) : 0
                    width: floatingWidget.isPeekVisible ? peekBar.width + floatingWidget.s(16) : 0
                    height: floatingWidget.isPeekVisible ? peekBar.height + floatingWidget.s(16) : 0
                }

                Region {
                    x: (floatingWidget.isSidebarVisible || floatingWidget.visibleProgress > 0.001) ? floatingWidget.activeMaskAABB.x : 0
                    y: (floatingWidget.isSidebarVisible || floatingWidget.visibleProgress > 0.001) ? floatingWidget.activeMaskAABB.y : 0
                    width: (floatingWidget.isSidebarVisible || floatingWidget.visibleProgress > 0.001) ? floatingWidget.activeMaskAABB.width : 0
                    height: (floatingWidget.isSidebarVisible || floatingWidget.visibleProgress > 0.001) ? floatingWidget.activeMaskAABB.height : 0
                }
            }

            function safeClampX(pos, margin) {
                let minCenter = leftBound + margin;
                let maxCenter = rightBound - margin;
                if (minCenter <= maxCenter) {
                    return Math.max(minCenter, Math.min(maxCenter, pos));
                } else {
                    return (leftBound + rightBound) / 2;
                }
            }

            function safeClampY(pos, margin) {
                let minCenter = topBound + margin;
                let maxCenter = bottomBound - margin;
                if (minCenter <= maxCenter) {
                    return Math.max(minCenter, Math.min(maxCenter, pos));
                } else {
                    return (topBound + bottomBound) / 2;
                }
            }

            property real targetEdgeMargin: {
                let length = baseSidebarH;
                if (isExpanded) {
                    length += targetExpandedExtraLength;
                }
                return (length / 2) + outerCornerRadius + s(5);
            }

            property real clampedCenterX: safeClampX(currentPos, targetEdgeMargin)
            property real clampedCenterY: safeClampY(currentPos, targetEdgeMargin)

            property string pendingEdge: ""
            property real pendingPos: 0
            property bool pendingWasExpanded: false
            property string pendingMode: ""

            Timer {
                id: edgeTransitionTimer
                interval: 350
                onTriggered: {
                    floatingWidget.disableAnim = true;
                    floatingWidget.activeEdge = floatingWidget.pendingEdge;
                    floatingWidget.currentPos = floatingWidget.pendingPos;
                    teleportTimer.restart();
                }
            }

            Timer {
                id: teleportTimer
                interval: 32
                onTriggered: {
                    floatingWidget.disableAnim = false;
                    if (floatingWidget.pendingMode === "sidebar") {
                        floatingWidget.isSidebarVisible = true;
                        floatingWidget.isExpanded = floatingWidget.pendingWasExpanded;
                        floatingWidget.isPeekVisible = false;
                        hideTimer.restart();
                        floatingWidget.grabKeyboardFocus();
                        Qt.callLater(floatingWidget.grabKeyboardFocus);
                    } else if (floatingWidget.pendingMode === "peek") {
                        floatingWidget.isPeekVisible = true;
                        floatingWidget.isSidebarVisible = false;
                        floatingWidget.isExpanded = false;
                    }
                    floatingWidget.pendingMode = "";
                }
            }

            property bool isSidebarVisible: false
            property bool isPeekVisible: false
            property bool disableAnim: true

            property string activeEdge: barPosition === "left" ? "right" : "left"
            property real currentPos: (activeEdge === "left" || activeEdge === "right") ? (floatingWidget.screenHeight / 2) : (floatingWidget.screenWidth / 2)

            property real baseSidebarH: {
                let count = floatingWidget.tabCount;
                let activeTabH = count > 0 ? floatingWidget.h_ac : 0;
                let inactiveTabsH = Math.max(0, count - 1) * floatingWidget.h_in;
                let tabsSpacing = Math.max(0, count - 1) * floatingWidget.itemSpacing;

                let controlSpacing = count > 0 ? floatingWidget.itemSpacing : 0;
                let margins = floatingWidget.s(12);

                return floatingWidget.controlAreaHeight + controlSpacing + activeTabH + inactiveTabsH + tabsSpacing + margins;
            }

            property real sidebarW: Math.round(s(35))

            property real sidebarTargetX: {
                if (activeEdge === "left") {
                    let hiddenX = leftBound - sidebarW - s(20);
                    let shownX = Math.round(leftBound);
                    return hiddenX + (shownX - hiddenX) * visibleProgress;
                }
                if (activeEdge === "right") {
                    let hiddenX = rightBound + s(20);
                    let shownX = Math.round(rightBound - sidebarW);
                    return hiddenX + (shownX - hiddenX) * visibleProgress;
                }
                if (activeEdge === "bottom" || activeEdge === "top") return Math.round(clampedCenterX - sidebarW / 2);
                return 0;
            }

            property real sidebarTargetY: {
                if (activeEdge === "left" || activeEdge === "right") return Math.round(clampedCenterY - baseSidebarH / 2);
                if (activeEdge === "bottom") {
                    let hiddenY = bottomBound + s(10) - baseSidebarH / 2 + sidebarW / 2;
                    let shownY = Math.round(bottomBound - sidebarW / 2 - baseSidebarH / 2);
                    return hiddenY + (shownY - hiddenY) * visibleProgress;
                }
                if (activeEdge === "top") {
                    let hiddenY = topBound - baseSidebarH - s(20);
                    let shownY = Math.round(topBound + sidebarW / 2 - baseSidebarH / 2);
                    return hiddenY + (shownY - hiddenY) * visibleProgress;
                }
                return 0;
            }

            property real targetRotation: {
                if (activeEdge === "left") return 0;
                if (activeEdge === "right") return 180;
                if (activeEdge === "bottom") return -90;
                if (activeEdge === "top") return 90;
                return 0;
            }

            function showPeek(edge, pos) {
                SysData.prewarm();
                if (isPinned || isSidebarVisible || pendingMode === "sidebar" || edge === barPosition) return;

                if (activeEdge !== edge) {
                    if (isPeekVisible || edgeTransitionTimer.running) {
                        pendingEdge = edge;
                        pendingPos = pos;
                        pendingMode = "peek";

                        if (!edgeTransitionTimer.running) {
                            isPeekVisible = false;
                            edgeTransitionTimer.restart();
                        }
                    } else {
                        disableAnim = true;
                        activeEdge = edge;
                        currentPos = pos;
                        pendingMode = "peek";
                        teleportTimer.restart();
                    }
                    return;
                } else {
                    if (edgeTransitionTimer.running) {
                        edgeTransitionTimer.stop();
                        pendingMode = "";
                    }
                }

                currentPos = pos;
                isPeekVisible = true;
                peekHideTimer.stop();
            }

            function showSidebar(edge, pos, expand) {
                SysData.prewarm();
                if (isPinned || edge === barPosition) return;
                let shouldExpand = (typeof expand === "boolean") ? expand : isExpanded;

                if (activeEdge !== edge) {
                    if (isSidebarVisible || isExpanded || edgeTransitionTimer.running) {
                        pendingEdge = edge;
                        pendingPos = pos;
                        pendingMode = "sidebar";

                        if (!edgeTransitionTimer.running) {
                            pendingWasExpanded = shouldExpand;
                            isExpanded = false;
                            isSidebarVisible = false;
                            isPeekVisible = false;
                            edgeTransitionTimer.restart();
                        }
                    } else {
                        disableAnim = true;
                        activeEdge = edge;
                        currentPos = pos;
                        pendingMode = "sidebar";
                        pendingWasExpanded = shouldExpand;
                        teleportTimer.restart();
                    }
                    return;
                } else {
                    if (edgeTransitionTimer.running) {
                        edgeTransitionTimer.stop();
                        if (pendingMode === "sidebar") {
                            isExpanded = pendingWasExpanded;
                        }
                        pendingMode = "";
                    }
                }

                currentPos = pos;
                isSidebarVisible = true;
                if (typeof expand === "boolean") {
                    isExpanded = expand;
                }
                isPeekVisible = false;
                hideTimer.restart();
                floatingWidget.grabKeyboardFocus();
                Qt.callLater(floatingWidget.grabKeyboardFocus);
            }

            Timer {
                id: peekHideTimer
                interval: 50
                onTriggered: {
                    if (typeof peekMouse !== "undefined" && peekMouse.pressed) {
                        peekHideTimer.restart();
                        return;
                    }
                    if (!peekMouse.containsMouse && !floatingWidget.isAnyEdgeHovered) {
                        floatingWidget.isPeekVisible = false;
                    }
                }
            }

            Timer {
                id: hideTimer
                interval: floatingWidget.useGraceTimer ? 3000 : 800
                onTriggered: {
                    if (floatingWidget.isPinned || floatingWidget.hasInputFocus || floatingWidget.heldOpen) return;

                    if ((typeof sidebarDragArea !== "undefined" && sidebarDragArea.pressed) ||
                        (typeof peekMouse !== "undefined" && peekMouse.pressed) ||
                        (typeof gridMouseArea !== "undefined" && gridMouseArea.pressed)) {
                        hideTimer.restart();
                        return;
                    }

                    floatingWidget.isExpanded = false;
                    floatingWidget.isSidebarVisible = false;
                    floatingWidget.useGraceTimer = false;
                }
            }

            Timer {
                id: peekShowTimer
                interval: 300
                property string pendingShowEdge: ""
                property real pendingShowPos: 0
                onTriggered: {
                    if (floatingWidget.isSidebarVisible || floatingWidget.pendingMode === "sidebar") {
                        floatingWidget.showSidebar(pendingShowEdge, pendingShowPos);
                    } else {
                        floatingWidget.showPeek(pendingShowEdge, pendingShowPos);
                    }
                }
            }

            Item {
                id: mainHitArea
                anchors.fill: parent

                MouseArea {
                    id: topEdgeA
                    x: floatingWidget.topEdgeA_x
                    y: topBound
                    width: floatingWidget.topEdgeA_w
                    height: floatingWidget.edgeHitSize
                    hoverEnabled: true
                    enabled: width > 0
                    onEntered: floatingWidget.handleEdgeEntered("top", mouseX + x)
                    onPositionChanged: mouse => floatingWidget.handleEdgePositionChanged("top", mouse.x + x)
                    onExited: floatingWidget.handleEdgeExited()
                }

                MouseArea {
                    id: topEdgeB
                    x: floatingWidget.topEdgeB_x
                    y: topBound
                    width: floatingWidget.topEdgeB_w
                    height: floatingWidget.edgeHitSize
                    hoverEnabled: true
                    enabled: width > 0
                    onEntered: floatingWidget.handleEdgeEntered("top", mouseX + x)
                    onPositionChanged: mouse => floatingWidget.handleEdgePositionChanged("top", mouse.x + x)
                    onExited: floatingWidget.handleEdgeExited()
                }

                MouseArea {
                    id: bottomEdgeA
                    x: floatingWidget.bottomEdgeA_x
                    y: bottomBound - floatingWidget.edgeHitSize
                    width: floatingWidget.bottomEdgeA_w
                    height: floatingWidget.edgeHitSize
                    hoverEnabled: true
                    enabled: width > 0
                    onEntered: floatingWidget.handleEdgeEntered("bottom", mouseX + x)
                    onPositionChanged: mouse => floatingWidget.handleEdgePositionChanged("bottom", mouse.x + x)
                    onExited: floatingWidget.handleEdgeExited()
                }

                MouseArea {
                    id: bottomEdgeB
                    x: floatingWidget.bottomEdgeB_x
                    y: bottomBound - floatingWidget.edgeHitSize
                    width: floatingWidget.bottomEdgeB_w
                    height: floatingWidget.edgeHitSize
                    hoverEnabled: true
                    enabled: width > 0
                    onEntered: floatingWidget.handleEdgeEntered("bottom", mouseX + x)
                    onPositionChanged: mouse => floatingWidget.handleEdgePositionChanged("bottom", mouse.x + x)
                    onExited: floatingWidget.handleEdgeExited()
                }

                MouseArea {
                    id: leftEdgeA
                    x: leftBound
                    y: floatingWidget.leftEdgeA_y
                    width: floatingWidget.edgeHitSize
                    height: floatingWidget.leftEdgeA_h
                    hoverEnabled: true
                    enabled: height > 0
                    onEntered: floatingWidget.handleEdgeEntered("left", mouseY + y)
                    onPositionChanged: mouse => floatingWidget.handleEdgePositionChanged("left", mouse.y + y)
                    onExited: floatingWidget.handleEdgeExited()
                }

                MouseArea {
                    id: leftEdgeB
                    x: leftBound
                    y: floatingWidget.leftEdgeB_y
                    width: floatingWidget.edgeHitSize
                    height: floatingWidget.leftEdgeB_h
                    hoverEnabled: true
                    enabled: height > 0
                    onEntered: floatingWidget.handleEdgeEntered("left", mouseY + y)
                    onPositionChanged: mouse => floatingWidget.handleEdgePositionChanged("left", mouse.y + y)
                    onExited: floatingWidget.handleEdgeExited()
                }

                MouseArea {
                    id: rightEdgeA
                    x: rightBound - floatingWidget.edgeHitSize
                    y: floatingWidget.rightEdgeA_y
                    width: floatingWidget.edgeHitSize
                    height: floatingWidget.rightEdgeA_h
                    hoverEnabled: true
                    enabled: height > 0
                    onEntered: floatingWidget.handleEdgeEntered("right", mouseY + y)
                    onPositionChanged: mouse => floatingWidget.handleEdgePositionChanged("right", mouse.y + y)
                    onExited: floatingWidget.handleEdgeExited()
                }

                MouseArea {
                    id: rightEdgeB
                    x: rightBound - floatingWidget.edgeHitSize
                    y: floatingWidget.rightEdgeB_y
                    width: floatingWidget.edgeHitSize
                    height: floatingWidget.rightEdgeB_h
                    hoverEnabled: true
                    enabled: height > 0
                    onEntered: floatingWidget.handleEdgeEntered("right", mouseY + y)
                    onPositionChanged: mouse => floatingWidget.handleEdgePositionChanged("right", mouse.y + y)
                    onExited: floatingWidget.handleEdgeExited()
                }
            }

            property real peekBarLength: Math.max(floatingWidget.s(20), (floatingWidget.baseSidebarH - floatingWidget.s(20)) * 0.75)

            Rectangle {
                id: peekBar
                width: (floatingWidget.activeEdge === "bottom" || floatingWidget.activeEdge === "top") ? peekBarLength : floatingWidget.s(11)
                height: (floatingWidget.activeEdge === "bottom" || floatingWidget.activeEdge === "top") ? floatingWidget.s(11) : peekBarLength
                radius: Math.min(floatingWidget.containerRadius, Math.min(width, height) / 2)

                color: Qt.alpha(Festive.decorations ? Qt.tint(ThemeBackend.base, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.14)) : ThemeBackend.base, ThemeBackend.elementOpacity)

                WallpaperBlur {
                    z: -1
                    anchors.fill: parent
                    radius: parent.radius
                }

                opacity: 1.0
                scale: floatingWidget.isPeekVisible ? 1.0 : 0.6

                Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }

                property real visualDragOffset: {
                    if (!peekMouse.pressed) return 0;
                    return Math.max(-floatingWidget.s(15), Math.min(peekMouse.currentDragDelta, floatingWidget.s(15)));
                }

                x: {
                    let offscreen = 0, visibleX = 0;
                    if (floatingWidget.activeEdge === "left") {
                        offscreen = leftBound - width - floatingWidget.s(10);
                        visibleX = leftBound + floatingWidget.s(4);
                        return (floatingWidget.isPeekVisible ? visibleX : offscreen) + visualDragOffset;
                    }
                    if (floatingWidget.activeEdge === "right") {
                        offscreen = rightBound + floatingWidget.s(10);
                        visibleX = rightBound - width - floatingWidget.s(4);
                        return (floatingWidget.isPeekVisible ? visibleX : offscreen) - visualDragOffset;
                    }
                    if (floatingWidget.activeEdge === "bottom" || floatingWidget.activeEdge === "top") return clampedCenterX - width / 2;
                    return 0;
                }

                y: {
                    let offscreen = 0, visibleY = 0;
                    if (floatingWidget.activeEdge === "bottom") {
                        offscreen = bottomBound + floatingWidget.s(10);
                        visibleY = bottomBound - height - floatingWidget.s(4);
                        return (floatingWidget.isPeekVisible ? visibleY : offscreen) - visualDragOffset;
                    }
                    if (floatingWidget.activeEdge === "top") {
                        offscreen = topBound - height - floatingWidget.s(10);
                        visibleY = topBound + floatingWidget.s(4);
                        return (floatingWidget.isPeekVisible ? visibleY : offscreen) + visualDragOffset;
                    }
                    if (floatingWidget.activeEdge === "left" || floatingWidget.activeEdge === "right") return clampedCenterY - height / 2;
                    return 0;
                }

                Behavior on x { enabled: !floatingWidget.disableAnim && !peekMouse.pressed && floatingWidget.isPeekVisible; NumberAnimation { duration: 400; easing.type: Easing.OutExpo } }
                Behavior on y { enabled: !floatingWidget.disableAnim && !peekMouse.pressed && floatingWidget.isPeekVisible; NumberAnimation { duration: 400; easing.type: Easing.OutExpo } }

                Rectangle {
                    id: peekHandle
                    anchors.centerIn: parent
                    width: (floatingWidget.activeEdge === "bottom" || floatingWidget.activeEdge === "top") ? floatingWidget.s(20) : floatingWidget.s(3.5)
                    height: (floatingWidget.activeEdge === "bottom" || floatingWidget.activeEdge === "top") ? floatingWidget.s(3.5) : floatingWidget.s(20)
                    radius: Math.min(ThemeBackend.borderRadius, Math.min(width, height) / 2)
                    color: ThemeBackend.liquidGlass ? Qt.alpha(ThemeBackend.text, 0.85) : Qt.darker(ThemeBackend.mauve, 1.8)
                    opacity: Festive.decorations ? 0.0 : 1.0
                }

                Loader {
                    id: peekDecorLoader
                    anchors.fill: parent
                    z: 2
                    active: Festive.decorations
                    sourceComponent: Component {
                        FloatingPeekChristmasDecor {
                            u: floatingWidget.s(1)
                            horizontal: floatingWidget.activeEdge === "bottom" || floatingWidget.activeEdge === "top"
                            running: floatingWidget.peekChristmasRunning
                            handleWidth: peekHandle.width
                            handleHeight: peekHandle.height
                            handleRadius: peekHandle.radius
                        }
                    }
                }

                MouseArea {
                    id: peekMouse
                    anchors.fill: parent
                    anchors.margins: -floatingWidget.s(15)
                    hoverEnabled: true
                    enabled: floatingWidget.isPeekVisible || pressed

                    property real startGlobalX: 0
                    property real startGlobalY: 0
                    property real currentDragDelta: 0

                    onEntered: { floatingWidget.isPeekVisible = true; peekHideTimer.stop(); }
                    onExited: { if (!pressed) peekHideTimer.restart(); }

                    onPressed: mouse => {
                        let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
                        startGlobalX = gp.x;
                        startGlobalY = gp.y;
                        currentDragDelta = 0;
                        floatingWidget.useGraceTimer = true;
                    }

                    onPositionChanged: mouse => {
                        if (!pressed) return;

                        let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
                        let delta = 0;

                        if (floatingWidget.activeEdge === "left") delta = gp.x - startGlobalX;
                        else if (floatingWidget.activeEdge === "right") delta = startGlobalX - gp.x;
                        else if (floatingWidget.activeEdge === "bottom") delta = startGlobalY - gp.y;
                        else if (floatingWidget.activeEdge === "top") delta = gp.y - startGlobalY;

                        currentDragDelta = delta;

                        if (delta > floatingWidget.s(15) && !floatingWidget.isExpanded) {
                            floatingWidget.showSidebar(floatingWidget.activeEdge, floatingWidget.currentPos);
                            floatingWidget.isExpanded = true;
                        } else if (delta < -floatingWidget.s(10) && floatingWidget.isPeekVisible) {
                            floatingWidget.isPeekVisible = false;
                        }
                    }

                    onReleased: {
                        currentDragDelta = 0;
                        peekHideTimer.restart();
                    }

                    onClicked: floatingWidget.showSidebar(floatingWidget.activeEdge, floatingWidget.currentPos)
                }
            }

            AttachedSurface {
                id: sidebarSurface
                kind: "quickactions"
                visible: sidebarContainer.visible && sidebarContainer.width > 0
                filletRadius: floatingWidget.outerCornerRadius > 0.5 ? floatingWidget.outerCornerRadius : 0
                edges: [floatingWidget.activeEdge]

                readonly property real cardW: floatingWidget.sidebarW + floatingWidget.currentExtraWidth + floatingWidget.edgeBleed
                readonly property real cardH: floatingWidget.baseSidebarH + floatingWidget.currentExtraLength
                readonly property real cardRelX: -sidebarContainer.width / 2 - floatingWidget.edgeBleed
                readonly property real cardRelY: -cardH / 2
                readonly property real cx: sidebarContainer.x + sidebarContainer.width / 2
                readonly property real cy: sidebarContainer.y + sidebarContainer.height / 2
                readonly property real cr: floatingWidget.containerRadius

                rects: {
                    const rot = floatingWidget.targetRotation;
                    if (rot === 180) return [{ x: cx - cardRelX - cardW, y: cy - cardRelY - cardH, w: cardW, h: cardH, r: [cr, 0, 0, cr] }];
                    if (rot === -90) return [{ x: cx + cardRelY, y: cy - cardRelX - cardW, w: cardH, h: cardW, r: [cr, cr, 0, 0] }];
                    if (rot === 90) return [{ x: cx - cardRelY - cardH, y: cy + cardRelX, w: cardH, h: cardW, r: [0, 0, cr, cr] }];
                    return [{ x: cx + cardRelX, y: cy + cardRelY, w: cardW, h: cardH, r: [0, cr, cr, 0] }];
                }
            }

            Item {
                id: sidebarContainer

                property Item glassBackdropItem: sidebarSurface.backdrop

                width: floatingWidget.sidebarW
                height: floatingWidget.baseSidebarH

                visible: floatingWidget.isSidebarVisible || floatingWidget.visibleProgress > 0.001

                transformOrigin: Item.Center
                rotation: floatingWidget.targetRotation
                Behavior on rotation { enabled: !floatingWidget.disableAnim && floatingWidget.isSidebarVisible; NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }

                x: floatingWidget.sidebarTargetX
                y: floatingWidget.sidebarTargetY

                Behavior on x {
                    enabled: !floatingWidget.disableAnim && floatingWidget.isSidebarVisible && (floatingWidget.activeEdge === "bottom" || floatingWidget.activeEdge === "top")
                    NumberAnimation { duration: 400; easing.type: Easing.OutExpo }
                }

                Behavior on y {
                    enabled: !floatingWidget.disableAnim && floatingWidget.isSidebarVisible && (floatingWidget.activeEdge === "left" || floatingWidget.activeEdge === "right")
                    NumberAnimation { duration: 400; easing.type: Easing.OutExpo }
                }

                Item {
                    id: morphOrigin
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter

                    width: floatingWidget.sidebarW + floatingWidget.currentExtraWidth
                    height: floatingWidget.baseSidebarH + floatingWidget.currentExtraLength

                    HoverHandler {
                        id: mainHoverTracker
                        onHoveredChanged: {
                            if (hovered) {
                                floatingWidget.useGraceTimer = false;
                                hideTimer.stop();
                            } else {
                                floatingWidget.heldOpen = false;
                                floatingWidget.kickTimer();
                            }
                        }
                    }

                    Rectangle {
                        id: morphingBackground
                        x: -floatingWidget.edgeBleed
                        y: 0
                        width: parent.width + floatingWidget.edgeBleed
                        height: parent.height
                        radius: floatingWidget.containerRadius
                        topLeftRadius: 0
                        bottomLeftRadius: 0
                        topRightRadius: floatingWidget.containerRadius
                        bottomRightRadius: floatingWidget.containerRadius
                        color: "transparent"

                        MouseArea {
                            id: sidebarDragArea
                            anchors.fill: parent
                            anchors.margins: floatingWidget.isExpanded ? -floatingWidget.s(20) : -floatingWidget.s(4)
                            hoverEnabled: true
                            enabled: floatingWidget.isSidebarVisible

                            property real startGlobalX: 0
                            property real startGlobalY: 0

                            onEntered: hideTimer.stop()
                            onExited: { if (!pressed && !gridMouseArea.containsMouse) floatingWidget.kickTimer(); }
                            onPressed: mouse => {
                                let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
                                startGlobalX = gp.x;
                                startGlobalY = gp.y;
                                floatingWidget.useGraceTimer = true;
                            }
                            onPositionChanged: mouse => {
                                if (!pressed) return;
                                let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
                                floatingWidget.evaluateDrag(startGlobalX, startGlobalY, gp.x, gp.y);
                            }
                            onReleased: { if (!containsMouse) floatingWidget.kickTimer(); }
                        }

                        MouseArea {
                            id: sidebarWheelArea
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.leftMargin: floatingWidget.edgeBleed
                            width: floatingWidget.sidebarW
                            acceptedButtons: Qt.NoButton
                            enabled: floatingWidget.isSidebarVisible

                            onWheel: wheel => {
                                let step = 0;
                                if (wheel.angleDelta.y > 0) step = (floatingWidget.activeEdge === "right" || floatingWidget.activeEdge === "top") ? 1 : -1;
                                else if (wheel.angleDelta.y < 0) step = (floatingWidget.activeEdge === "right" || floatingWidget.activeEdge === "top") ? -1 : 1;

                                if (step !== 0) {
                                    floatingWidget.activeIndex = Math.max(0, Math.min(floatingWidget.tabCount - 1, floatingWidget.activeIndex + step));
                                }
                            }
                        }
                    }

                    Item {
                        id: christmasUnderHolder
                        anchors.centerIn: parent
                        width: (floatingWidget.activeEdge === "bottom" || floatingWidget.activeEdge === "top") ? parent.height : parent.width
                        height: (floatingWidget.activeEdge === "bottom" || floatingWidget.activeEdge === "top") ? parent.width : parent.height
                        rotation: floatingWidget.activeEdge === "right" ? 180 : (floatingWidget.activeEdge === "bottom" ? 90 : (floatingWidget.activeEdge === "top" ? -90 : 0))
                        enabled: false

                        Loader {
                            id: christmasUnderLoader
                            anchors.fill: parent
                            active: Festive.decorations
                            sourceComponent: Component {
                                FloatingChristmasUnder {
                                    host: floatingWidget
                                }
                            }
                        }
                    }

                    Item {
                        id: expandedContainer
                        x: floatingWidget.sidebarW
                        y: 0
                        height: parent.height
                        width: floatingWidget.currentExtraWidth
                        opacity: floatingWidget.expandProgress
                        clip: true

                        component EmptyBlock : Rectangle {
                            radius: Math.min(floatingWidget.s(10), Math.min(width, height) / 2)
                            color: blockGlass.active
                                ? "transparent"
                                : (Festive.decorations
                                    ? Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.08)
                                    : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.05))
                            clip: true

                            GlassFill {
                                id: blockGlass
                                anchors.fill: parent
                                radius: parent.radius
                                tintColor: Festive.decorations
                                    ? Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.12))
                                    : ThemeBackend.surface0
                                tintAmount: 0.25
                            }
                        }

                        Item {
                            anchors.fill: parent
                            anchors.topMargin: floatingWidget.s(4)
                            anchors.bottomMargin: floatingWidget.s(4)
                            anchors.leftMargin: floatingWidget.s(4)
                            anchors.rightMargin: floatingWidget.s(4)
                            visible: floatingWidget.expandProgress > 0.01

                            Item {
                                anchors.centerIn: parent
                                width: (floatingWidget.activeEdge === "bottom" || floatingWidget.activeEdge === "top") ? parent.height : parent.width
                                height: (floatingWidget.activeEdge === "bottom" || floatingWidget.activeEdge === "top") ? parent.width : parent.height
                                rotation: floatingWidget.activeEdge === "right" ? 180 : (floatingWidget.activeEdge === "bottom" ? 90 : (floatingWidget.activeEdge === "top" ? -90 : 0))

                                property real sp: floatingWidget.s(6)
                                property real cw: Math.max(0, width)
                                property real ch: Math.max(0, height)

                                Repeater {
                                    model: floatingWidget.currentLayoutTemplate
                                    delegate: EmptyBlock {
                                        x: (modelData.x * parent.cw) + (modelData.x > 0 ? parent.sp / 2 : 0)
                                        y: (modelData.y * parent.ch) + (modelData.y > 0 ? parent.sp / 2 : 0)
                                        width: (modelData.w * parent.cw) - ((modelData.x > 0 ? parent.sp / 2 : 0) + ((modelData.x + modelData.w) < 0.99 ? parent.sp / 2 : 0))
                                        height: (modelData.h * parent.ch) - ((modelData.y > 0 ? parent.sp / 2 : 0) + ((modelData.y + modelData.h) < 0.99 ? parent.sp / 2 : 0))
                                    }
                                }
                            }
                        }

                        Repeater {
                            id: moduleRepeater
                            model: floatingWidget.tabModules

                            delegate: Loader {
                                id: contentLoader
                                z: 10
                                anchors.centerIn: parent
                                width: (isSideways ? parent.height : parent.width) - floatingWidget.s(8)
                                height: (isSideways ? parent.width : parent.height) - floatingWidget.s(8)
                                rotation: isPluginTab ? -floatingWidget.targetRotation : 0

                                readonly property bool isEager: Boolean(modelData.eager)
                                readonly property bool isPluginTab: modelData.tabId !== undefined
                                readonly property bool isSideways: isPluginTab && (activeEdge === "top" || activeEdge === "bottom")

                                visible: index === floatingWidget.activeIndex && floatingWidget.expandProgress > 0.01
                                active: isEager || floatingWidget.modulesWarm || (isCurrentTarget && floatingWidget.isExpanded)
                                Binding on source { when: !contentLoader.isPluginTab; value: modelData.source }
                                asynchronous: !isEager

                                function loadPluginTab() {
                                    let props = PluginManager.faceProps(modelData.id);
                                    if (!props) return;
                                    props.tabId = modelData.tabId;
                                    setSource(modelData.source, props);
                                }

                                onActiveChanged: {
                                    if (!isPluginTab) return;
                                    if (active) loadPluginTab();
                                    else source = "";
                                }

                                property var scaleFunc: floatingWidget.s
                                property var mochaColors: ThemeBackend
                                property string activeEdge: floatingWidget.activeEdge

                                property bool isCurrentTarget: index === floatingWidget.activeIndex
                                property bool isExpandedState: floatingWidget.isExpanded
                                property real itemWidth: (status === Loader.Ready && item && item.preferredWidth !== undefined) ? item.preferredWidth : floatingWidget.baseExpandedWidth
                                property real itemExt: (status === Loader.Ready && item && item.preferredExtraLength !== undefined) ? item.preferredExtraLength : floatingWidget.baseExpandedExtraLength
                                property real modWidth: isSideways ? floatingWidget.baseSidebarH + itemExt - floatingWidget.expandedPadding : itemWidth
                                property real modExt: isSideways ? Math.max(0, itemWidth + floatingWidget.expandedPadding - floatingWidget.baseSidebarH) : itemExt
                                property real restWidth: floatingWidget.expandProgress < 1 ? modWidth + floatingWidget.expandedPadding - floatingWidget.s(8) : 0
                                property real restLength: floatingWidget.expandProgress < 1 ? floatingWidget.baseSidebarH + modExt - floatingWidget.s(8) : 0

                                property var modLayout: {
                                    if (status === Loader.Ready && item && item.requestedLayoutTemplate !== undefined) {
                                        let req = item.requestedLayoutTemplate;
                                        if (typeof req === "number") {
                                            if (req === 0) return [ {x:0, y:0, w:0.5, h:0.5}, {x:0.5, y:0, w:0.5, h:0.5}, {x:0, y:0.5, w:0.5, h:0.5}, {x:0.5, y:0.5, w:0.5, h:0.5} ];
                                            else return [ {x:0, y:0, w:1, h:1} ];
                                        }
                                        return req;
                                    }
                                    return [ {x:0, y:0, w:1, h:1} ];
                                }

                                function updateSizes() {
                                    if (isCurrentTarget) {
                                        floatingWidget.targetExpandedExtraLength = modExt;
                                        floatingWidget.expandedWidth = modWidth;
                                        floatingWidget.expandedExtraLength = modExt;
                                        floatingWidget.currentLayoutTemplate = modLayout;
                                    }
                                }

                                onLoaded: {
                                    if (isPluginTab && item.active !== undefined) item.active = Qt.binding(() => contentLoader.visible);
                                    updateSizes();
                                }
                                onIsCurrentTargetChanged: updateSizes()
                                onModWidthChanged: updateSizes()
                                onModExtChanged: updateSizes()
                                onModLayoutChanged: updateSizes()
                                Component.onCompleted: {
                                    if (isPluginTab && active) loadPluginTab();
                                    updateSizes();
                                }
                            }
                        }

                        MouseArea {
                            id: gridMouseArea
                            anchors.fill: parent
                            acceptedButtons: Qt.NoButton
                            hoverEnabled: true

                            onEntered: hideTimer.stop()
                            onExited: { if (!sidebarDragArea.containsMouse) floatingWidget.kickTimer(); }
                        }
                    }

                    Item {
                        id: staticContentWrapper
                        x: 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: floatingWidget.sidebarW
                        height: floatingWidget.baseSidebarH

                        Item {
                            anchors.fill: parent
                            anchors.leftMargin: floatingWidget.s(4)
                            anchors.rightMargin: floatingWidget.s(4)
                            anchors.topMargin: floatingWidget.s(6)
                            anchors.bottomMargin: floatingWidget.s(6)

                            Item {
                                id: controlArea
                                width: parent.width
                                height: floatingWidget.controlAreaHeight
                                x: 0
                                y: floatingWidget.activeEdge === "left"
                                    ? 0
                                    : floatingWidget.getTargetY(floatingWidget.tabCount, floatingWidget.activeIndex)

                                Behavior on y {
                                    enabled: !floatingWidget.disableAnim
                                    NumberAnimation { duration: 400; easing.type: Easing.OutExpo }
                                }

                                Item {
                                    id: expandButton
                                    width: floatingWidget.buttonSize
                                    height: floatingWidget.buttonSize
                                    x: (parent.width - width) / 2
                                    y: floatingWidget.activeEdge === "left"
                                        ? floatingWidget.s(4)
                                        : parent.height - height - floatingWidget.s(4)

                                    rotation: floatingWidget.isExpanded ? 180 : 0
                                    Behavior on rotation { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }

                                    Item {
                                        anchors.fill: parent

                                        Loader {
                                            anchors.centerIn: parent
                                            z: -1
                                            active: Festive.decorations
                                            sourceComponent: Component {
                                                FloatingControlGlow {
                                                    readonly property real cu: Math.max(0.5, expandButton.height / 20)
                                                    targetWidth: expandButton.width
                                                    targetHeight: expandButton.height
                                                    padX: 16 * cu
                                                    padY: 16 * cu
                                                    tintColor: Festive.gold
                                                    active: floatingWidget.isExpanded || expandMouse.containsMouse
                                                    running: floatingWidget.christmasRunning
                                                    inactiveOpacity: 0.0
                                                    peakAlpha: 0.36
                                                    midAlpha: 0.14
                                                }
                                            }
                                        }

                                        property color iconColor: Festive.decorations
                                            ? (floatingWidget.isExpanded ? Festive.gold :
                                               (expandMouse.pressed ? Qt.darker(Festive.red, 1.15) :
                                               (expandMouse.containsMouse ? Festive.gold :
                                               Qt.tint(ThemeBackend.base, Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.3)))))
                                            : (floatingWidget.isExpanded ? ThemeBackend.mauve :
                                               (expandMouse.pressed ? Qt.darker(ThemeBackend.mauve, 1.2) :
                                               (expandMouse.containsMouse ? ThemeBackend.mauve :
                                               Qt.tint(ThemeBackend.base, Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.3)))))

                                        property real pivotX: parent.width / 2 - floatingWidget.s(3)

                                        Rectangle {
                                            width: floatingWidget.s(4)
                                            height: floatingWidget.s(4)
                                            radius: width / 2
                                            color: parent.iconColor
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: parent.pivotX - (width / 2)
                                            Behavior on color { ColorAnimation { duration: 250 } }
                                        }

                                        Rectangle {
                                            x: parent.pivotX
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: floatingWidget.s(10)
                                            height: floatingWidget.s(3.5)
                                            radius: height / 2
                                            transformOrigin: Item.Left
                                            rotation: 42
                                            color: parent.iconColor
                                            Behavior on color { ColorAnimation { duration: 250 } }
                                        }

                                        Rectangle {
                                            x: parent.pivotX
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: floatingWidget.s(10)
                                            height: floatingWidget.s(3.5)
                                            radius: height / 2
                                            transformOrigin: Item.Left
                                            rotation: -42
                                            color: parent.iconColor
                                            Behavior on color { ColorAnimation { duration: 250 } }
                                        }
                                    }

                                    MouseArea {
                                        id: expandMouse
                                        anchors.fill: parent
                                        hoverEnabled: true

                                        property real startGlobalX: 0
                                        property real startGlobalY: 0
                                        property bool isDragging: false

                                        onEntered: hideTimer.stop()
                                        onExited: floatingWidget.kickTimer()

                                        onPressed: mouse => {
                                            let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
                                            startGlobalX = gp.x;
                                            startGlobalY = gp.y;
                                            isDragging = false;
                                        }
                                        onPositionChanged: mouse => {
                                            if (!pressed) return;
                                            let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
                                            let deltaX = Math.abs(gp.x - startGlobalX);
                                            let deltaY = Math.abs(gp.y - startGlobalY);
                                            if (deltaX > 5 || deltaY > 5) isDragging = true;
                                            floatingWidget.evaluateDrag(startGlobalX, startGlobalY, gp.x, gp.y);
                                        }
                                        onClicked: {
                                            if (!isDragging) {
                                                floatingWidget.isExpanded = !floatingWidget.isExpanded;
                                                floatingWidget.kickTimer();
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    id: pinButton
                                    width: floatingWidget.buttonSize
                                    height: floatingWidget.buttonSize
                                    radius: width / 2
                                    x: (parent.width - width) / 2
                                    y: floatingWidget.activeEdge === "left"
                                        ? expandButton.y + expandButton.height + floatingWidget.s(6)
                                        : expandButton.y - height - floatingWidget.s(6)

                                    color: Festive.decorations
                                        ? (floatingWidget.isPinned
                                            ? Festive.red
                                            : (pinMouse.pressed
                                                ? Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.4)
                                                : (pinMouse.containsMouse
                                                    ? Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.25)
                                                    : "transparent")))
                                        : (floatingWidget.isPinned
                                            ? ThemeBackend.mauve
                                            : (pinMouse.pressed
                                                ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.4)
                                                : (pinMouse.containsMouse
                                                    ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.25)
                                                    : "transparent")))
                                    border.width: floatingWidget.s(2)
                                    border.color: Festive.decorations
                                        ? (floatingWidget.isPinned
                                            ? Festive.gold
                                            : Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.65))
                                        : (floatingWidget.isPinned
                                            ? ThemeBackend.mauve
                                            : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.2))

                                    Behavior on color { ColorAnimation { duration: 250 } }
                                    Behavior on border.color { ColorAnimation { duration: 250 } }

                                    Loader {
                                        anchors.centerIn: parent
                                        z: -1
                                        active: Festive.decorations
                                        sourceComponent: Component {
                                            FloatingControlGlow {
                                                readonly property real cu: Math.max(0.5, pinButton.height / 20)
                                                targetWidth: pinButton.width
                                                targetHeight: pinButton.height
                                                padX: 18 * cu
                                                padY: 18 * cu
                                                tintColor: floatingWidget.isPinned ? Festive.gold : Festive.green
                                                active: floatingWidget.isPinned || pinMouse.containsMouse
                                                running: floatingWidget.christmasRunning
                                                inactiveOpacity: 0.22
                                                peakAlpha: 0.42
                                                midAlpha: 0.18
                                            }
                                        }
                                    }

                                    Loader {
                                        anchors.fill: parent
                                        z: 2
                                        active: Festive.decorations
                                        sourceComponent: Component {
                                            Item {
                                                anchors.fill: parent
                                                enabled: false
                                                readonly property real cu: Math.max(0.5, pinButton.height / 20)
                                                rotation: floatingWidget.activeEdge === "right" ? 180 : (floatingWidget.activeEdge === "bottom" ? 90 : (floatingWidget.activeEdge === "top" ? -90 : 0))

                                                Rectangle {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    y: -2.2 * parent.cu
                                                    width: 5.5 * parent.cu
                                                    height: 2.8 * parent.cu
                                                    radius: 0.9 * parent.cu
                                                    color: Festive.gold
                                                    border.width: Math.max(0.5, 0.45 * parent.cu)
                                                    border.color: Qt.darker(Festive.gold, 1.5)
                                                }

                                                Rectangle {
                                                    visible: floatingWidget.isPinned
                                                    x: parent.width * 0.26
                                                    y: parent.height * 0.24
                                                    width: 3.2 * parent.cu
                                                    height: width
                                                    radius: width / 2
                                                    color: Festive.snow
                                                    opacity: 0.72
                                                }
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: pinMouse
                                        anchors.fill: parent
                                        hoverEnabled: true

                                        property real startGlobalX: 0
                                        property real startGlobalY: 0
                                        property bool isDragging: false

                                        onEntered: hideTimer.stop()
                                        onExited: floatingWidget.kickTimer()

                                        onPressed: mouse => {
                                            let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
                                            startGlobalX = gp.x;
                                            startGlobalY = gp.y;
                                            isDragging = false;
                                        }
                                        onPositionChanged: mouse => {
                                            if (!pressed) return;
                                            let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
                                            let deltaX = Math.abs(gp.x - startGlobalX);
                                            let deltaY = Math.abs(gp.y - startGlobalY);
                                            if (deltaX > 5 || deltaY > 5) isDragging = true;
                                            floatingWidget.evaluateDrag(startGlobalX, startGlobalY, gp.x, gp.y);
                                        }
                                        onClicked: {
                                            if (!isDragging) {
                                                floatingWidget.isPinned = !floatingWidget.isPinned;
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                id: activeHighlight
                                x: 0
                                width: parent.width
                                z: 0
                                radius: width / 2
                                color: highlightGlass.active ? "transparent" : (Festive.decorations ? Festive.green : ThemeBackend.mauve)

                                Loader {
                                    anchors.centerIn: parent
                                    z: -1
                                    active: Festive.decorations
                                    sourceComponent: Component {
                                        FloatingControlGlow {
                                            readonly property real cu: Math.max(0.5, activeHighlight.width / 27)
                                            targetWidth: activeHighlight.width
                                            targetHeight: activeHighlight.height
                                            padX: 16 * cu
                                            padY: 18 * cu
                                            tintColor: Qt.tint(Festive.green, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.3))
                                            active: true
                                            running: floatingWidget.christmasRunning
                                            peakAlpha: 0.36
                                            midAlpha: 0.16
                                        }
                                    }
                                }

                                GlassFill {
                                    id: highlightGlass
                                    anchors.fill: parent
                                    radius: parent.radius
                                    tintColor: Festive.decorations ? Festive.green : ThemeBackend.mauve
                                    tintAmount: 0.5
                                    shadow: 1
                                    press: 0.3 + 0.7 * activeHighlight.lift
                                }

                                Loader {
                                    anchors.fill: parent
                                    z: 2
                                    active: Festive.decorations
                                    sourceComponent: Component {
                                        FloatingPillChristmasDecor {
                                            u: floatingWidget.s(1)
                                            radius: activeHighlight.radius
                                            running: floatingWidget.christmasRunning
                                        }
                                    }
                                }

                                readonly property bool isMoving: Math.abs(actualTop - targetTop) > 0.5 || Math.abs(actualBottom - targetBottom) > 0.5
                                property real lift: (highlightGlass.active && isMoving) ? 1.0 : 0.0
                                Behavior on lift { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                                scale: 1.0 + 0.14 * lift
                                transformOrigin: Item.Center

                                property int prevIdx: 0
                                property int curIdx: floatingWidget.activeIndex

                                onCurIdxChanged: {
                                    if (curIdx > prevIdx) { bottomAnim.duration = 200; topAnim.duration = 350; }
                                    else if (curIdx < prevIdx) { topAnim.duration = 200; bottomAnim.duration = 350; }
                                    prevIdx = curIdx;
                                }

                                property real targetTop: floatingWidget.barOffsetY + floatingWidget.getTargetY(curIdx, curIdx)
                                property real targetBottom: targetTop + floatingWidget.h_ac

                                property real actualTop: targetTop
                                property real actualBottom: targetBottom

                                Behavior on actualTop { enabled: !floatingWidget.disableAnim; NumberAnimation { id: topAnim; duration: 250; easing.type: Easing.OutExpo } }
                                Behavior on actualBottom { enabled: !floatingWidget.disableAnim; NumberAnimation { id: bottomAnim; duration: 250; easing.type: Easing.OutExpo } }

                                y: actualTop
                                height: actualBottom - actualTop
                            }

                            Repeater {
                                model: floatingWidget.tabCount
                                delegate: Rectangle {
                                    id: barPill
                                    property bool isActive: floatingWidget.activeIndex === index
                                    property bool isHovered: barMouse.containsMouse
                                    property bool isPressed: barMouse.pressed

                                    x: 0
                                    width: parent.width
                                    radius: width / 2
                                    z: 1

                                    y: floatingWidget.barOffsetY + floatingWidget.getTargetY(index, floatingWidget.activeIndex)
                                    Behavior on y { enabled: !floatingWidget.disableAnim; NumberAnimation { duration: 400; easing.type: Easing.OutExpo } }

                                    height: isActive ? floatingWidget.h_ac : width
                                    Behavior on height { enabled: !floatingWidget.disableAnim; NumberAnimation { duration: 400; easing.type: Easing.OutExpo } }

                                    color: isActive
                                        ? "transparent"
                                        : (Festive.decorations
                                            ? (isPressed
                                                ? Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.38)
                                                : (isHovered
                                                    ? Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.24)
                                                    : Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.14)))
                                            : (isPressed
                                                ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.4)
                                                : (isHovered
                                                    ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.25)
                                                    : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.15))))
                                    Behavior on color { ColorAnimation { duration: 250 } }

                                    scale: isActive ? 1.0 : (isPressed ? 0.95 : (isHovered ? 1.05 : 1.0))
                                    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }

                                    Item {
                                        id: tabIconItem
                                        anchors.centerIn: parent
                                        width: parent.width
                                        height: parent.width
                                        visible: !barPill.isActive || opacity > 0.001
                                        opacity: barPill.isActive ? 0.0 : 1.0
                                        Behavior on opacity { enabled: !floatingWidget.disableAnim; NumberAnimation { duration: 250 } }

                                        Text {
                                            anchors.centerIn: parent
                                            font.family: ThemeBackend.iconFont
                                            font.pixelSize: floatingWidget.s(14)
                                            font.bold: true
                                            color: barPill.isHovered ? ThemeBackend.text : ThemeBackend.subtext0
                                            text: floatingWidget.getTabIcon(index)
                                            rotation: floatingWidget.activeEdge === "right" ? 180 : (floatingWidget.activeEdge === "bottom" ? 90 : (floatingWidget.activeEdge === "top" ? -90 : 0))
                                        }
                                    }

                                    Item {
                                        id: tabNameWrapper
                                        anchors.centerIn: parent
                                        width: parent.width
                                        height: parent.height
                                        visible: barPill.isActive || opacity > 0.001
                                        opacity: barPill.isActive ? 1.0 : 0.0
                                        clip: true
                                        Behavior on opacity { enabled: !floatingWidget.disableAnim; NumberAnimation { duration: 250 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: floatingWidget.getTabName(index)
                                            textFormat: Text.PlainText
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: floatingWidget.s(10)
                                            font.weight: Font.Bold
                                            color: highlightGlass.active ? ThemeBackend.text : (Festive.decorations ? Festive.cream : ThemeBackend.crust)
                                            rotation: (floatingWidget.activeEdge === "right" || floatingWidget.activeEdge === "bottom") ? 90 : -90
                                        }
                                    }

                                    MouseArea {
                                        id: barMouse
                                        anchors.fill: parent
                                        hoverEnabled: true

                                        property real startGlobalX: 0
                                        property real startGlobalY: 0
                                        property bool isDragging: false

                                        onEntered: { floatingWidget.hoveredBars++; hideTimer.stop(); }
                                        onExited: { floatingWidget.hoveredBars = Math.max(0, floatingWidget.hoveredBars - 1); floatingWidget.kickTimer(); }

                                        onPressed: mouse => {
                                            let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
                                            startGlobalX = gp.x;
                                            startGlobalY = gp.y;
                                            isDragging = false;
                                        }
                                        onPositionChanged: mouse => {
                                            if (!pressed) return;
                                            let gp = mapToItem(mainHitArea, mouse.x, mouse.y);
                                            let deltaX = Math.abs(gp.x - startGlobalX);
                                            let deltaY = Math.abs(gp.y - startGlobalY);
                                            if (deltaX > 5 || deltaY > 5) isDragging = true;
                                            floatingWidget.evaluateDrag(startGlobalX, startGlobalY, gp.x, gp.y);
                                        }
                                        onClicked: {
                                            if (!isDragging) {
                                                if (!barPill.isActive) floatingWidget.activeIndex = index;
                                                else floatingWidget.isExpanded = !floatingWidget.isExpanded;
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        id: christmasOverHolder
                        z: 25
                        anchors.centerIn: parent
                        width: (floatingWidget.activeEdge === "bottom" || floatingWidget.activeEdge === "top") ? parent.height : parent.width
                        height: (floatingWidget.activeEdge === "bottom" || floatingWidget.activeEdge === "top") ? parent.width : parent.height
                        rotation: floatingWidget.activeEdge === "right" ? 180 : (floatingWidget.activeEdge === "bottom" ? 90 : (floatingWidget.activeEdge === "top" ? -90 : 0))
                        enabled: false

                        Loader {
                            id: christmasOverLoader
                            anchors.fill: parent
                            active: Festive.decorations
                            sourceComponent: Component {
                                FloatingChristmasOver {
                                    host: floatingWidget
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
