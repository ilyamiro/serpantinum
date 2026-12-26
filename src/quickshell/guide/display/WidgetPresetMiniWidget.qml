import QtQuick
import "../../"
import "../../reusables"
import "../../widgets"
import "../../reusables/canvas/CanvasGeometry.js" as CanvasGeometry

Item {
    id: miniWidgetContainer
    required property var tab
    required property string monName
    required property real previewWidth
    required property real previewHeight
    required property var modelData
    required property int index

    readonly property string typeStr: modelData.type || modelData.wType || "time"
    readonly property var defSize: (typeof WidgetRegistry.defaultSize === "function")
        ? WidgetRegistry.defaultSize(typeStr)
        : ({ w: 250, h: 120 })

    readonly property string defVariant: (typeof WidgetRegistry.defaultVariant === "function")
        ? WidgetRegistry.defaultVariant(typeStr)
        : "default"

    readonly property string variantStr: modelData.variant || modelData.wVariant || miniWidgetContainer.defVariant

    readonly property bool isStretchW: !!(modelData.stretchWidth || modelData.wStretchWidth)
    readonly property bool isStretchH: !!(modelData.stretchHeight || modelData.wStretchHeight)

    readonly property real rawW: modelData.w !== undefined ? modelData.w : (modelData.width !== undefined ? modelData.width : (modelData.wWidth !== undefined ? modelData.wWidth : defSize.w))
    readonly property real rawH: modelData.h !== undefined ? modelData.h : (modelData.height !== undefined ? modelData.height : (modelData.wHeight !== undefined ? modelData.wHeight : defSize.h))

    readonly property real resolvedW: isStretchW ? miniWidgetContainer.previewWidth : miniWidgetContainer.tab.resolveDimension(rawW, miniWidgetContainer.previewWidth, defSize.w)
    readonly property real resolvedH: isStretchH ? miniWidgetContainer.previewHeight : miniWidgetContainer.tab.resolveDimension(rawH, miniWidgetContainer.previewHeight, defSize.h)

    readonly property var resolvedPos: miniWidgetContainer.tab.resolvePosition(modelData, miniWidgetContainer.previewWidth, miniWidgetContainer.previewHeight, resolvedW, resolvedH)

    readonly property real rawRotation: parseFloat(modelData.wRotation !== undefined ? modelData.wRotation : (modelData.rotation !== undefined ? modelData.rotation : 0)) || 0
    readonly property int faceRotation: ((Math.round(rawRotation) % 360) + 360) % 360
    readonly property bool isQuarterTurn: faceRotation % 180 !== 0

    x: isStretchW ? 0 : resolvedPos.x
    y: isStretchH ? 0 : resolvedPos.y
    width: isQuarterTurn ? resolvedH : resolvedW
    height: isQuarterTurn ? resolvedW : resolvedH
    readonly property real widgetOpacity: modelData.wOpacity !== undefined ? modelData.wOpacity : (modelData.opacity !== undefined ? modelData.opacity : 1.0)
    opacity: (widgetFaceLoader.item && widgetFaceLoader.item.surfaceOpacity !== undefined) ? 1.0 : widgetOpacity

    Loader {
        id: widgetFaceLoader
        enabled: false
        focus: false
        activeFocusOnTab: false
        anchors.centerIn: parent
        width: miniWidgetContainer.resolvedW
        height: miniWidgetContainer.resolvedH
        rotation: miniWidgetContainer.faceRotation
        asynchronous: true
        property url faceUrl: miniWidgetContainer.tab.getFaceUrl(miniWidgetContainer.typeStr, miniWidgetContainer.variantStr)
        onFaceUrlChanged: WidgetRegistry.applyFace(widgetFaceLoader, miniWidgetContainer.typeStr, faceUrl)
        Component.onCompleted: WidgetRegistry.applyFace(widgetFaceLoader, miniWidgetContainer.typeStr, faceUrl)

        onLoaded: {
            if (item) {
                if ("variant" in item) item.variant = miniWidgetContainer.variantStr;
                if ("wVariant" in item) item.wVariant = miniWidgetContainer.variantStr;
                if ("type" in item) item.type = miniWidgetContainer.typeStr;
                if ("wType" in item) item.wType = miniWidgetContainer.typeStr;
                if ("wWidth" in item) item.wWidth = miniWidgetContainer.resolvedW;
                if ("wHeight" in item) item.wHeight = miniWidgetContainer.resolvedH;
                if ("imagePath" in item) item.imagePath = modelData.imagePath || modelData.wImagePath || "";
                if ("wImagePath" in item) item.wImagePath = modelData.imagePath || modelData.wImagePath || "";
                if ("previewMode" in item) item.previewMode = true;
                if ("surfaceOpacity" in item) item.surfaceOpacity = miniWidgetContainer.widgetOpacity;
                if ("screen" in item) item.screen = miniWidgetContainer.tab.getScreen(miniWidgetContainer.monName);
                let vProps = WidgetRegistry.variantProps(miniWidgetContainer.typeStr, miniWidgetContainer.variantStr);
                if (vProps) CanvasGeometry.applyCustomProps(item, vProps);
                CanvasGeometry.applyCustomProps(item, Object.assign(WidgetRegistry.extractProps(modelData), modelData.wProps || {}));
            }
        }
    }

    Loader {
        anchors.fill: widgetFaceLoader
        rotation: widgetFaceLoader.rotation
        active: widgetFaceLoader.status === Loader.Error
        visible: active
        sourceComponent: Rectangle {
            radius: ThemeBackend.borderRadius
            color: gf1.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.72)

            GlassFill {
                id: gf1
                anchors.fill: parent
                radius: parent.radius
                tintColor: Qt.alpha(ThemeBackend.surface0, 0.72)
                tintAmount: 0.25
            }

            readonly property var typeInfo: (WidgetRegistry.types && WidgetRegistry.types[miniWidgetContainer.typeStr]) ? WidgetRegistry.types[miniWidgetContainer.typeStr] : null

            Text {
                anchors.centerIn: parent
                text: (parent.typeInfo && parent.typeInfo.icon) ? parent.typeInfo.icon : "󰕰"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Math.max(12, Math.min(parent.width * 0.4, parent.height * 0.45))
                color: ThemeBackend.mauve
            }
        }
    }
}
