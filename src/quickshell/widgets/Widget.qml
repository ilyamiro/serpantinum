import QtQuick
import Quickshell
import "../"
import "../reusables/canvas/CanvasGeometry.js" as CanvasGeometry

Item {
    id: root

    property var screen: null
    property string wId: Quickshell.env("QS_WIDGET_ID") || "preview"
    property string wType: WidgetRegistry.defaultType
    property string wVariant: ""
    property string wImagePath: ""
    property real wX: 0
    property real wY: 0
    property real wWidth: 250
    property real wHeight: 120
    property real wOpacity: 1.0
    property real wRotation: 0

    property var customProps: ({})

    readonly property bool faceMissing: WidgetRegistry.isPluginType(root.wType) && !WidgetRegistry.types[root.wType]

    readonly property Item inputTarget: root.faceMissing ? null : (faceLoader.item && faceLoader.item.inputPassthrough === true)
        ? (faceLoader.item.inputItem ? faceLoader.item.inputItem : null)
        : root
    readonly property Region inputMaskRegion: Region {
        item: root.visible && !root.faceMissing ? root.inputTarget : null
    }

    readonly property real auraMargin: 8

    readonly property bool isSelected: DesktopMenuController.isVisible
        && DesktopMenuController.mode === "widget"
        && DesktopMenuController.targetWidgetId === String(root.wId)
        && (!DesktopMenuController.screen || !root.screen || !DesktopMenuController.screen.name || !root.screen.name || DesktopMenuController.screen.name === root.screen.name)

    function applyVariantAndCustomProps() {
        let it = faceLoader.item;
        if (!it) return;
        let vProps = WidgetRegistry.variantProps(root.wType, root.wVariant, root.customProps);
        if (vProps) CanvasGeometry.applyCustomProps(it, vProps);
        CanvasGeometry.applyCustomProps(it, root.customProps);
    }

    onCustomPropsChanged: applyVariantAndCustomProps()
    onWVariantChanged: {
        applyVariantAndCustomProps();
        updateEffectiveSize();
    }

    property bool isRedacting: false
    property var _backgroundImages: []

    function updateImageLoading() {
        WidgetRegistry.restoreImageLoading(root._backgroundImages);
        root._backgroundImages = root.isRedacting ? WidgetRegistry.loadImagesInBackground(root.wType, faceLoader.item) : [];
    }

    onIsRedactingChanged: updateImageLoading()
    property bool initialized: false

    property bool wantsKeyboardFocus: false
    readonly property bool effectiveKeyboardFocus: wantsKeyboardFocus || (faceLoader.item && faceLoader.item.wantsKeyboardFocus === true) || false

    property real animX: wX
    property real animY: wY
    Behavior on animX {
        enabled: root.initialized && !root.isRedacting
        NumberAnimation {
            duration: 400
            easing.type: Easing.OutCubic
        }
    }
    Behavior on animY {
        enabled: root.initialized && !root.isRedacting
        NumberAnimation {
            duration: 400
            easing.type: Easing.OutCubic
        }
    }

    property real effectiveWidth: wWidth
    property real effectiveHeight: wHeight

    onWWidthChanged: updateEffectiveSize()
    onWHeightChanged: updateEffectiveSize()
    onWTypeChanged: updateEffectiveSize()

    readonly property real footprintWidth: width - (root.auraMargin * 2)
    readonly property real footprintHeight: height - (root.auraMargin * 2)
    readonly property real placedX: (root.screen && root.screen.width > 0) ? Math.max(Math.min(animX, 0), Math.min(animX, root.screen.width - footprintWidth)) : animX
    readonly property real placedY: (root.screen && root.screen.height > 0) ? Math.max(Math.min(animY, 0), Math.min(animY, root.screen.height - footprintHeight)) : animY

    x: placedX - root.auraMargin
    y: placedY - root.auraMargin

    width: ((Math.round(wRotation || 0) % 180 === 0) ? effectiveWidth : effectiveHeight) + (root.auraMargin * 2)
    height: ((Math.round(wRotation || 0) % 180 === 0) ? effectiveHeight : effectiveWidth) + (root.auraMargin * 2)

    property bool _destroyed: false

    Component.onCompleted: {
        Qt.callLater(() => {
            if (!root._destroyed) root.initialized = true;
        });
    }

    Component.onDestruction: {
        _destroyed = true;
        visible = false;
        faceLoader.active = false;
        faceLoader.source = "";
    }

    function updateEffectiveSize() {
        if (!faceLoader.item) {
            root.effectiveWidth = root.wWidth;
            root.effectiveHeight = root.wHeight;
            return;
        }
        let clamped = CanvasGeometry.clampResize(faceLoader.item, root.wWidth, root.wHeight, 0, 0, true);
        root.effectiveWidth = clamped.w;
        root.effectiveHeight = clamped.h;
    }

    Loader {
        id: faceLoader
        visible: root.visible
        property url faceUrl: WidgetRegistry.faceFile(root.wType, root.wVariant)
        onFaceUrlChanged: WidgetRegistry.applyFace(faceLoader, root.wType, faceUrl)
        Component.onCompleted: WidgetRegistry.applyFace(faceLoader, root.wType, faceUrl)
        width: root.effectiveWidth
        height: root.effectiveHeight
        anchors.centerIn: parent
        rotation: root.wRotation || 0
        opacity: (item && item.surfaceOpacity !== undefined) ? 1.0 : root.wOpacity
        Behavior on opacity { enabled: root.initialized && !root.isRedacting; NumberAnimation { duration: 150 } }
        Behavior on rotation { enabled: root.initialized && !root.isRedacting; NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
        onLoaded: {
            if (item) {
                item.visible = Qt.binding(() => root.visible);
                if (item.widgetId !== undefined) {
                    item.widgetId = Qt.binding(() => String(root.wId));
                }
                if (item.imagePath !== undefined) {
                    item.imagePath = Qt.binding(() => root.wImagePath);
                }
                if (item.surfaceOpacity !== undefined) {
                    item.surfaceOpacity = Qt.binding(() => root.wOpacity);
                }
                if (WidgetRegistry.isPluginType(root.wType)) {
                    if (item.variant !== undefined) item.variant = Qt.binding(() => root.wVariant);
                    if (item.editing !== undefined) item.editing = Qt.binding(() => root.isRedacting);
                }
            }
            root.applyVariantAndCustomProps();
            root.updateImageLoading();
            root.updateEffectiveSize();
        }
    }

    property bool auraActive: false
    onIsSelectedChanged: {
        if (isSelected) auraActive = true;
    }

    Loader {
        id: auraLoader
        active: root.isSelected || root.auraActive
        width: faceLoader.width + (root.auraMargin * 2)
        height: faceLoader.height + (root.auraMargin * 2)
        anchors.centerIn: faceLoader
        rotation: faceLoader.rotation

        sourceComponent: Component {
            Item {
                id: auraContainer
                anchors.fill: parent
                visible: opacity > 0.001
                opacity: root.isSelected ? 1.0 : 0.0

                onOpacityChanged: {
                    if (!root.isSelected && opacity <= 0.001) {
                        Qt.callLater(() => {
                            if (!root._destroyed && !root.isSelected) root.auraActive = false;
                        });
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: 150
                        easing.type: Easing.OutQuad
                    }
                }

                SelectionOutline {
                    anchors.fill: parent
                    running: root.isSelected && auraContainer.opacity > 0.001
                }
            }
        }
    }

    MouseArea {
        id: widgetMenuArea
        anchors.fill: parent
        acceptedButtons: Qt.RightButton | (DesktopMenuController.isVisible ? Qt.LeftButton : 0)
        enabled: !root.isRedacting && !root.faceMissing
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                DesktopMenuController.toggle(root.screen, (root.placedX - root.auraMargin) + mouse.x, (root.placedY - root.auraMargin) + mouse.y, "widget", root.wId);
            } else {
                DesktopMenuController.hide();
            }
        }
    }
}
