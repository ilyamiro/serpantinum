import QtQuick
import "../../../"
import "../../../reusables"

Canvas {
    id: santaHat
    property real u: 1
    property bool swaying: false
    property real baseRotation: 17
    width: 28 * u
    height: 24 * u
    transformOrigin: Item.Bottom
    FestiveTimeline {
        id: swayTimeline
        running: santaHat.swaying && santaHat.visible
    }
    readonly property real sway: swayTimeline.elapsed < 1.9
        ? 0.5 - 0.5 * Math.cos(Math.PI * swayTimeline.elapsed / 1.9)
        : Math.cos(Math.PI * (swayTimeline.elapsed - 1.9) / 1.9)
    rotation: baseRotation + sway * 4
    property color felt: Festive.red
    onUChanged: requestPaint()
    onFeltChanged: requestPaint()
    onPaint: {
        let ctx = getContext("2d");
        ctx.reset();
        ctx.scale(u, u);
        let g = ctx.createLinearGradient(4, 4, 22, 18);
        g.addColorStop(0, Qt.lighter(felt, 1.25));
        g.addColorStop(1, Qt.darker(felt, 1.45));
        ctx.beginPath();
        ctx.moveTo(4.5, 18);
        ctx.bezierCurveTo(5, 9, 11, 2.5, 22.5, 4.2);
        ctx.bezierCurveTo(19.5, 7.5, 19.6, 12, 22.5, 18);
        ctx.closePath();
        ctx.fillStyle = g;
        ctx.fill();
        ctx.strokeStyle = Qt.darker(felt, 1.9);
        ctx.lineWidth = 0.6;
        ctx.stroke();
        ctx.beginPath();
        ctx.moveTo(9, 15);
        ctx.bezierCurveTo(10, 10, 13.5, 7, 18.5, 6.2);
        ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.22);
        ctx.lineWidth = 1.1;
        ctx.stroke();
        function fluff(x, y, rad) {
            let fg = ctx.createRadialGradient(x - rad * 0.3, y - rad * 0.35, rad * 0.1, x, y, rad);
            fg.addColorStop(0, "#ffffff");
            fg.addColorStop(1, "#d6e0ef");
            ctx.beginPath();
            ctx.arc(x, y, rad, 0, Math.PI * 2);
            ctx.fillStyle = fg;
            ctx.fill();
        }
        let puffs = [[4.5, 19.2, 2.9], [8.2, 19.8, 3.0], [12, 20, 3.1], [15.8, 19.9, 3.0], [19.6, 19.6, 2.9], [23, 19, 2.7]];
        for (let i = 0; i < puffs.length; i++) fluff(puffs[i][0], puffs[i][1], puffs[i][2]);
        fluff(23.2, 4.4, 3.4);
    }
}
