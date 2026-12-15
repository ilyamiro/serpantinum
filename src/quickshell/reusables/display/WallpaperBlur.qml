import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../../"
import "../"

Item {
    id: root

    property real radius: ThemeBackend.borderRadius
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    property real blurStrength: 1.0
    property real tint: 0.0
    property real rim: 0.88
    property real saturation: -1
    property string glassVariant: "regular"
    property Item maskItem: null
    property Item field: null
    property real panelShadow: -1
    property real bezelOverride: -1
    readonly property real effectiveMaxRadius: {
        if (field !== null) {
            let m = 0;
            if (field.o0.x < 0.5) m = Math.max(m, field.r0.x, field.r0.y, field.r0.z, field.r0.w);
            if (field.o0.y < 0.5) m = Math.max(m, field.r1.x, field.r1.y, field.r1.z, field.r1.w);
            if (field.o0.z < 0.5) m = Math.max(m, field.r2.x, field.r2.y, field.r2.z, field.r2.w);
            if (field.o0.w < 0.5) m = Math.max(m, field.r3.x, field.r3.y, field.r3.z, field.r3.w);
            if (field.o1.x < 0.5) m = Math.max(m, field.r4.x, field.r4.y, field.r4.z, field.r4.w);
            if (field.o1.y < 0.5) m = Math.max(m, field.r5.x, field.r5.y, field.r5.z, field.r5.w);
            return m;
        }
        return Math.max(topLeftRadius, topRightRadius, bottomLeftRadius, bottomRightRadius);
    }
    readonly property real effectiveShadow: {
        if (!liquid) return 0;
        if (nestedGlass) return 0;
        if (panelShadow >= 0) return panelShadow;
        if (isDesktopWidget) return 0;
        if (effectiveMaxRadius <= 0.5) return 0;
        if (parentBlur !== null) return 0;
        return field === null ? 1.0 : 0.0;
    }
    readonly property real glassShadowPad: effectiveShadow > 0.01 ? 28 : 0
    property real bezelSize: bezelOverride >= 0
        ? bezelOverride
        : (effectiveMaxRadius <= 0.5
            ? 0
            : Math.max(5, Math.min(26, Math.min(width, height) * 0.36)))

    readonly property bool liquid: ThemeBackend.liquidGlass
    readonly property bool clearVariant: glassVariant === "clear"
    readonly property real blurPad: liquid ? 0 : 64 * Math.max(1, blurStrength)
    readonly property bool isGlassBackdrop: true
    readonly property Item blurTexture: (!root.liquid && sceneLoader.item) ? sceneLoader.item.blurTexture : null
    readonly property Item texture: (root.liquid && sceneLoader.item) ? sceneLoader.item.texture : null
    property int consumers: 0

    property bool standalone: false
    property bool surfaceEnabled: true
    property bool alwaysOn: false

    property bool completed: false

    Component.onCompleted: {
        inheritedOwner = findInheritedOwner();
        coordOwner = findCoordOwner();
        sharedProvider = findSharedProvider();
        parentBlur = findParentBlur();
        scrollOwner = findScrollOwner();
        nestedHost = findNestedHost();
        desktopWidgetHost = findDesktopWidgetHost();
        completed = true;
        if (active) {
            watchAncestors();
            refreshGeometry();
        }
    }
    Component.onDestruction: unwatchAncestors()
    readonly property bool transitioning: engine ? (engine.transitionProgress > 0.0 && engine.transitionProgress < 1.0) : false
    readonly property bool needsOldLayer: engine !== null && (transitioning || engine.isPreloading || engine.transitionProgress < 1.0)
    property int frame: 0

    property var screenOverride: null
    property bool useSnapshot: false
    property Item inheritedOwner: null
    property Item coordOwner: null
    property Item sharedProvider: null
    property Item parentBlur: null
    property Item scrollOwner: null
    property Item nestedHost: null
    property Item desktopWidgetHost: null
    readonly property bool nestedGlass: root.liquid && root.nestedHost !== null
    readonly property bool isDesktopWidget: root.liquid && root.desktopWidgetHost !== null && !root.nestedGlass
    property rect sharedCropRect: Qt.rect(0, 0, 1, 1)
    readonly property var inheritedScreen: inheritedOwner ? inheritedOwner.glassScreen : null
    readonly property Item inheritedSpace: (inheritedOwner && inheritedOwner.glassSpace) ? inheritedOwner.glassSpace : null

    function findInheritedOwner() {
        let e = root.parent;
        let d = 0;
        while (e && d < 64) {
            if (e.glassScreen !== undefined) return e;
            e = e.parent;
            d++;
        }
        return null;
    }

    function findCoordOwner() {
        let e = root.parent;
        let d = 0;
        while (e && d < 64) {
            if (e.glassCoordSpace !== undefined) return e;
            e = e.parent;
            d++;
        }
        return null;
    }

    function findSharedProvider() {
        let e = root.parent;
        let d = 0;
        while (e && d < 64) {
            if (e.glassWallpaperProvider !== undefined) return e.glassWallpaperProvider;
            e = e.parent;
            d++;
        }
        return null;
    }

    function findParentBlur() {
        let e = root.parent;
        let d = 0;
        while (e && d < 64) {
            if (e.glassBackdropItem !== undefined && e.glassBackdropItem !== root) {
                return e.glassBackdropItem;
            }
            e = e.parent;
            d++;
        }
        return null;
    }

    function findScrollOwner() {
        let e = root.parent;
        let d = 0;
        while (e && d < 64) {
            if (e.glassScrollY !== undefined) return e;
            e = e.parent;
            d++;
        }
        return null;
    }

    function findNestedHost() {
        let e = root.parent;
        let d = 0;
        while (e && d < 64) {
            if (e.glassNestedHost === true) return e;
            e = e.parent;
            d++;
        }
        return null;
    }

    function findDesktopWidgetHost() {
        let e = root.parent;
        let d = 0;
        while (e && d < 64) {
            if (e.glassDesktopWidget === true) return e;
            e = e.parent;
            d++;
        }
        return null;
    }

    onParentChanged: {
        inheritedOwner = findInheritedOwner();
        coordOwner = findCoordOwner();
        sharedProvider = findSharedProvider();
        parentBlur = findParentBlur();
        scrollOwner = findScrollOwner();
        nestedHost = findNestedHost();
        desktopWidgetHost = findDesktopWidgetHost();
        if (active) {
            watchAncestors();
            pokeTrack();
        }
    }

    property var watchedAncestors: []
    property var ancestorPoke: null
    readonly property var ancestorSignals: ["xChanged", "yChanged", "scaleChanged", "rotationChanged"]

    function unwatchAncestors() {
        const list = root.watchedAncestors;
        const fn = root.ancestorPoke;
        for (let i = 0; i < list.length; i++) {
            const e = list[i];
            if (!e) continue;
            for (let j = 0; j < root.ancestorSignals.length; j++) {
                try { e[root.ancestorSignals[j]].disconnect(fn); } catch (err) {}
            }
        }
        root.watchedAncestors = [];
    }

    function watchAncestors() {
        unwatchAncestors();
        if (!root.ancestorPoke) root.ancestorPoke = () => root.pokeTrack();
        const fn = root.ancestorPoke;
        const list = [];
        let e = root.parent;
        let d = 0;
        while (e && d < 64) {
            for (let j = 0; j < root.ancestorSignals.length; j++) {
                const sig = e[root.ancestorSignals[j]];
                if (sig && sig.connect) sig.connect(fn);
            }
            list.push(e);
            e = e.parent;
            d++;
        }
        root.watchedAncestors = list;
    }
    readonly property var effectiveScreenOverride: screenOverride ? screenOverride : inheritedScreen
    readonly property bool snapshotMode: useSnapshot || inheritedOwner !== null

    readonly property var hostWindow: QsWindow.window
    readonly property var hostScreen: effectiveScreenOverride ? effectiveScreenOverride : (hostWindow ? hostWindow.screen : null)
    readonly property string screenName: hostScreen && hostScreen.name ? hostScreen.name : ""
    readonly property bool parentVisible: parent ? parent.visible : true
    readonly property bool active: completed && surfaceEnabled && parentVisible && (alwaysOn || (ThemeBackend.blurBackground && ThemeBackend.elementOpacity < 0.999)) && width > 0 && height > 0 && hostScreen !== null && (hostWindow ? hostWindow.visible : true)

    readonly property var engine: snapshotMode ? null : (Wallpaper.engines[screenName] || null)
    readonly property bool useSharedBlur: !root.liquid && root.tint === 0 && root.field === null && root.maskItem === null && !root.snapshotMode && root.parentBlur !== null && root.parentBlur.active && !root.parentBlur.liquid && root.parentBlur.tint === 0 && root.parentBlur.blurStrength === root.blurStrength && root.parentBlur.blurTexture !== null
    readonly property bool useSharedProvider: !root.useSharedBlur && sharedProvider !== null && sharedProvider.live && !snapshotMode && sharedProvider.screenName === screenName && sharedProvider.newLayer !== null

    property real imageX: 0
    property real imageY: 0
    property real imageScale: 1
    property real imageRotation: 0
    property rect validRect: Qt.rect(0, 0, 1, 1)
    property int revision: 0

    readonly property string snapshotDir: Caching.getCacheDir("wallpaper")
    readonly property string snapshotPath: snapshotDir + (screenName !== "" ? "/current_wallpaper_" + screenName + ".png" : "/current_wallpaper.png")
    readonly property string snapshotUrl: "file://" + snapshotPath + "?rev=" + revision

    function layerSource(slot) {
        if (!root.active) return "";
        if (!root.engine) return slot === 0 ? root.snapshotUrl : "";
        const e = root.engine;
        if (slot === 0) {
            if (e.isVideoA) return e.snapReadyA ? "file://" + e.layerSnapshotPathA + "?rev=" + e.snapRevA : "";
            return e.pathA !== "" ? "file://" + e.pathA : "";
        }
        if (e.isVideoB) return e.snapReadyB ? "file://" + e.layerSnapshotPathB + "?rev=" + e.snapRevB : "";
        return e.pathB !== "" ? "file://" + e.pathB : "";
    }

    readonly property int incomingSlot: engine ? engine.activeLayer : 0
    readonly property string newSource: (!root.useSharedProvider && !root.useSharedBlur && root.active) ? layerSource(incomingSlot) : ""
    readonly property string oldSource: (!root.useSharedProvider && !root.useSharedBlur && root.active && root.needsOldLayer) ? layerSource(incomingSlot === 0 ? 1 : 0) : ""
    readonly property real screenWidth: hostScreen ? hostScreen.width : 1
    readonly property real screenHeight: hostScreen ? hostScreen.height : 1
    readonly property size textureSize: Qt.size(Math.max(1, Math.round(screenWidth / (liquid ? 2 : 4))), Math.max(1, Math.round(screenHeight / (liquid ? 2 : 4))))

    visible: active
    clip: false

    signal blurUpdateNeeded()

    function refreshTexture() {
        if (!root.liquid && root.active) {
            root.blurUpdateNeeded();
        }
    }

    onWidthChanged: {
        refreshTexture();
        pokeTrack();
    }
    onHeightChanged: {
        refreshTexture();
        pokeTrack();
    }
    onNewSourceChanged: refreshTexture()
    onOldSourceChanged: refreshTexture()
    onUseSharedProviderChanged: refreshTexture()
    onUseSharedBlurChanged: {
        refreshGeometry();
        refreshTexture();
    }
    onRevisionChanged: {
        refreshTexture();
        pokeTrack();
    }
    onLiquidChanged: refreshTexture()
    onTintChanged: refreshTexture()
    onBlurStrengthChanged: refreshTexture()

    property var geoSig: [NaN, 0, 0, 0, 0, 0, 0, 0]

    function refreshGeometry() {
        if (root.useSharedBlur && root.parentBlur) {
            const sp = root.parentBlur.mapFromItem(root, 0, 0);
            const rw = root.width;
            const rh = root.height;
            const cr = root.sharedCropRect;
            if (sp.x === cr.x && sp.y === cr.y && rw === cr.width && rh === cr.height) return false;
            root.sharedCropRect = Qt.rect(sp.x, sp.y, rw, rh);
            root.refreshTexture();
            return true;
        }
        const scr = root.hostScreen;
        if (!scr) return false;
        const w = root.hostWindow;
        let wx = 0;
        let wy = 0;
        if (w && !root.effectiveScreenOverride) {
            const o = SurfaceRegistry.windowOrigin(w, scr);
            wx = o.x;
            wy = o.y;
        }
        let space = root.inheritedSpace;
        let ox = wx;
        let oy = wy;
        if (!space && root.coordOwner && root.coordOwner.glassCoordSpace) {
            space = root.coordOwner.glassCoordSpace;
            const co = root.coordOwner.glassCoordOffset;
            if (co) {
                ox += co.x;
                oy += co.y;
            }
        }
        const p0 = root.mapFromItem(space, -ox, -oy);
        const px = root.mapFromItem(space, 1 - ox, -oy);
        const gs = root.geoSig;
        const rw = root.width;
        const rh = root.height;
        const sw = scr.width;
        const sh = scr.height;
        if (p0.x === gs[0] && p0.y === gs[1] && px.x === gs[2] && px.y === gs[3] && sw === gs[4] && sh === gs[5] && rw === gs[6] && rh === gs[7]) return false;
        gs[0] = p0.x; gs[1] = p0.y; gs[2] = px.x; gs[3] = px.y; gs[4] = sw; gs[5] = sh; gs[6] = rw; gs[7] = rh;
        const dx = px.x - p0.x;
        const dy = px.y - p0.y;
        const len = Math.sqrt(dx * dx + dy * dy);
        if (!isFinite(len) || len <= 0) return false;
        root.imageX = p0.x;
        root.imageY = p0.y;
        root.imageScale = len;
        root.imageRotation = Math.atan2(dy, dx) * 180 / Math.PI;
        const p1 = root.mapFromItem(space, sw - ox, sh - oy);
        const iw = Math.max(1, rw);
        const ih = Math.max(1, rh);
        const x0 = Math.max(0, Math.min(1, Math.min(p0.x, p1.x) / iw));
        const y0 = Math.max(0, Math.min(1, Math.min(p0.y, p1.y) / ih));
        const x1 = Math.max(x0, Math.min(1, Math.max(p0.x, p1.x) / iw));
        const y1 = Math.max(y0, Math.min(1, Math.max(p0.y, p1.y) / ih));
        if (x0 !== root.validRect.x || y0 !== root.validRect.y || x1 - x0 !== root.validRect.width || y1 - y0 !== root.validRect.height)
            root.validRect = Qt.rect(x0, y0, x1 - x0, y1 - y0);
        root.refreshTexture();
        return true;
    }

    property bool trackingGeometry: false

    function pokeTrack() {
        if (!root.active) {
            root.trackingGeometry = false;
            trackSettle.stop();
            return;
        }
        root.trackingGeometry = true;
        trackSettle.restart();
    }

    Timer {
        id: trackSettle
        interval: 350
        repeat: false
        onTriggered: root.trackingGeometry = false
    }

    FrameAnimation {
        running: root.active && (root.trackingGeometry || root.transitioning)
        onTriggered: {
            if (root.refreshGeometry()) trackSettle.restart();
            if (root.consumers > 0) root.frame++;
        }
    }

    onXChanged: pokeTrack()
    onYChanged: pokeTrack()
    onRotationChanged: pokeTrack()
    onScaleChanged: pokeTrack()

    onActiveChanged: {
        if (active) {
            watchAncestors();
            refreshGeometry();
            pokeTrack();
        } else {
            unwatchAncestors();
            trackingGeometry = false;
            trackSettle.stop();
        }
    }

    Connections {
        target: root.hostWindow
        ignoreUnknownSignals: true
        function onWidthChanged() { root.pokeTrack(); }
        function onHeightChanged() { root.pokeTrack(); }
        function onVisibleChanged() { root.pokeTrack(); }
        function onMarginsChanged() { root.pokeTrack(); }
        function onAnchorsChanged() { root.pokeTrack(); }
    }

    Connections {
        target: root.active ? root.coordOwner : null
        ignoreUnknownSignals: true
        function onGlassCoordOffsetChanged() { root.pokeTrack(); }
    }

    Connections {
        target: root.useSharedProvider ? root.sharedProvider : null
        function onTextureReady() { root.refreshTexture(); }
    }

    Connections {
        target: root.useSharedBlur ? root.parentBlur : null
        ignoreUnknownSignals: true
        function onBlurUpdateNeeded() { root.refreshTexture(); }
        function onFrameChanged() { root.refreshGeometry(); }
    }

    Connections {
        target: root.active ? root.scrollOwner : null
        ignoreUnknownSignals: true
        function onGlassScrollYChanged() { root.refreshGeometry(); }
    }

    FileView {
        path: (root.active && !root.nestedGlass && !root.engine && !root.useSharedProvider && !root.useSharedBlur) ? root.snapshotPath : ""
        watchChanges: true
        onFileChanged: root.revision++
    }

    Loader {
        id: nestedGlassLoader
        anchors.fill: parent
        active: root.active && root.nestedGlass
        sourceComponent: Component {
            Rectangle {
                anchors.fill: parent
                topLeftRadius: root.topLeftRadius
                topRightRadius: root.topRightRadius
                bottomLeftRadius: root.bottomLeftRadius
                bottomRightRadius: root.bottomRightRadius
                color: ThemeBackend.glassPlatter
                border.width: 1
                border.color: ThemeBackend.glassSubtleBorder
            }
        }
    }

    Loader {
        id: sceneLoader
        anchors.fill: parent
        active: root.active && !root.nestedGlass
        onLoaded: root.refreshTexture()
        sourceComponent: Component {
            Item {
                readonly property Item blurTexture: standardBlurLoader.item ? standardBlurLoader.item.blurTexture : null
                property alias texture: glassTexture

                Loader {
                    id: localLayers
                    active: !root.useSharedProvider && !root.useSharedBlur
                    sourceComponent: Component {
                        Item {
                            property alias oldLayer: oldLayerItem
                            property alias newLayer: newLayerItem

                            Item {
                                id: oldLayerItem
                                width: root.screenWidth
                                height: root.screenHeight
                                visible: false
                                layer.enabled: root.needsOldLayer
                                layer.textureSize: root.textureSize
                                layer.smooth: true

                                Image {
                                    anchors.fill: parent
                                    source: root.needsOldLayer ? root.oldSource : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    smooth: true
                                    sourceSize: root.textureSize
                                    onStatusChanged: root.refreshTexture()
                                }
                            }

                            Item {
                                id: newLayerItem
                                width: root.screenWidth
                                height: root.screenHeight
                                visible: false
                                layer.enabled: true
                                layer.textureSize: root.textureSize
                                layer.smooth: true

                                Image {
                                    anchors.fill: parent
                                    source: root.newSource
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    smooth: true
                                    sourceSize: root.textureSize
                                    onStatusChanged: root.refreshTexture()
                                }
                            }
                        }
                    }
                }

                Item {
                    id: content
                    anchors.fill: parent
                    anchors.margins: -root.blurPad
                    visible: false
                    layer.enabled: !root.useSharedBlur
                    layer.mipmap: root.liquid
                    layer.smooth: true

                    Loader {
                        anchors.fill: parent
                        active: !root.useSharedBlur
                        sourceComponent: Component {
                            Item {
                                anchors.fill: parent

                                ShaderEffect {
                                    id: blend
                                    x: root.imageX + root.blurPad
                                    y: root.imageY + root.blurPad
                                    width: root.screenWidth
                                    height: root.screenHeight
                                    scale: root.imageScale
                                    transformOrigin: Item.TopLeft
                                    rotation: root.imageRotation

                                    readonly property Item activeNewLayer: root.useSharedProvider ? root.sharedProvider.newLayer : (localLayers.item ? localLayers.item.newLayer : null)
                                    readonly property Item activeOldLayer: root.needsOldLayer ? (root.useSharedProvider ? root.sharedProvider.oldLayer : (localLayers.item ? localLayers.item.oldLayer : null)) : activeNewLayer
                                    property variant oldTex: activeOldLayer
                                    property variant newTex: activeNewLayer
                                    property vector2d itemSize: Qt.vector2d(width, height)
                                    property real progress: root.engine ? (root.engine.isPreloading ? -1.0 : root.engine.transitionProgress) : 1.0
                                    property real transitionType: root.engine ? root.engine.activeTransitionType : 0
                                    property vector2d origin: Qt.vector2d(root.engine ? root.engine.transitionOriginX : 0.5, root.engine ? root.engine.transitionOriginY : 0.5)
                                    property vector4d params: Qt.vector4d(root.engine ? (root.engine.activeTransitionType === 8 ? root.engine.hexSize : (root.engine.wipeIsVertical ? 1.0 : 0.0)) : 0.0, root.engine ? root.engine.swipeDirection : 0, root.engine ? root.engine.transitionSeed : 0.0, 0.0)

                                    fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/transitions/wallpaper_blend.frag.qsb"
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    visible: root.tint > 0
                                    color: Qt.alpha(ThemeBackend.base, root.tint)
                                }
                            }
                        }
                    }
                }

                Item {
                    id: rendered
                    anchors.fill: parent

                    Loader {
                        id: sharedBlurLoader
                        anchors.fill: parent
                        active: !root.liquid && root.useSharedBlur
                        sourceComponent: Component {
                            Item {
                                anchors.fill: parent

                                ShaderEffectSource {
                                    id: sharedCrop
                                    anchors.fill: parent
                                    visible: false
                                    sourceItem: root.parentBlur ? root.parentBlur.blurTexture : null
                                    sourceRect: root.sharedCropRect
                                    live: root.transitioning || root.trackingGeometry || (root.parentBlur !== null && (root.parentBlur.transitioning || root.parentBlur.trackingGeometry))
                                    smooth: true
                                    onSourceItemChanged: if (sourceItem) scheduleUpdate()
                                    onSourceRectChanged: scheduleUpdate()
                                    Component.onCompleted: scheduleUpdate()
                                }

                                Connections {
                                    target: root
                                    function onBlurUpdateNeeded() {
                                        sharedCrop.scheduleUpdate();
                                    }
                                }

                                ShaderEffect {
                                    anchors.fill: parent
                                    property variant src: sharedCrop
                                    property vector2d itemSize: Qt.vector2d(width, height)
                                    property vector4d radii: Qt.vector4d(root.topLeftRadius, root.topRightRadius, root.bottomRightRadius, root.bottomLeftRadius)
                                    property real fillAlpha: Math.min(0.98, ThemeBackend.elementOpacity)
                                    fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/rounded_mask.frag.qsb"
                                }
                            }
                        }
                    }

                    Loader {
                        id: standardBlurLoader
                        anchors.fill: parent
                        active: !root.liquid && !root.useSharedBlur
                        sourceComponent: Component {
                            Item {
                                anchors.fill: parent
                                property alias blurTexture: blurCrop

                                MultiEffect {
                                    id: blurred
                                    x: -root.blurPad
                                    y: -root.blurPad
                                    width: root.width + 2 * root.blurPad
                                    height: root.height + 2 * root.blurPad
                                    visible: false
                                    source: content
                                    autoPaddingEnabled: false
                                    blurEnabled: true
                                    blurMax: 64
                                    blur: Math.min(1.0, root.blurStrength)
                                    blurMultiplier: Math.max(0, root.blurStrength - 1.0)
                                }

                                ShaderEffectSource {
                                    id: blurCrop
                                    anchors.fill: parent
                                    visible: false
                                    sourceItem: blurred
                                    sourceRect: Qt.rect(root.blurPad, root.blurPad, root.width, root.height)
                                    live: root.transitioning || root.trackingGeometry
                                    smooth: true
                                    onSourceItemChanged: if (sourceItem) scheduleUpdate()
                                    onSourceRectChanged: scheduleUpdate()
                                    Component.onCompleted: scheduleUpdate()
                                }

                                Connections {
                                    target: root
                                    function onBlurUpdateNeeded() {
                                        blurCrop.scheduleUpdate();
                                    }
                                }

                                Loader {
                                    anchors.fill: parent
                                    sourceComponent: root.field !== null ? fieldMaskComp : (root.maskItem !== null ? itemMaskComp : roundedMaskComp)
                                }

                                Component {
                                    id: itemMaskComp
                                    MultiEffect {
                                        anchors.fill: parent
                                        source: blurCrop
                                        maskEnabled: true
                                        maskSource: root.maskItem
                                    }
                                }

                                Component {
                                    id: roundedMaskComp
                                    ShaderEffect {
                                        anchors.fill: parent
                                        property variant src: blurCrop
                                        property vector2d itemSize: Qt.vector2d(width, height)
                                        property vector4d radii: Qt.vector4d(root.topLeftRadius, root.topRightRadius, root.bottomRightRadius, root.bottomLeftRadius)
                                        property real fillAlpha: Math.min(0.98, ThemeBackend.elementOpacity)
                                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/rounded_mask.frag.qsb"
                                    }
                                }

                                Component {
                                    id: fieldMaskComp
                                    ShaderEffect {
                                        anchors.fill: parent
                                        property variant src: blurCrop
                                        property vector2d itemSize: Qt.vector2d(width, height)
                                        property real fillAlpha: Math.min(0.98, ThemeBackend.elementOpacity)
                                        property vector2d origin: root.field ? root.field.origin : Qt.vector2d(0, 0)
                                        property real smoothing: root.field ? root.field.smoothing : 0
                                        property real dpr: root.field ? root.field.dpr : 0
                                        property vector4d s0: root.field ? root.field.s0 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d s1: root.field ? root.field.s1 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d s2: root.field ? root.field.s2 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d s3: root.field ? root.field.s3 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d s4: root.field ? root.field.s4 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d s5: root.field ? root.field.s5 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d r0: root.field ? root.field.r0 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d r1: root.field ? root.field.r1 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d r2: root.field ? root.field.r2 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d r3: root.field ? root.field.r3 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d r4: root.field ? root.field.r4 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d r5: root.field ? root.field.r5 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d k0: root.field ? root.field.k0 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d k1: root.field ? root.field.k1 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d o0: root.field ? root.field.o0 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d o1: root.field ? root.field.o1 : Qt.vector4d(0, 0, 0, 0)
                                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/surface_field_tex.frag.qsb"
                                    }
                                }
                            }
                        }
                    }

                    Loader {
                        anchors.fill: parent
                        anchors.margins: -root.glassShadowPad
                        active: root.liquid
                        sourceComponent: Component {
                            LiquidGlass {
                                id: glassEffect
                                anchors.fill: parent
                                src: content
                                glassPad: root.glassShadowPad
                                shadowAmt: root.effectiveShadow
                                topLeftRadius: root.topLeftRadius
                                topRightRadius: root.topRightRadius
                                bottomLeftRadius: root.bottomLeftRadius
                                bottomRightRadius: root.bottomRightRadius
                                tintColor: ThemeBackend.base
                                tintAmount: root.clearVariant
                                    ? Math.max(root.tint, ThemeBackend.glassTinted ? 0.16 : 0.06)
                                    : Math.max(root.tint, ThemeBackend.glassTinted ? 0.26 : 0.10)
                                frost: Math.max(0.5, root.blurStrength * 2.7) * (root.clearVariant ? (ThemeBackend.glassTinted ? 0.9 : 0.6) : (ThemeBackend.glassTinted ? 1.4 : 1.0))
                                rim: root.clearVariant ? Math.max(root.rim, 0.78) : Math.max(root.rim, 0.72)
                                saturation: root.saturation >= 0 ? root.saturation : (root.clearVariant ? 1.28 : 1.32)
                                dispersion: 0.11
                                bezel: root.bezelSize
                                field: root.field
                                sourceRect: (root.glassShadowPad > 0 && root.width > 0 && root.height > 0)
                                    ? Qt.rect(-root.glassShadowPad / root.width, -root.glassShadowPad / root.height, (root.width + root.glassShadowPad * 2) / root.width, (root.height + root.glassShadowPad * 2) / root.height)
                                    : Qt.rect(0, 0, 1, 1)
                                validRect: (root.glassShadowPad > 0 && root.width > 0 && root.height > 0)
                                    ? Qt.rect(
                                        (root.glassShadowPad + root.validRect.x * root.width) / (root.width + root.glassShadowPad * 2),
                                        (root.glassShadowPad + root.validRect.y * root.height) / (root.height + root.glassShadowPad * 2),
                                        (root.validRect.width * root.width) / (root.width + root.glassShadowPad * 2),
                                        (root.validRect.height * root.height) / (root.height + root.glassShadowPad * 2)
                                    )
                                    : root.validRect
                                unpremul: 1
                                clear: (root.clearVariant && !ThemeBackend.glassTinted) ? 1 : 0
                                cursorPos: Qt.point(root.cursorX + root.glassShadowPad, root.cursorY + root.glassShadowPad)
                                hover: root.hoverAmount
                            }
                        }
                    }
                }

                ShaderEffectSource {
                    id: glassTexture
                    anchors.fill: parent
                    sourceItem: (root.liquid && root.consumers > 0) ? rendered : null
                    live: root.liquid && root.consumers > 0
                    hideSource: false
                    mipmap: true
                    visible: false
                    smooth: true
                    format: ShaderEffectSource.RGBA8
                }
            }
        }
    }

    HoverHandler {
        id: pointer
        enabled: root.liquid && root.active
    }

    property real hoverAmount: pointer.hovered ? 1.0 : 0.0
    Behavior on hoverAmount { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

    property real cursorX: width / 2
    property real cursorY: height / 2
    Behavior on cursorX { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    Behavior on cursorY { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

    Connections {
        target: pointer
        function onPointChanged() {
            if (pointer.hovered) {
                root.cursorX = pointer.point.position.x;
                root.cursorY = pointer.point.position.y;
            }
        }
    }
}
