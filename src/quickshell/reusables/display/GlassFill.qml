import QtQuick
import "../../"
import "../"

Item {
    id: root

    property real radius: 0
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    property string role: "auto"
    property color tintColor: ThemeBackend.base
    property real tintAmount: 0.35
    property real frost: 0
    property real rim: 0.85
    property real saturation: 1.0
    property real thickness: -1
    property real tintStrength: 0.5
    property real shadow: 0
    property real press: 0
    property real pulse: 0

    property bool allowed: true
    property bool lens: false
    property real lensAmount: 0
    property real lensMotion: 0
    property Item backdropOverride: null
    property bool pill: true
    property real lensTint: 0
    property Item backdropOwner: null
    readonly property bool lensReady: lensLoader.item !== null && lensLoader.item.ready
    readonly property real lensPad: !pill && shadow > 0.01 ? 16 : 0

    function findBackdrop() {
        if (root.backdropOverride) {
            root.backdropOwner = null;
            return root.backdropOverride;
        }
        let e = root.parent;
        let d = 0;
        while (e && d < 48) {
            if (e.glassBackdropItem !== undefined) {
                root.backdropOwner = e;
                return e.glassBackdropItem;
            }
            e = e.parent;
            d++;
        }
        root.backdropOwner = null;
        let a = root.parent;
        d = 0;
        while (a && d < 32) {
            const kids = a.children;
            if (kids) {
                for (let i = 0; i < kids.length; i++) {
                    if (kids[i] && kids[i].isGlassBackdrop === true && kids[i].surfaceEnabled !== false) return kids[i];
                }
            }
            a = a.parent;
            d++;
        }
        a = root.parent;
        d = 0;
        while (a && d < 32) {
            const kids = a.children;
            if (kids) {
                for (let i = 0; i < kids.length; i++) {
                    const sub = kids[i] ? kids[i].children : null;
                    if (!sub) continue;
                    for (let j = 0; j < sub.length; j++) {
                        if (sub[j] && sub[j].isGlassBackdrop === true && sub[j].surfaceEnabled !== false) return sub[j];
                    }
                }
            }
            a = a.parent;
            d++;
        }
        return null;
    }

    readonly property bool active: ThemeBackend.liquidGlass && allowed && tintColor.a > 0.02 && visible && width > 0 && height > 0
    readonly property bool isAccent: role === "accent" || (role === "auto" && !ThemeBackend.isNeutralColor(tintColor))
    readonly property color resolvedAccent: isAccent ? ThemeBackend.glassAccentColor(tintColor) : tintColor
    readonly property real interaction: Math.max(0, Math.min(1, press + pulse * 0.45))
    readonly property real roleCode: {
        if (role === "thumb") return 4.0;
        if (role === "well") return 3.0;
        if (isAccent) return 2.0;
        if (role === "segment") return 1.0;
        if (role === "elevated") return 1.0;
        return 0.0;
    }
    readonly property real effectiveShadow: role === "thumb" ? (shadow > 0 ? Math.min(1.0, shadow) : 0.90) : 0.0
    readonly property real pad: effectiveShadow > 0.01 ? 5 : 0

    readonly property color computedFill: {
        if (!active) return "transparent";
        if (role === "well") {
            const w = ThemeBackend.glassWell;
            const boost = interaction * (ThemeBackend.isLightTheme ? 0.035 : 0.06);
            return Qt.rgba(w.r, w.g, w.b, Math.min(0.42, w.a + boost));
        }
        if (role === "thumb") {
            const a = ThemeBackend.isLightTheme ? 0.96 : (ThemeBackend.glassTinted ? 0.96 : 0.94);
            return Qt.rgba(1, 1, 1, Math.min(0.99, a + interaction * 0.04));
        }
        if (role === "segment") {
            const a = ThemeBackend.isLightTheme
                ? (ThemeBackend.glassTinted ? 0.90 : 0.85)
                : (ThemeBackend.glassTinted ? 0.24 : 0.18);
            const boost = interaction * (ThemeBackend.isLightTheme ? 0.03 : 0.025);
            return Qt.rgba(1, 1, 1, Math.min(ThemeBackend.isLightTheme ? 0.94 : 0.28, a + boost));
        }
        if (role === "hover") {
            const base = ThemeBackend.glassPlatterHover;
            return Qt.rgba(base.r, base.g, base.b, Math.min(0.90, base.a + interaction * 0.06));
        }
        if (isAccent) {
            const cap = ThemeBackend.glassTinted ? 0.95 : 0.90;
            const a = Math.min(cap, Math.max(0.76, tintAmount * 1.7 + interaction * 0.10)) * Math.min(1, tintColor.a);
            return Qt.rgba(resolvedAccent.r, resolvedAccent.g, resolvedAccent.b, a);
        }
        const elevated = role === "elevated";
        const base = elevated ? ThemeBackend.glassPlatterElevated : ThemeBackend.glassPlatter;
        const boost = interaction * (ThemeBackend.isLightTheme ? 0.12 : 0.09);
        return Qt.rgba(base.r, base.g, base.b, Math.min(0.92, base.a + boost));
    }

    Loader {
        id: lensLoader
        anchors.fill: parent
        active: root.active && root.lens && root.lensAmount > 0.01
        visible: active
        opacity: Math.min(1, root.lensAmount)
        sourceComponent: lensRuntimeComp
    }

    Loader {
        anchors.centerIn: parent
        width: root.width + root.pad * 2
        height: root.height + root.pad * 2
        active: root.active && root.pill
        visible: active
        sourceComponent: pillShaderComp
    }

    Component {
        id: pillShaderComp

        ShaderEffect {
            anchors.fill: parent
            property vector2d itemSize: Qt.vector2d(width, height)
            property vector4d radii: Qt.vector4d(root.topLeftRadius, root.topRightRadius, root.bottomRightRadius, root.bottomLeftRadius)
            property color fillColor: root.computedFill
            property vector4d params: Qt.vector4d(root.roleCode, ThemeBackend.isLightTheme ? 1.0 : 0.0, root.interaction, root.rim)
            property vector4d opt: Qt.vector4d(root.effectiveShadow, root.pad, Math.max(4, Math.min(12, Math.min(root.width, root.height) * 0.30)), ThemeBackend.glassTinted ? 1.0 : 0.0)
            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/glass_pill.frag.qsb"
        }
    }

    Component {
        id: lensRuntimeComp

        Item {
            id: rt
            anchors.fill: parent

            property Item backdrop: null
            property Item registeredBackdrop: null
            property int resolveAttempts: 0
            readonly property bool ready: backdrop !== null && backdrop.active && backdrop.texture !== null

            function resolve() {
                rt.backdrop = root.findBackdrop();
            }

            function register() {
                unregister();
                if (rt.ready) {
                    rt.backdrop.consumers++;
                    rt.registeredBackdrop = rt.backdrop;
                }
            }

            function unregister() {
                if (rt.registeredBackdrop) {
                    rt.registeredBackdrop.consumers--;
                    rt.registeredBackdrop = null;
                }
            }

            Connections {
                target: root.backdropOwner
                ignoreUnknownSignals: true
                function onGlassBackdropItemChanged() { rt.resolve(); }
            }

            Connections {
                target: root
                function onBackdropOverrideChanged() { rt.resolve(); }
                function onParentChanged() {
                    rt.resolve();
                    rt.watchAncestors();
                }
                function onWidthChanged() { rt.refresh(); }
                function onHeightChanged() { rt.refresh(); }
                function onXChanged() { rt.refresh(); }
                function onYChanged() { rt.refresh(); }
            }

            Timer {
                interval: 450
                repeat: true
                running: !rt.ready && rt.resolveAttempts < 24
                onTriggered: {
                    rt.resolveAttempts++;
                    rt.resolve();
                }
            }

            onReadyChanged: {
                register();
                refresh(true);
            }
            onBackdropChanged: {
                register();
                watchAncestors();
                refresh(true);
            }
            Component.onCompleted: resolve()
            Component.onDestruction: {
                unwatchAncestors();
                unregister();
            }

            property var watchedAncestors: []
            property var ancestorPoke: null
            readonly property var ancestorSignals: ["xChanged", "yChanged", "scaleChanged", "rotationChanged"]

            function unwatchAncestors() {
                const list = rt.watchedAncestors;
                const fn = rt.ancestorPoke;
                for (let i = 0; i < list.length; i++) {
                    const e = list[i];
                    if (!e) continue;
                    for (let j = 0; j < rt.ancestorSignals.length; j++) {
                        try { e[rt.ancestorSignals[j]].disconnect(fn); } catch (err) {}
                    }
                }
                rt.watchedAncestors = [];
            }

            function watchAncestors() {
                unwatchAncestors();
                const bd = rt.backdrop;
                if (!bd) return;
                if (!rt.ancestorPoke) rt.ancestorPoke = () => rt.refresh();
                const fn = rt.ancestorPoke;
                const shared = [];
                let b = bd;
                let d = 0;
                while (b && d < 64) {
                    shared.push(b);
                    b = b.parent;
                    d++;
                }
                const list = [];
                let e = root.parent;
                d = 0;
                while (e && d < 64 && shared.indexOf(e) < 0) {
                    for (let j = 0; j < rt.ancestorSignals.length; j++) {
                        const sig = e[rt.ancestorSignals[j]];
                        if (sig && sig.connect) sig.connect(fn);
                    }
                    list.push(e);
                    e = e.parent;
                    d++;
                }
                rt.watchedAncestors = list;
            }

            property int turns: 0
            property rect frameRect: Qt.rect(0, 0, 1, 1)
            property var sig: [0, 0, 0, 0, 0, 0, -1, 0, 0, 0]

            function refresh(force) {
                const bd = rt.backdrop;
                if (!rt.ready || !bd) return;
                const p0 = bd.mapFromItem(root, 0, 0);
                const p1 = bd.mapFromItem(root, 1, 0);
                const p2 = bd.mapFromItem(root, 0, 1);
                const s = rt.sig;
                const rw = root.width;
                const rh = root.height;
                const bdw = bd.width;
                const bdh = bd.height;
                if (!force && p0.x === s[0] && p0.y === s[1] && p1.x === s[2] && p1.y === s[3] && p2.x === s[4] && p2.y === s[5]
                        && rw === s[6] && rh === s[7] && bdw === s[8] && bdh === s[9]) return;
                s[0] = p0.x; s[1] = p0.y; s[2] = p1.x; s[3] = p1.y; s[4] = p2.x; s[5] = p2.y;
                s[6] = rw; s[7] = rh; s[8] = bdw; s[9] = bdh;
                const bw = Math.max(1, bdw);
                const bh = Math.max(1, bdh);
                const angle = Math.atan2(p1.y - p0.y, p1.x - p0.x) * 180 / Math.PI;
                const t = (((-Math.round(angle / 90)) % 4) + 4) % 4;
                if (t !== rt.turns) rt.turns = t;
                const fa = bd.mapFromItem(lensFrame, 0, 0);
                const fb = bd.mapFromItem(lensFrame, lensFrame.width, lensFrame.height);
                const nx = Math.min(fa.x, fb.x) / bw;
                const ny = Math.min(fa.y, fb.y) / bh;
                const nw = Math.abs(fb.x - fa.x) / bw;
                const nh = Math.abs(fb.y - fa.y) / bh;
                const fr = rt.frameRect;
                rt.bump((Math.abs(nx + nw * 0.5 - fr.x - fr.width * 0.5) * bw + Math.abs(ny + nh * 0.5 - fr.y - fr.height * 0.5) * bh));
                rt.frameRect = Qt.rect(nx, ny, nw, nh);
            }

            Connections {
                target: rt.backdrop
                ignoreUnknownSignals: true
                function onFrameChanged() { rt.refresh(); }
            }

            function cornerRadius(i) {
                const r = [root.topLeftRadius, root.topRightRadius, root.bottomRightRadius, root.bottomLeftRadius];
                return r[(i + rt.turns) % 4];
            }

            property real motion: 0
            property bool armed: false
            property int armFrames: 0

            FrameAnimation {
                running: rt.ready && !rt.armed
                onTriggered: {
                    if (++rt.armFrames >= 3) rt.armed = true;
                }
            }

            function bump(distance) {
                if (!rt.ready || !rt.armed || distance < 0.05) return;
                rt.motion = Math.min(1, rt.motion + Math.min(60, distance) / 36);
                if (!motionDecay.running) motionDecay.start();
            }

            FrameAnimation {
                id: motionDecay
                onTriggered: {
                    rt.motion *= Math.pow(0.91, frameTime / 0.016);
                    if (rt.motion < 0.004) {
                        rt.motion = 0;
                        stop();
                    }
                }
            }

            Loader {
                id: lensFrame
                anchors.centerIn: parent
                width: (rt.turns % 2 === 0 ? root.width : root.height) + root.lensPad * 2
                height: (rt.turns % 2 === 0 ? root.height : root.width) + root.lensPad * 2
                rotation: rt.turns * 90
                visible: rt.ready
                active: rt.ready
                sourceComponent: Component {
                    LiquidGlass {
                        anchors.fill: parent
                        src: rt.backdrop ? rt.backdrop.texture : null
                        sourceRect: rt.frameRect
                        unpremul: 1
                        glassPad: root.lensPad
                        shadowAmt: root.lensPad > 0 ? root.shadow : 0
                        clear: root.lensTint > 0 ? 0 : 1
                        tintColor: root.lensTint > 0 ? root.tintColor : ThemeBackend.base
                        tintAmount: root.lensTint
                        topLeftRadius: rt.cornerRadius(0)
                        topRightRadius: rt.cornerRadius(1)
                        bottomRightRadius: rt.cornerRadius(2)
                        bottomLeftRadius: rt.cornerRadius(3)
                        bezel: Math.max(3, Math.min(10, Math.min(root.width, root.height) * 0.24))
                        thickness: bezel * 0.6
                        ior: 1.3
                        frost: root.frost > 0 ? root.frost : 0.3
                        dispersion: 0.03
                        rim: 0.35
                        saturation: 1.1
                        energy: root.interaction
                        motion: Math.max(rt.motion, root.lensMotion)
                    }
                }
            }
        }
    }
}
