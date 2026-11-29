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
