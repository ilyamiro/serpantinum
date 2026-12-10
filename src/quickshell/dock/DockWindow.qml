import QtQuick
import Quickshell
import Quickshell.Wayland
import "../"
import "../reusables"

DockWindowApps {
    id: dockWindowRoot

    property alias dragOverlay: dragOverlay
    readonly property var pickerSearchInput: appPickerLoader.item ? appPickerLoader.item.pickerSearchInput : null
    property alias dockHover: dockContainerItem.dockHover
    property alias dockTransform: dockContainerItem.dockTransform
    property bool appPickerClosing: false
    readonly property bool fullScreenSurface: dockWindowRoot.editMode || appPickerLoader.active
    readonly property int stripThickness: Math.max(
        1,
        Math.ceil(Math.max(
            dockContainerItem.fullThickness + dockWindowRoot.barOffset + dockWindowRoot.effectiveMargin + dockWindowRoot.hoverExpansion + dockWindowRoot.s(16),
            dockWindowRoot.autohideHitSize + dockWindowRoot.barOffset + dockWindowRoot.s(8)
        ))
    )

    WlrLayershell.namespace: "qs-dock"
    WlrLayershell.layer: (dockWindowRoot.dockOnTop || dockWindowRoot.editMode) ? WlrLayer.Top : WlrLayer.Bottom
    WlrLayershell.keyboardFocus: dockWindowRoot.editMode
        ? Compositor.interactiveKeyboardFocus
        : WlrKeyboardFocus.None
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    SubscriptionGate {
        target: Compositor
        wanted: true
    }

    SubscriptionGate {
        target: typeof WindowTracker !== "undefined" ? WindowTracker : null
        wanted: true
    }

    Timer {
        id: initTimer
        interval: 50
        repeat: false
        onTriggered: dockWindowRoot.initialized = true
    }

    onActiveIndexChanged: {
        if (typeof DockAppMenuController !== "undefined" && DockAppMenuController.isVisible) {
            DockAppMenuController.hide();
        }
        if (dockWindowRoot.effectiveRunningScope === "workspace") {
            dockWindowRoot._recomputeRunningInfo();
        }
    }

    readonly property bool isEffectivelyExclusive: dockWindowRoot.initialized && dockEnabled && dockExclusive && !effectiveAutohide && !isFullscreenActive && !editMode && (dockAppsModel.count > 0)
    readonly property int dockReservedSpace: Math.round(dockContainerItem.fullThickness + effectiveMargin)

    readonly property real hoverExpansion: Math.round(Math.max(s(24), s(dockElementSize) * (dockHoverScaleMultiplier - 1.0) + s(12)))

    property int dockElementSize: {
        if (overrideBoundsCorrection) return rawElementSize;
        if (enableScrolling) return rawElementSize;
        let countToCheck = editMode ? (dockContainerItem.effectiveItemCount + 1) : dockContainerItem.effectiveItemCount;
        if (countToCheck <= 0) return rawElementSize;
        let avail = (isVertical ? effectiveWindowHeight : effectiveWindowWidth) - s(40) - (sameSideAsBar ? barHeight : 0);
        let spacing = editMode ? s(10) : s(8);
        let pad = s(20);
        let needed = countToCheck * s(rawElementSize) + Math.max(0, countToCheck - 1) * spacing + pad;
        if (needed > avail) {
            let maxElemPx = (avail - pad - Math.max(0, countToCheck - 1) * spacing) / countToCheck;
            let scaleRatio = s(100) / 100.0;
            if (scaleRatio <= 0) scaleRatio = 1.0;
            let adjusted = Math.floor(maxElemPx / scaleRatio);
            return Math.max(20, Math.min(rawElementSize, adjusted));
        }
        return rawElementSize;
    }

    property bool rawDockFloating: rawDockSettings.floating !== undefined ? rawDockSettings.floating : false
    property bool dockFloating: rawDockFloating || (sameSideAsBar && !isBarSolid)
    readonly property bool dockBackground: rawDockSettings.background !== undefined ? Boolean(rawDockSettings.background) : true
    readonly property real dockOpacity: dockBackground ? ThemeBackend.elementOpacity : 0.0
    property real floatingMargin: dockFloating ? s(8) : 0
    Behavior on floatingMargin {
        enabled: dockWindowRoot.initialized && !dockWindowRoot.positionChanging
        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
    }

    property int autohideTimeout: rawDockSettings.autohideTimeout !== undefined ? rawDockSettings.autohideTimeout : 1000
    property real autohideHitSize: s(18)

    property real editMargin: (editMode && !dockFloating) ? s(20) : 0
    Behavior on editMargin {
        enabled: dockWindowRoot.initialized && !dockWindowRoot.positionChanging
        NumberAnimation { duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
    }
    readonly property real effectiveMargin: floatingMargin + editMargin

    property int dragSourceIndex: -1
    property int dropTargetIndex: -1

    readonly property bool isDockMenuOpen: typeof DockAppMenuController !== "undefined" && DockAppMenuController.isVisible && DockAppMenuController.source === "dock" && (!DockAppMenuController.screen || !dockWindowRoot.screen || DockAppMenuController.screen.name === dockWindowRoot.screen.name)

    EdgeAutohideController {
        id: autohideCtrl
        autohide: dockWindowRoot.effectiveAutohide
        timeout: dockWindowRoot.autohideTimeout
        hovered: dockHover.hovered || edgeHover.hovered
        keepOpen: dockWindowRoot.editMode || dockWindowRoot.isDockMenuOpen
        forceHidden: dockWindowRoot.isFullscreenActive
        positionChangeDuration: 300
    }

    readonly property bool positionChanging: autohideCtrl.positionChanging
    readonly property bool isRevealed: autohideCtrl.isRevealed

    onDockPositionChanged: {
        autohideCtrl.triggerPositionChange();
        dockContainerItem.scrollIndex = 0;
        dockContainerItem.hoveredItemIndex = -1;
    }

    visible: dockWindowRoot.initialized && dockEnabled && !isFullscreenActive && (dockAppsModel.count > 0 || editMode)

    property real dockTotalLength: {
        let len = (isVertical ? dockContainerItem.baseHeight : dockContainerItem.baseWidth) + (dockContainerItem.isAttached ? outerCornerRadius * 2 : 0) + s(12);
        return len * 1.2;
    }

    anchors {
        top: dockWindowRoot.fullScreenSurface || dockWindowRoot.isVertical || dockWindowRoot.dockPosition === "top"
        bottom: dockWindowRoot.fullScreenSurface || dockWindowRoot.isVertical || dockWindowRoot.dockPosition === "bottom"
        left: dockWindowRoot.fullScreenSurface || !dockWindowRoot.isVertical || dockWindowRoot.dockPosition === "left"
        right: dockWindowRoot.fullScreenSurface || !dockWindowRoot.isVertical || dockWindowRoot.dockPosition === "right"
    }

    implicitWidth: (!dockWindowRoot.fullScreenSurface && dockWindowRoot.isVertical) ? dockWindowRoot.stripThickness : 0
    implicitHeight: (!dockWindowRoot.fullScreenSurface && !dockWindowRoot.isVertical) ? dockWindowRoot.stripThickness : 0

    function grabPickerFocus() {
        if (pickerSearchInput) {
            pickerSearchInput.forceActiveFocus();
            if (typeof pickerSearchInput.forceInputFocus === "function") {
                pickerSearchInput.forceInputFocus();
            }
        }
    }

    Timer {
        id: pickerFocusTimer
        interval: 50
        repeat: false
        onTriggered: dockWindowRoot.grabPickerFocus()
    }

    Timer {
        id: pickerFocusRetryTimer
        interval: 150
        repeat: false
        onTriggered: dockWindowRoot.grabPickerFocus()
    }

    Timer {
        id: pickerFocusFinalTimer
        interval: 300
        repeat: false
        onTriggered: dockWindowRoot.grabPickerFocus()
    }

    property var allDesktopApps: []

    function loadAllDesktopApps() {
        let list = [];
        if (typeof DesktopEntries !== "undefined" && DesktopEntries.applications && DesktopEntries.applications.values) {
            let entries = DesktopEntries.applications.values;
            for (let i = 0; i < entries.length; i++) {
                let e = entries[i];
                if (e.noDisplay) continue;
                list.push({
                    id: e.id || "",
                    name: e.name || "",
                    comment: e.comment || "",
                    icon: e.icon || ""
                });
            }
        }
        list.sort(function(a, b) {
            return (a.name || "").localeCompare(b.name || "");
        });
        dockWindowRoot.allDesktopApps = list;
    }

    onEditModeChanged: {
        dockWindowRoot._syncRunningApps();
        dockContainerItem.hoveredItemIndex = -1;
        if (editMode) {
            dockWindowRoot.appPickerClosing = true;
            loadAllDesktopApps();
            pickerFocusTimer.restart();
            pickerFocusRetryTimer.restart();
            pickerFocusFinalTimer.restart();
        } else {
            pickerFocusTimer.stop();
            pickerFocusRetryTimer.stop();
            pickerFocusFinalTimer.stop();
            if (!appPickerLoader.active) {
                dockWindowRoot.allDesktopApps = [];
            }
        }
    }

    property string registeredScreenName: ""

    Component.onCompleted: {
        loadApps();
        initTimer.start();
        let screenName = (modelData && modelData.name) ? modelData.name : (dockWindowRoot.screen ? dockWindowRoot.screen.name : "");
        dockWindowRoot.registeredScreenName = screenName;
        if (screenName) {
            SurfaceRegistry.registerWindow("docks", screenName, dockWindowRoot);
        }
    }

    Component.onDestruction: {
        let screenName = dockWindowRoot.registeredScreenName || ((modelData && modelData.name) ? modelData.name : "");
        SurfaceRegistry.unregisterWindow("docks", screenName, dockWindowRoot);
    }

    Connections {
        target: (typeof DesktopEntries !== "undefined" && DesktopEntries.applications) ? DesktopEntries.applications : null
        function onValuesChanged() {
            if (dockWindowRoot.editMode) {
                dockWindowRoot.loadAllDesktopApps();
            }
        }
    }

    mask: Region {
        Region {
            item: dockWindowRoot.editMode ? dismissArea : null
        }
        Region {
            item: (dockWindowRoot.isRevealed || dockContainerItem.revealProgress > 0.01) ? dockMaskArea : null
        }
        Region {
            item: edgeTrigger
        }
        Region {
            item: dockWindowRoot.editMode ? appPickerLoader.item : null
        }
    }

    Item {
        id: dismissArea
        width: dockWindowRoot.effectiveWindowWidth
        height: dockWindowRoot.effectiveWindowHeight
        visible: dockWindowRoot.editMode
        z: -1

        MouseArea {
            anchors.fill: parent
            onClicked: dockWindowRoot.setEditMode(false)
        }

        Keys.onEscapePressed: function(event) {
            dockWindowRoot.setEditMode(false);
            event.accepted = true;
        }
    }

    Item {
        id: edgeTrigger
        visible: dockWindowRoot.effectiveAutohide && !dockWindowRoot.isFullscreenActive && !dockWindowRoot.editMode
        x: {
            if (dockWindowRoot.isVertical) {
                if (dockWindowRoot.dockPosition === "right") {
                    return dockWindowRoot.effectiveWindowWidth - width - dockWindowRoot.barOffset;
                }
                if (dockWindowRoot.dockPosition === "left") {
                    return dockWindowRoot.barOffset;
                }
                return 0;
            }
            return Math.round((dockWindowRoot.effectiveWindowWidth - width) / 2);
        }
        y: {
            if (!dockWindowRoot.isVertical) {
                if (dockWindowRoot.dockPosition === "bottom") {
                    return dockWindowRoot.effectiveWindowHeight - height - dockWindowRoot.barOffset;
                }
                if (dockWindowRoot.dockPosition === "top") {
                    return dockWindowRoot.barOffset;
                }
                return 0;
            }
            return Math.round((dockWindowRoot.effectiveWindowHeight - height) / 2);
        }
        width: dockWindowRoot.isVertical ? dockWindowRoot.autohideHitSize : Math.min(dockWindowRoot.effectiveWindowWidth, dockWindowRoot.dockTotalLength)
        height: dockWindowRoot.isVertical ? Math.min(dockWindowRoot.effectiveWindowHeight, dockWindowRoot.dockTotalLength) : dockWindowRoot.autohideHitSize

        HoverHandler {
            id: edgeHover
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        }
    }

    Item {
        id: dockMaskArea
        readonly property real rawX: dockContainerItem.x - (dockContainerItem.isAttached && !dockWindowRoot.isVertical ? dockWindowRoot.outerCornerRadius : 0) + dockTransform.x - dockWindowRoot.hoverExpansion
        readonly property real rawY: dockContainerItem.y - (dockContainerItem.isAttached && dockWindowRoot.isVertical ? dockWindowRoot.outerCornerRadius : 0) + dockTransform.y - dockWindowRoot.hoverExpansion
        readonly property real rawW: dockContainerItem.width + (dockContainerItem.isAttached && !dockWindowRoot.isVertical ? dockWindowRoot.outerCornerRadius * 2 : 0) + dockWindowRoot.hoverExpansion * 2
        readonly property real rawH: dockContainerItem.height + (dockContainerItem.isAttached && dockWindowRoot.isVertical ? dockWindowRoot.outerCornerRadius * 2 : 0) + dockWindowRoot.hoverExpansion * 2
        readonly property real minX: (dockWindowRoot.sameSideAsBar && dockWindowRoot.dockPosition === "left") ? dockWindowRoot.barOffset : 0
        readonly property real maxX: dockWindowRoot.effectiveWindowWidth - ((dockWindowRoot.sameSideAsBar && dockWindowRoot.dockPosition === "right") ? dockWindowRoot.barOffset : 0)
        readonly property real minY: (dockWindowRoot.sameSideAsBar && dockWindowRoot.dockPosition === "top") ? dockWindowRoot.barOffset : 0
        readonly property real maxY: dockWindowRoot.effectiveWindowHeight - ((dockWindowRoot.sameSideAsBar && dockWindowRoot.dockPosition === "bottom") ? dockWindowRoot.barOffset : 0)
        x: Math.max(rawX, minX)
        y: Math.max(rawY, minY)
        width: Math.max(0, Math.min(rawX + rawW, maxX) - x)
        height: Math.max(0, Math.min(rawY + rawH, maxY) - y)
    }

    Item {
        id: dragOverlay
        anchors.fill: parent
        z: 999999
    }

    property alias snapshotItem: dockSnapshotRoot

    Item {
        id: dockSnapshotRoot
        anchors.fill: parent

        DockContainer {
            id: dockContainerItem
            dockWindow: dockWindowRoot
        }
    }

    Loader {
        id: appPickerLoader
        active: dockWindowRoot.editMode || dockWindowRoot.appPickerClosing
        onActiveChanged: {
            if (!active && !dockWindowRoot.editMode) {
                dockWindowRoot.allDesktopApps = [];
            }
        }
        sourceComponent: Component {
            DockAppPicker {
                dockWindow: dockWindowRoot
                dockContainer: dockContainerItem
            }
        }
    }
}
