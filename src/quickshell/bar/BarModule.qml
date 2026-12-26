import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import "../reusables"
import "../"

Rectangle {
    id: root

    property string orientation: "horizontal"
    readonly property bool isVertical: orientation === "vertical"

    property string moduleId: ""
    property string variant: ""
    property var barWindow: null
    property bool isSolid: false
    property bool distinctPills: barWindow ? (barWindow.distinctPills !== undefined ? barWindow.distinctPills : false) : false
    property bool moduleActive: true
    property bool isGrouped: false
    property bool isCompact: isGrouped || (isSolid && distinctPills)
    property bool layoutAnimationsEnabled: true
    property bool suppressAnimation: false
    property bool isRightAligned: false
    readonly property bool isRightBar: barWindow ? (barWindow.barPosition === "right") : false
    property real contentWrapperWidth: 0
    property real maxLength: Infinity
    readonly property real barOpacity: ThemeBackend.elementOpacity

    function s(val) {
        if (barWindow && typeof barWindow.cs === "function") return barWindow.cs(val);
        if (barWindow && typeof barWindow.s === "function") return barWindow.s(val);
        if (typeof Scaler.s === "function") return Math.round(Scaler.s(val));
        return val;
    }

    property Item providedBackdrop: null
    property Item glassBackdropItem: null
    readonly property alias faceItem: faceLoader.item

    property real targetX: isVertical ? (barWindow ? ((barWindow.baseOffsetX !== undefined ? barWindow.baseOffsetX : 0) + (barWindow.barHeight - width) / 2) : 0) : 0
    property real targetY: 0

    readonly property real thickness: barWindow ? (isGrouped ? barWindow.barHeight - 8 : ((isSolid && distinctPills) ? barWindow.barHeight - 6 : barWindow.barHeight)) : (isGrouped ? 22 : ((isSolid && distinctPills) ? 24 : 30))

    readonly property real effectiveTargetLength: {
        if (!moduleActive) return 0;
        if (!faceLoader.item) return 0;
        if (faceLoader.item.targetLength !== undefined) {
            return faceLoader.item.targetLength;
        }
        let implicitLength = isVertical ? faceLoader.item.implicitHeight : faceLoader.item.implicitWidth;
        if (implicitLength !== undefined && implicitLength > 0) {
            return implicitLength;
        }
        return 0;
    }

    property real targetWidth: isVertical ? thickness : effectiveTargetLength
    property real targetHeight: isVertical ? effectiveTargetLength : thickness

    x: targetX
    Behavior on x {
        enabled: barWindow ? (barWindow.startupCascadeFinished && !barWindow.positionChanging && !root.suppressAnimation && root.layoutAnimationsEnabled) : (!root.suppressAnimation && root.layoutAnimationsEnabled)
        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
    }

    y: isVertical ? targetY : (barWindow ? barWindow.baseOffsetY + (barWindow.barHeight - height) / 2 : 0)
    Behavior on y {
        enabled: root.isVertical && (barWindow ? (barWindow.startupCascadeFinished && !barWindow.positionChanging && !root.suppressAnimation && root.layoutAnimationsEnabled) : (!root.suppressAnimation && root.layoutAnimationsEnabled))
        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
    }

    width: isVertical ? thickness : targetWidth
    Behavior on width {
        enabled: !root.isVertical && (barWindow ? (barWindow.startupCascadeFinished && !barWindow.positionChanging && !root.suppressAnimation) : !root.suppressAnimation)
        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
    }

    height: isVertical ? targetHeight : thickness
    Behavior on height {
        enabled: root.isVertical && (barWindow ? (barWindow.startupCascadeFinished && !barWindow.positionChanging && !root.suppressAnimation) : !root.suppressAnimation)
        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
    }

    radius: ThemeBackend.borderRadius
    color: isGrouped || pillGlass.active ? "transparent" : (isSolid ? (distinctPills ? Qt.alpha(Qt.darker(ThemeBackend.surface0, 1.15), root.barOpacity) : "transparent") : Qt.alpha(ThemeBackend.base, root.barOpacity))
    clip: true

    Loader {
        id: ownBlurLoader
        z: -1
        anchors.fill: parent
        active: !root.providedBackdrop && !root.isGrouped && !root.isSolid
        sourceComponent: WallpaperBlur {
            radius: root.radius
            standalone: true
        }
    }

    GlassFill {
        id: pillGlass
        anchors.fill: parent
        z: -1
        radius: root.radius
        allowed: !root.isGrouped && root.isSolid && root.distinctPills
        tintColor: ThemeBackend.surface0
        tintAmount: 0.3
    }

    readonly property bool isFaceVisible: faceLoader.item ? (faceLoader.item.isFaceVisible !== undefined ? faceLoader.item.isFaceVisible : true) : true
    readonly property bool effectiveVisible: moduleActive && isFaceVisible && (isVertical ? targetHeight : targetWidth) > 0

    opacity: effectiveVisible ? 1.0 : 0.0
    visible: false
    function updateVisible() {
        visible = opacity > 0 && (isVertical ? targetHeight : targetWidth) > 0;
    }
    onOpacityChanged: updateVisible()
    onTargetWidthChanged: updateVisible()
    onTargetHeightChanged: updateVisible()
    onIsVerticalChanged: updateVisible()
    enabled: moduleActive

    Behavior on opacity {
        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
    }

    readonly property url faceSource: BarModuleRegistry.faceFile(moduleId, variant)

    property url loadedFaceSource: ""
    readonly property bool faceWanted: moduleActive && (!barWindow || barWindow.barConfigReady !== false)

    function loadFace() {
        if (!faceWanted) return;
        if (loadedFaceSource === faceSource && faceLoader.item) return;
        loadedFaceSource = faceSource;
        if (BarModuleRegistry.isPluginModule(moduleId)) BarModuleRegistry.applyFace(faceLoader, moduleId, faceSource, { "module": root });
        else faceLoader.setSource(faceSource, { "module": root });
    }

    onFaceSourceChanged: loadFace()
    onFaceWantedChanged: loadFace()
    Component.onCompleted: {
        glassBackdropItem = Qt.binding(() => providedBackdrop ? providedBackdrop : ((!isGrouped && !isSolid) ? ownBlurLoader.item : null));
        loadFace();
        updateVisible();
    }

    Loader {
        id: faceLoader
        anchors.fill: parent

        onLoaded: {
            if (item) {
                if (item.module !== undefined) item.module = root;
                if (item.widget !== undefined) item.widget = root;
                if (item.barModule !== undefined) item.barModule = root;
                if (BarModuleRegistry.isPluginModule(root.moduleId) && item.variant !== undefined) {
                    item.variant = Qt.binding(() => root.variant || BarModuleRegistry.getModuleVariant(root.moduleId));
                }
            }
        }
    }
}
