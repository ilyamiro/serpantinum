import QtQuick
import "../../"

Item {
    id: root

    property bool active: false
    property bool continuous: false
    property bool vertical: false
    property string alignment: "end"
    property int count: 16
    property color color: ThemeBackend.mauve

    property bool mirrored: true
    property real curve: 1.25
    property bool interpolate: true
    property real threshold: 0.03
    property real gamma: 1.15

    property real rise: 1.0
    property real fall: 1.0

    property real maxLength: vertical ? width : height

    property real spacing: 4
    property real minLength: 2
    property real radiusRatio: 0.5
    property real opacityBase: 1.0
    property real opacityRange: 0.0
    property bool edgeFade: false
    property real tintStrength: 0.0
    property real ringRadius: 0.0
    property real ringBarWidth: 4

    property bool previewDemo: false

    property real energy: 0.0

    readonly property int levelCount: Math.max(2, Math.min(128, count))

    readonly property var sourceMap: {
        let n = root.levelCount;
        let srcLen = Spectrum.barCount;
        let half = (n - 1) / 2;
        let ring = root.continuous && root.ringRadius > 0;
        let map = new Array(n);
        for (let i = 0; i < n; i++) {
            let norm = ring ? Math.abs(i - n / 2) / (n / 2) : (root.mirrored ? (half > 0 ? Math.abs(i - half) / half : 0) : i / (n - 1));
            let pos = Math.pow(norm, root.curve) * (srcLen - 1);
            let idx0 = Math.floor(pos);
            map[i] = { idx0: idx0, idx1: Math.min(srcLen - 1, idx0 + 1), frac: root.interpolate ? pos - idx0 : 0 };
        }
        return map;
    }

    readonly property var waveEdge: {
        let n = root.levelCount;
        let edges = new Array(n);
        for (let i = 0; i < n; i++) {
            let edge = Math.min(1.0, Math.sin((i / (n - 1)) * Math.PI) * 2.0);
            edges[i] = edge * edge * (3.0 - 2.0 * edge);
        }
        return edges;
    }

    property var _scratch: ({ map: [], wave: [], cur: [] })

    function _ensureBuf(key, n) {
        let s = root._scratch;
        let buf = s[key];
        if (!buf || buf.length !== n) {
            buf = new Array(n);
            for (let i = 0; i < n; i++) buf[i] = 0.0;
            s[key] = buf;
        }
        return buf;
    }

    function mapLevelsInto(source, out) {
        let map = root.sourceMap;
        let n = map.length;
        if (!source || source.length === 0) {
            for (let i = 0; i < n; i++) out[i] = 0.0;
            return out;
        }

        let threshold = root.threshold;
        let gamma = root.gamma;
        let invRange = threshold < 1.0 ? (1.0 / (1.0 - threshold)) : 1.0;
        for (let i = 0; i < n; i++) {
            let m = map[i];
            let v0 = source[m.idx0] || 0.0;
            let v1 = source[m.idx1] || 0.0;
            let raw = v0 + (v1 - v0) * m.frac;

            let val = raw < threshold ? 0.0 : Math.pow((raw - threshold) * invRange, gamma);
            out[i] = val <= 0.0 ? 0.0 : (val >= 1.0 ? 1.0 : val);
        }
        return out;
    }

    function demoLevelsInto(n, out) {
        let t = Date.now() / 600;
        let floor = root.continuous ? 0.0 : 0.08;
        let denom = n - 1;
        for (let i = 0; i < n; i++) {
            let norm = i / denom;
            let wave1 = Math.sin(norm * Math.PI * 2 + t) * 0.5 + 0.5;
            let wave2 = Math.cos(norm * Math.PI * 3 - t * 0.8) * 0.3 + 0.3;
            let env = Math.sin(norm * Math.PI);
            let val = (wave1 * 0.6 + wave2 * 0.4) * env;
            out[i] = val < floor ? floor : (val > 1.0 ? 1.0 : val);
        }
        return out;
    }

    function shapeWaveInto(levels, out) {
        let edges = root.waveEdge;
        let n = levels.length;
        let ring = root.ringRadius > 0;
        let side = ring ? 0.14 : 0.25;
        let mid = 1.0 - 2.0 * side;
        for (let i = 0; i < n; i++) {
            let prev = i > 0 ? levels[i - 1] : (ring ? levels[n - 1] : levels[i]);
            let next = i < n - 1 ? levels[i + 1] : (ring ? levels[0] : levels[i]);
            out[i] = (prev * side + levels[i] * mid + next * side) * (ring ? 1.0 : edges[i]);
        }
        return out;
    }

    property int demoTick: 0
    Timer {
        interval: 33
        running: root.previewDemo && root.active && root.visible
        repeat: true
        onTriggered: root.demoTick++
    }

    function computeTargets() {
        let n = root.levelCount;
        let buf = _ensureBuf("map", n);
        let source = root.active ? Spectrum.barLevels : null;
        if (root.previewDemo && root.active && (!source || source.every(v => v === 0))) {
            demoLevelsInto(n, buf);
        } else {
            mapLevelsInto(source, buf);
        }
        if (root.continuous) {
            let wbuf = _ensureBuf("wave", n);
            return shapeWaveInto(buf, wbuf).slice();
        }
        return buf.slice();
    }

    property var targets: {
        let _active = root.active;
        let _source = _active ? Spectrum.barLevels : null;
        let _demo = (root.previewDemo && _active) ? root.demoTick : 0;
        let _n = root.levelCount;
        let _cont = root.continuous;
        let _map = root.sourceMap;
        return computeTargets();
    }

    property var currentLevels: []
    property bool settling: false

    onTargetsChanged: settling = true

    function packMatrix(v, o) {
        return Qt.matrix4x4(
            v[o] || 0.0, v[o + 1] || 0.0, v[o + 2] || 0.0, v[o + 3] || 0.0,
            v[o + 4] || 0.0, v[o + 5] || 0.0, v[o + 6] || 0.0, v[o + 7] || 0.0,
            v[o + 8] || 0.0, v[o + 9] || 0.0, v[o + 10] || 0.0, v[o + 11] || 0.0,
            v[o + 12] || 0.0, v[o + 13] || 0.0, v[o + 14] || 0.0, v[o + 15] || 0.0
        );
    }

    function uploadLevels(v) {
        let matrices = Math.ceil(v.length / 16);
        if (matrices > 0) effect.levels0 = packMatrix(v, 0);
        if (matrices > 1) effect.levels1 = packMatrix(v, 16);
        if (matrices > 2) effect.levels2 = packMatrix(v, 32);
        if (matrices > 3) effect.levels3 = packMatrix(v, 48);
        if (matrices > 4) effect.levels4 = packMatrix(v, 64);
        if (matrices > 5) effect.levels5 = packMatrix(v, 80);
        if (matrices > 6) effect.levels6 = packMatrix(v, 96);
        if (matrices > 7) effect.levels7 = packMatrix(v, 112);
    }

    Component.onCompleted: {
        let cur = _ensureBuf("cur", root.levelCount);
        uploadLevels(cur);
        settling = true;
    }

    FrameAnimation {
        id: levelAnimation
        property real pendingTime: 0.0
        running: root.settling && root.visible
        onTriggered: {
            levelAnimation.pendingTime += frameTime;
            if (levelAnimation.pendingTime + frameTime / 2 < 1 / 60) return;
            let elapsed = levelAnimation.pendingTime;
            levelAnimation.pendingTime = 0.0;

            let target = root.targets;
            let n = target.length;
            let cur = root._ensureBuf("cur", n);
            let rise = 1 - Math.pow(1 - root.rise, elapsed / 0.016);
            let fall = 1 - Math.pow(1 - root.fall, elapsed / 0.016);
            let moving = false;
            let sum = 0.0;

            for (let i = 0; i < n; i++) {
                let t = target[i];
                let c = cur[i];
                if (Math.abs(t - c) > 0.001) {
                    c += (t - c) * (t > c ? rise : fall);
                    moving = true;
                } else {
                    c = t;
                }
                cur[i] = c;
                sum += c;
            }

            root.currentLevels = cur.slice();
            root.energy = n > 0 ? sum / n : 0.0;
            root.uploadLevels(cur);
            if (!moving) root.settling = false;
        }
    }

    ShaderEffect {
        id: effect
        anchors.fill: parent

        property matrix4x4 levels0
        property matrix4x4 levels1
        property matrix4x4 levels2
        property matrix4x4 levels3
        property matrix4x4 levels4
        property matrix4x4 levels5
        property matrix4x4 levels6
        property matrix4x4 levels7
        property color color: root.color
        property vector2d itemSize: Qt.vector2d(width, height)
        property real count: root.levelCount
        property real vertical: root.vertical ? 1.0 : 0.0
        property real alignment: root.alignment === "start" ? 0.0 : (root.alignment === "center" ? 1.0 : 2.0)
        property real maxLength: root.maxLength
        property real spacing: root.spacing
        property real minLength: root.minLength
        property real radiusRatio: root.radiusRatio
        property real opacityBase: root.opacityBase
        property real opacityRange: root.opacityRange
        property real edgeFade: root.edgeFade ? 1.0 : 0.0
        property real ringRadius: root.ringRadius
        property real ringBarWidth: root.ringBarWidth
        property real tintStrength: root.tintStrength

        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/audio/" + (root.continuous ? (root.ringRadius > 0 ? "visualizer_ring_wave" : "visualizer_wave") : "visualizer_bars") + ".frag.qsb"
    }
}
