pragma Singleton
import QtQuick
import Quickshell
import "../../"

Singleton {
    id: root

    readonly property bool decorations: !!(Config.rawSettings && Config.rawSettings.theme && Config.rawSettings.theme.christmasDecorations === true)

    function festive(c, targetHue, sat, val) {
        let h = c.hsvHue;
        if (h < 0) h = targetHue;
        let d = targetHue - h;
        if (d > 0.5) d -= 1;
        else if (d < -0.5) d += 1;
        return Qt.hsva((h + d * 0.85 + 1) % 1, sat, val, 1.0);
    }

    function sparkleTwinkle(ms, period) {
        let p = Math.max(1, period);
        let c = ms % (p * 3);
        let ease = x => 0.5 - 0.5 * Math.cos(Math.PI * x);
        if (c < p) return 0.25 + 0.75 * ease(c / p);
        if (c < p * 2) return 1.0 - 0.75 * ease((c - p) / p);
        return 0.25;
    }

    function ease(kind, x) {
        if (kind === 1) return 0.5 - 0.5 * Math.cos(Math.PI * x);
        if (kind === 2) {
            let t = x - 1;
            return t * t * (2.70158 * t + 1.70158) + 1;
        }
        if (kind === 3) return x * x * x;
        return x;
    }

    function sequence(ms, start, segs) {
        let total = 0;
        let last = start;
        for (let i = 0; i < segs.length; i++) {
            total += segs[i][1];
            if (segs[i][0] !== null) last = segs[i][0];
        }
        if (total <= 0) return last;
        let t = ms;
        let from = start;
        if (t >= total) {
            t = t % total;
            from = last;
        }
        for (let i = 0; i < segs.length; i++) {
            let sg = segs[i];
            if (t < sg[1]) return sg[0] === null ? from : from + (sg[0] - from) * ease(sg[2] || 0, t / sg[1]);
            t -= sg[1];
            if (sg[0] !== null) from = sg[0];
        }
        return from;
    }

    function rng(seed) {
        let st = seed % 2147483647;
        if (st <= 0) st += 2147483646;
        return function() {
            st = st * 16807 % 2147483647;
            return (st - 1) / 2147483646;
        };
    }

    readonly property color red: festive(ThemeBackend.red, 0.99, 0.82, 0.86)
    readonly property color green: festive(ThemeBackend.green, 0.36, 0.78, 0.6)
    readonly property color gold: festive(ThemeBackend.yellow, 0.125, 0.72, 0.98)
    readonly property color blue: festive(ThemeBackend.blue, 0.58, 0.6, 0.98)
    readonly property color snow: "#fbfdff"
    readonly property color snowShade: "#c9d8ee"
    readonly property color cream: "#fff7ef"
}
