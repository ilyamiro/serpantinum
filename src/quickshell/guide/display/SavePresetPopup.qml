import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../"
import "../../reusables"
import "../../widgets"
import "../../reusables/canvas/CanvasGeometry.js" as CanvasGeometry

GuideModal {
    id: savePresetPopup

    title: I18n.t("guide.display.widgets.save_preset.title", "Save preset")
    preferredWidth: s(720)
    padding: s(20)
    cornerRadius: ThemeBackend.clampedBorderRadius
    contentSpacing: s(16)

    property string targetMonitor: ""
    property var targetWidgets: []

    signal saveRequested(string presetName, string monName, var widgetsList)

    function openForMonitor(monName, widgetsList) {
        targetMonitor = monName;
        targetWidgets = widgetsList ? widgetsList : [];
        presetNameInput.text = "";
        open();
        presetNameInput.forceInputFocus();
    }

    function commitSave() {
        let name = presetNameInput.text.trim();
        if (!name) {
            presetNameInput.triggerShake();
            return;
        }
        close();
        savePresetPopup.saveRequested(name, targetMonitor, targetWidgets);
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
        if (Wallpaper.screenWallpaperPaths) {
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
        let cacheDir = (typeof Caching.getCacheDir === "function")
            ? Caching.getCacheDir("wallpaper") : "";
        if (isVid || !p) {
            let monSnap = (cacheDir && monName) ? (cacheDir + "/current_wallpaper_" + monName + ".png") : "";
            if (monSnap) return "file://" + monSnap;
            let genSnap = cacheDir ? (cacheDir + "/current_wallpaper.png") : "";
            if (genSnap) return "file://" + genSnap;
        }
        if (p) {
            return Caching.fileUrl(p);
        }
        return "";
    }

    function resolveDimension(val, screenDim, defVal) {
        if (typeof WidgetRegistry.resolveDimension === "function") {
            return WidgetRegistry.resolveDimension(val, screenDim, defVal);
        }
        if (typeof val === "string" && val.indexOf("%") !== -1) {
            return (parseFloat(val) / 100) * screenDim;
        }
        let n = parseFloat(val);
        return !isNaN(n) ? n : defVal;
    }

    function resolvePosition(cfg, sw, sh, w, h) {
        if (typeof WidgetRegistry.resolvePosition === "function") {
            return WidgetRegistry.resolvePosition(cfg, sw, sh, w, h);
        }
        let anchor = (cfg.anchor || "").toLowerCase();
        let rawX = cfg.x !== undefined ? cfg.x : (cfg.wX !== undefined ? cfg.wX : 0);
        let rawY = cfg.y !== undefined ? cfg.y : (cfg.wY !== undefined ? cfg.wY : 0);
        let x = resolveDimension(rawX, sw, 0);
        let y = resolveDimension(rawY, sh, 0);

        let resX = x;
        let resY = y;
        if (anchor.indexOf("right") !== -1) {
            resX = sw - w - x;
        } else if (anchor.indexOf("center") !== -1 && anchor.indexOf("left") === -1) {
            resX = (sw - w) / 2 + x;
        }
        if (anchor.indexOf("bottom") !== -1) {
            resY = sh - h - y;
        } else if (anchor.indexOf("vcenter") !== -1 || (anchor.indexOf("center") !== -1 && anchor.indexOf("top") === -1 && anchor.indexOf("bottom") === -1)) {
            resY = (sh - h) / 2 + y;
        }
        return { x: resX, y: resY };
    }

    function getFaceUrl(type, variant) {
        if (!type) return "";
        let vKey = variant || "";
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
        let cap = type.charAt(0).toUpperCase() + type.slice(1);
        return Qt.resolvedUrl("../../widgets/faces/" + cap + "Face.qml");
    }

    Rectangle {
        id: currentPreviewBox
        Layout.fillWidth: true

        property var screenDims: savePresetPopup.getScreenDimensions(savePresetPopup.targetMonitor)
        property real sWidth: screenDims.w > 0 ? screenDims.w : 1920
        property real sHeight: screenDims.h > 0 ? screenDims.h : 1080
        property real sAspect: (sWidth > 0 && sHeight > 0) ? (sWidth / sHeight) : (16 / 9)

        Layout.preferredHeight: Math.round(width / sAspect)
        Layout.minimumHeight: Layout.preferredHeight
        Layout.maximumHeight: Layout.preferredHeight
        radius: ThemeBackend.borderRadius
        color: Qt.darker(ThemeBackend.surface0, 1.15)
        clip: true

        Item {
            anchors.fill: parent
            clip: true

            Item {
                width: currentPreviewBox.sWidth
                height: currentPreviewBox.sHeight
                transformOrigin: Item.TopLeft
                scale: (currentPreviewBox.width > 0 ? currentPreviewBox.width : 1) / currentPreviewBox.sWidth
                enabled: false

                BoundedImage {
                    anchors.fill: parent
                    devicePixelRatio: ((Screen.devicePixelRatio && Screen.devicePixelRatio > 0) ? Screen.devicePixelRatio : 1) * parent.scale
                    source: (savePresetPopup.visible && savePresetPopup.targetMonitor) ? savePresetPopup.getWallpaperSource(savePresetPopup.targetMonitor) : ""
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    cache: true
                    asynchronous: true
                    onStatusChanged: {
                        if (status === Image.Error) {
                            let snap = "file://" + Caching.getCacheDir("wallpaper") + "/current_wallpaper.png";
                            if (source.toString() !== snap) {
                                source = snap;
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: "#000000"
                    opacity: 0.25
                }

                Item {
                    anchors.fill: parent

                    Repeater {
                        model: savePresetPopup.visible ? savePresetPopup.targetWidgets : []
                        delegate: Item {
                            id: curMiniContainer
                            required property var modelData
                            required property int index

                            readonly property string typeStr: modelData.type || modelData.wType || "time"
                            readonly property var defSize: (typeof WidgetRegistry.defaultSize === "function")
                                ? WidgetRegistry.defaultSize(typeStr)
                                : ({ w: 250, h: 120 })
                            readonly property string defVariant: (typeof WidgetRegistry.defaultVariant === "function")
                                ? WidgetRegistry.defaultVariant(typeStr)
                                : "default"
                            readonly property string variantStr: modelData.variant || modelData.wVariant || curMiniContainer.defVariant

                            readonly property real rawW: modelData.w !== undefined ? modelData.w : (modelData.width !== undefined ? modelData.width : (modelData.wWidth !== undefined ? modelData.wWidth : defSize.w))
                            readonly property real rawH: modelData.h !== undefined ? modelData.h : (modelData.height !== undefined ? modelData.height : (modelData.wHeight !== undefined ? modelData.wHeight : defSize.h))

                            readonly property real resolvedW: (modelData.stretchWidth || modelData.wStretchWidth) ? currentPreviewBox.sWidth : savePresetPopup.resolveDimension(rawW, currentPreviewBox.sWidth, defSize.w)
                            readonly property real resolvedH: (modelData.stretchHeight || modelData.wStretchHeight) ? currentPreviewBox.sHeight : savePresetPopup.resolveDimension(rawH, currentPreviewBox.sHeight, defSize.h)

                            readonly property var resolvedPos: savePresetPopup.resolvePosition(modelData, currentPreviewBox.sWidth, currentPreviewBox.sHeight, resolvedW, resolvedH)

                            readonly property real rawRotation: parseFloat(modelData.wRotation !== undefined ? modelData.wRotation : (modelData.rotation !== undefined ? modelData.rotation : 0)) || 0
                            readonly property int faceRotation: ((Math.round(rawRotation) % 360) + 360) % 360
                            readonly property bool isQuarterTurn: faceRotation % 180 !== 0

                            x: resolvedPos.x
                            y: resolvedPos.y
                            width: isQuarterTurn ? resolvedH : resolvedW
                            height: isQuarterTurn ? resolvedW : resolvedH
                            readonly property real widgetOpacity: modelData.wOpacity !== undefined ? modelData.wOpacity : (modelData.opacity !== undefined ? modelData.opacity : 1.0)
                            opacity: (curFaceLoader.item && curFaceLoader.item.surfaceOpacity !== undefined) ? 1.0 : widgetOpacity

                            Loader {
                                id: curFaceLoader
                                anchors.centerIn: parent
                                width: curMiniContainer.resolvedW
                                height: curMiniContainer.resolvedH
                                rotation: curMiniContainer.faceRotation
                                asynchronous: true
                                property url faceUrl: savePresetPopup.getFaceUrl(curMiniContainer.typeStr, curMiniContainer.variantStr)
                                onFaceUrlChanged: WidgetRegistry.applyFace(curFaceLoader, curMiniContainer.typeStr, faceUrl)
                                Component.onCompleted: WidgetRegistry.applyFace(curFaceLoader, curMiniContainer.typeStr, faceUrl)
                                onLoaded: {
                                    if (item) {
                                        if ("variant" in item) item.variant = curMiniContainer.variantStr;
                                        if ("wVariant" in item) item.wVariant = curMiniContainer.variantStr;
                                        if ("type" in item) item.type = curMiniContainer.typeStr;
                                        if ("wType" in item) item.wType = curMiniContainer.typeStr;
                                        if ("wWidth" in item) item.wWidth = curMiniContainer.resolvedW;
                                        if ("wHeight" in item) item.wHeight = curMiniContainer.resolvedH;
                                        if ("imagePath" in item) item.imagePath = modelData.imagePath || modelData.wImagePath || "";
                                        if ("wImagePath" in item) item.wImagePath = modelData.imagePath || modelData.wImagePath || "";
                                        if ("previewMode" in item) item.previewMode = true;
                                        if ("surfaceOpacity" in item) item.surfaceOpacity = curMiniContainer.widgetOpacity;
                                        if ("screen" in item) item.screen = savePresetPopup.getScreen(savePresetPopup.targetMonitor);
                                        let vProps = WidgetRegistry.variantProps(curMiniContainer.typeStr, curMiniContainer.variantStr);
                                        if (vProps) CanvasGeometry.applyCustomProps(item, vProps);
                                        CanvasGeometry.applyCustomProps(item, Object.assign(WidgetRegistry.extractProps(modelData), modelData.wProps || {}));
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "transparent"
            radius: ThemeBackend.borderRadius
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: savePresetPopup.s(10)

        Input {
            id: presetNameInput
            Layout.fillWidth: true
            Layout.preferredHeight: savePresetPopup.s(38)
            placeholderText: I18n.t("guide.display.widgets.preset_name_placeholder", "Enter preset name...")
            baseColor: ThemeBackend.surface0
            accentColor: ThemeBackend.mauve
            textColor: ThemeBackend.text
            subTextColor: ThemeBackend.subtext0
            borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
            cornerRadius: ThemeBackend.borderRadius
            fontPixelSize: savePresetPopup.s(13)
            onAccepted: savePresetPopup.commitSave()
        }

        IconButton {
            size: savePresetPopup.s(38)
            Layout.preferredWidth: savePresetPopup.s(38)
            Layout.preferredHeight: savePresetPopup.s(38)
            cornerRadius: ThemeBackend.borderRadius
            buttonIcon: "󰄬"
            iconFontSize: savePresetPopup.s(18)
            accentColor: ThemeBackend.mauve
            textColor: ThemeBackend.crust
            onClicked: savePresetPopup.commitSave()
        }
    }
}
