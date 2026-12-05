// Liquid glass for any glyph shapes on the desktop (Convx x Apple style).
// Give it `maskSource`: a hidden, layer-enabled Item with the shapes drawn in opaque white,
// sized exactly like this item. The glass refracts the wallpaper that sits behind the widget.
import QtQuick
import QtQuick.Effects
import Quickshell
import "../../../"

Item {
    id: root

    property Item maskSource: null
    property real stroke: 30

    // look (tuned for strokes ~30-40px; scale with stroke)
    property real band: Math.max(6, stroke * 0.48)
    property real amount: Math.max(5, stroke * 0.42)
    property real ca: 0.3
    property real frost: 0.03
    property real smoke: 0.0
    property real saturation: 1.5
    property real rimA: 0.7
    property real spec: 0.35
    property real shadowOpacity: 0.32

    // ---- where this item sits on the screen, so the wallpaper lines up behind it ----
    readonly property var hostWindow: QsWindow.window
    readonly property var hostScreen: hostWindow ? hostWindow.screen : null
    readonly property string screenName: hostScreen && hostScreen.name ? hostScreen.name : ""
    readonly property real screenW: hostScreen ? hostScreen.width : 1920
    readonly property real screenH: hostScreen ? hostScreen.height : 1080
    readonly property var engine: Wallpaper.engines[screenName] || null

    property real imageX: 0
    property real imageY: 0
    property real imageScale: 1
    property real imageRotation: 0

    // same source choice as WallpaperBlur: active engine layer, video layers via their snapshot
    function layerSource(slot) {
        const e = root.engine;
        if (!e) {
            const p = Wallpaper.getWallpaperPath(root.screenName);
            return p ? (p.startsWith("file://") ? p : "file://" + p) : "";
        }
        if (slot === 0) {
            if (e.isVideoA) return e.snapReadyA ? "file://" + e.layerSnapshotPathA + "?rev=" + e.snapRevA : "";
            return e.pathA !== "" ? "file://" + e.pathA : "";
        }
        if (e.isVideoB) return e.snapReadyB ? "file://" + e.layerSnapshotPathB + "?rev=" + e.snapRevB : "";
        return e.pathB !== "" ? "file://" + e.pathB : "";
    }
    readonly property string wallSource: layerSource(engine ? engine.activeLayer : 0)

    // widget windows are top/left anchored layer-shell surfaces positioned by margins
    function refreshGeometry() {
        const w = root.hostWindow;
        if (!root.hostScreen) return;
        let wx = 0, wy = 0;
        if (w && w.anchors && w.margins) {
            if (w.anchors.left) wx = w.margins.left;
            else if (w.anchors.right) wx = root.screenW - w.width - w.margins.right;
            if (w.anchors.top) wy = w.margins.top;
            else if (w.anchors.bottom) wy = root.screenH - w.height - w.margins.bottom;
        }
        const p0 = root.mapFromItem(null, -wx, -wy);
        const p1 = root.mapFromItem(null, 1 - wx, -wy);
        const dx = p1.x - p0.x, dy = p1.y - p0.y;
        const len = Math.sqrt(dx * dx + dy * dy);
        if (!isFinite(len) || len <= 0) return;
        root.imageX = p0.x;
        root.imageY = p0.y;
        root.imageScale = len;
        root.imageRotation = Math.atan2(dy, dx) * 180 / Math.PI;
    }

    Timer {
        // cheap: only moves the wallpaper copy when the widget moves (drag in the redactor animates margins)
        interval: 120
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshGeometry()
    }
    onWidthChanged: refreshGeometry()
    onHeightChanged: refreshGeometry()

    // wallpaper exactly as it sits behind this item
    Item {
        id: bgLayer
        anchors.fill: parent
        visible: false
        clip: true
        layer.enabled: true
        layer.smooth: true

        Image {
            x: root.imageX
            y: root.imageY
            width: root.screenW
            height: root.screenH
            scale: root.imageScale
            rotation: root.imageRotation
            transformOrigin: Item.TopLeft
            source: root.wallSource
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(root.screenW, root.screenH)
            asynchronous: true
            cache: true
            smooth: true
        }
    }

    // bevel height: blurred glyph coverage gives the edge normal and the depth inside the stroke
    MultiEffect {
        id: heightMap
        anchors.fill: parent
        visible: false
        source: root.maskSource
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: Math.max(8, Math.round(root.stroke * 0.75))
        blur: 1.0
        layer.enabled: true
        layer.smooth: true
    }

    // soft contact shadow so the glass lifts off the wallpaper
    MultiEffect {
        anchors.fill: parent
        anchors.topMargin: root.stroke * 0.10
        anchors.bottomMargin: -root.stroke * 0.10
        source: root.maskSource
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: Math.max(8, Math.round(root.stroke * 0.6))
        blur: 1.0
        colorization: 1.0
        colorizationColor: "black"
        opacity: root.shadowOpacity
    }

    ShaderEffect {
        anchors.fill: parent
        property variant bg: bgLayer
        property variant mask: root.maskSource
        property variant heightTex: heightMap
        property vector2d itemSize: Qt.vector2d(width, height)
        property real band: root.band
        property real amount: root.amount
        property real ca: root.ca
        property real frost: root.frost
        property real smoke: root.smoke
        property real sat: root.saturation
        property real rimA: root.rimA
        property real spec: root.spec
        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/clock_liquid_glass.frag.qsb"
    }
}
