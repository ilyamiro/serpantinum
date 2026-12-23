import QtQuick
import "../../"
import "../"
import "glassNesting.js" as Nesting

Item {
    id: root

    property real radius: 0
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    property color tintColor: ThemeBackend.base
    property real tintAmount: 0.35
    property real frost: 2.2
    property real rim: 0.45
    property real saturation: 1.0
    property real thickness: -1
    property real tintStrength: 0.5
    property real shadow: 0
    property real press: 0
    property real pulse: 0
    readonly property real pad: shadow > 0 ? 12 : 0

    readonly property bool isGlassFill: true
    property bool allowed: true
    property bool forceClear: false
    property bool forceOpaque: false
    property bool followBackdropHover: true
    property Item backdropOverride: null

    property bool completed: false
    readonly property bool wantRuntime: completed && ThemeBackend.liquidGlass && allowed && tintColor.a > 0.02 && visible && width > 0 && height > 0
    readonly property bool active: runtimeLoader.item !== null && runtimeLoader.item.ready
    readonly property int nestLevel: runtimeLoader.item ? runtimeLoader.item.nestLevel : 0
    readonly property Item backdrop: runtimeLoader.item ? runtimeLoader.item.backdrop : null

    Component.onCompleted: completed = true

    Loader {
        id: runtimeLoader
        anchors.fill: parent
        active: root.wantRuntime
        visible: active
        sourceComponent: glassRuntimeComp
    }

    Component {
        id: glassRuntimeComp

        Item {
            id: rt
            anchors.fill: parent

            property int nestLevel: 0
            readonly property real nest: Math.min(1, nestLevel * 0.5)
            property Item backdrop: null
            property Item registeredBackdrop: null
            property Item explicitOwner: null
            property int resolveAttempts: 0
            readonly property bool ready: backdrop !== null && backdrop.active

            function findBackdrop() {
                if (root.backdropOverride) {
                    rt.explicitOwner = null;
                    return root.backdropOverride;
                }
                let e = root.parent;
                let d = 0;
                while (e && d < 48) {
                    if (e.glassBackdropItem !== undefined) {
                        rt.explicitOwner = e;
                        return e.glassBackdropItem;
                    }
                    e = e.parent;
                    d++;
                }
                rt.explicitOwner = null;
                let a = root.parent;
                let depth = 0;
                while (a && depth < 32) {
                    const kids = a.children;
                    if (kids) {
                        for (let i = 0; i < kids.length; i++) {
                            if (kids[i] && kids[i].isGlassBackdrop === true && kids[i].surfaceEnabled !== false) return kids[i];
                        }
                    }
                    a = a.parent;
                    depth++;
                }
                a = root.parent;
                depth = 0;
                while (a && depth < 32) {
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
                    depth++;
                }
                return null;
            }

            function updateNest() {
                rt.nestLevel = Nesting.nestLevel(root, rt.backdrop ? rt.backdrop.parent : null, false);
            }

            function resolve() {
                rt.backdrop = rt.findBackdrop();
                rt.updateNest();
            }

            function register() {
                unregister();
                if (rt.ready && rt.backdrop) {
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
                target: rt.explicitOwner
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
                function onFollowBackdropHoverChanged() { rt.refresh(true); }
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
                rectPrimed = false;
                armed = false;
                armFrames = 0;
                if (ready) updateNest();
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

            property rect sampleRect: Qt.rect(0, 0, 1, 1)
            property int turns: 0
            property rect frameRect: Qt.rect(0, 0, 1, 1)
            property point frameCursor: Qt.point(0, 0)
            property var sig: [0, 0, 0, 0, 0, 0, -1, 0, 0, 0, 0, 0, 0]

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
                const pad = root.pad;
                const geomChanged = force || p0.x !== s[0] || p0.y !== s[1] || p1.x !== s[2] || p1.y !== s[3] || p2.x !== s[4] || p2.y !== s[5]
                        || rw !== s[6] || rh !== s[7] || bdw !== s[8] || bdh !== s[9] || pad !== s[12];
                const trackCursor = root.followBackdropHover;
                const cx = trackCursor ? bd.cursorX : 0;
                const cy = trackCursor ? bd.cursorY : 0;
                const cursorChanged = force || (trackCursor && (cx !== s[10] || cy !== s[11]));
                if (!geomChanged && !cursorChanged) return;
                if (geomChanged) {
                    s[0] = p0.x; s[1] = p0.y; s[2] = p1.x; s[3] = p1.y; s[4] = p2.x; s[5] = p2.y;
                    s[6] = rw; s[7] = rh; s[8] = bdw; s[9] = bdh; s[12] = pad;
                    const bw = Math.max(1, bdw);
                    const bh = Math.max(1, bdh);
                    const angle = Math.atan2(p1.y - p0.y, p1.x - p0.x) * 180 / Math.PI;
                    const t = (((-Math.round(angle / 90)) % 4) + 4) % 4;
                    if (t !== rt.turns) rt.turns = t;
                    const a = bd.mapFromItem(root, -pad, -pad);
                    const b = bd.mapFromItem(root, rw + pad, rh + pad);
                    rt.sampleRect = Qt.rect(a.x / bw, a.y / bh, (b.x - a.x) / bw, (b.y - a.y) / bh);
                    const fa = bd.mapFromItem(glassFrame, 0, 0);
                    const fb = bd.mapFromItem(glassFrame, glassFrame.width, glassFrame.height);
                    rt.frameRect = Qt.rect(Math.min(fa.x, fb.x) / bw, Math.min(fa.y, fb.y) / bh, Math.abs(fb.x - fa.x) / bw, Math.abs(fb.y - fa.y) / bh);
                }
                if (geomChanged || cursorChanged) {
                    s[10] = cx; s[11] = cy;
                    if (trackCursor) {
                        const c = glassFrame.mapFromItem(bd, cx, cy);
                        rt.frameCursor = Qt.point(c.x, c.y);
                    }
                }
            }

            Connections {
                target: rt.backdrop
                ignoreUnknownSignals: true
                function onFrameChanged() { rt.refresh(); }
                function onCursorXChanged() { if (root.followBackdropHover) rt.refresh(); }
                function onCursorYChanged() { if (root.followBackdropHover) rt.refresh(); }
            }

            function cornerRadius(i) {
                const r = [root.topLeftRadius, root.topRightRadius, root.bottomRightRadius, root.bottomLeftRadius];
                return r[(i + rt.turns) % 4];
            }

            property real motion: 0
            property point lastCenter: Qt.point(0, 0)
            property size lastSize: Qt.size(0, 0)
            property bool rectPrimed: false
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
                rt.motion = Math.min(1, rt.motion + distance / 36);
                if (!motionDecay.running) motionDecay.start();
            }

            onSampleRectChanged: {
                if (!rt.ready || !rt.backdrop) return;
                const bw = rt.backdrop.width;
                const bh = rt.backdrop.height;
                const cx = (sampleRect.x + sampleRect.width * 0.5) * bw;
                const cy = (sampleRect.y + sampleRect.height * 0.5) * bh;
                const sw = sampleRect.width * bw;
                const sh = sampleRect.height * bh;
                const d = Math.abs(cx - lastCenter.x) + Math.abs(cy - lastCenter.y) + Math.abs(sw - lastSize.width) * 0.5 + Math.abs(sh - lastSize.height) * 0.5;
                lastCenter = Qt.point(cx, cy);
                lastSize = Qt.size(sw, sh);
                if (!rectPrimed) {
                    rectPrimed = true;
                    return;
                }
                bump(Math.min(60, d));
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
                id: glassFrame
                anchors.centerIn: parent
                width: (rt.turns % 2 === 0 ? root.width : root.height) + root.pad * 2
                height: (rt.turns % 2 === 0 ? root.height : root.width) + root.pad * 2
                rotation: rt.turns * 90
                visible: rt.ready
                active: rt.ready
                sourceComponent: liquidGlassComp
            }

            Component {
                id: liquidGlassComp
                LiquidGlass {
                    anchors.fill: parent
                    glassPad: root.pad
                    shadowAmt: root.shadow * (1 - 0.6 * rt.nest)
                    nest: rt.nest
                    morph: 0
                    dispersion: 0.02
                    clear: root.forceOpaque ? 0 : ((root.forceClear || rt.nestLevel >= 1) ? 1 : 0)
                    energy: Math.min(1, root.press + root.pulse)
                    motion: rt.motion
                    src: rt.backdrop ? rt.backdrop.texture : null
                    topLeftRadius: rt.cornerRadius(0)
                    topRightRadius: rt.cornerRadius(1)
                    bottomRightRadius: rt.cornerRadius(2)
                    bottomLeftRadius: rt.cornerRadius(3)
                    tintColor: root.tintColor
                    tintAmount: root.tintAmount * root.tintStrength * (1 - 0.5 * rt.nest)
                    frost: rt.nestLevel >= 1 ? Math.min(root.frost, 1.0) : root.frost
                    rim: root.rim * (1 - 0.35 * rt.nest)
                    saturation: 1 + (root.saturation - 1) * (1 - rt.nest)
                    bezel: Math.max(3, Math.min(14, Math.min(root.width, root.height) * 0.28))
                    thickness: root.thickness >= 0 ? root.thickness : bezel * 0.8
                    sourceRect: rt.frameRect
                    cursorPos: rt.frameCursor
                    hover: (rt.backdrop && root.followBackdropHover) ? rt.backdrop.hoverAmount : 0
                }
            }
        }
    }
}
