import QtQuick
import QtQuick.Effects
import QtQuick.Window
import "../../"

Item {
    id: root

    property string hours: ""
    property string minutes: ""
    property real pixelSize: 40
    property real fitWidth: 0
    property real fitHeight: 0
    property color colorA: ThemeBackend.onSurface ?? ThemeBackend.text
    property color colorB: ThemeBackend.primary ?? ThemeBackend.mauve

    readonly property string fontName: fontLoader.status === FontLoader.Ready && fontLoader.name !== ""
        ? fontLoader.name
        : (ThemeBackend.fontFamily !== "" ? ThemeBackend.fontFamily : "sans-serif")

    readonly property var widthSteps: [75, 100, 125]
    readonly property real minWdth: 86
    readonly property real maxWdth: 114
    readonly property int baseStep: 1
    readonly property real weight: 1000
    readonly property real roundness: 40
    readonly property real refGap: -7
    readonly property real refCut: 3.5

    readonly property var inkTable: {
        var table = [];
        var metrics = [metrics75, metrics100, metrics125];
        for (var i = 0; i < metrics.length; i++) {
            var fm = metrics[i];
            if (fm.font.family === "") return [];
            var rects = [];
            for (var d = 0; d < 10; d++) rects.push(fm.tightBoundingRect(String(d)));
            table.push(rects);
        }
        return table;
    }
    readonly property bool ready: inkTable.length === widthSteps.length

    function digitIndex(ch) {
        return ch >= "0" && ch <= "9" ? Number(ch) : 0;
    }

    function rawInk(d, w) {
        var steps = widthSteps;
        var i = 0;
        while (i < steps.length - 2 && w > steps[i + 1]) i++;
        var t = (w - steps[i]) / (steps[i + 1] - steps[i]);
        var a = inkTable[i][d];
        var b = inkTable[i + 1][d];
        return { x: a.x + (b.x - a.x) * t, width: a.width + (b.width - a.width) * t };
    }

    function digitInk(ch, w) {
        var d = digitIndex(ch);
        var ink = rawInk(d, w);
        if (d !== 1) return { x: ink.x, width: ink.width, foot: null };
        var stemW = ink.width * 0.54;
        var stemCenter = ink.x + ink.width - stemW / 2;
        var footW = rawInk(0, w).width * 0.92;
        var sink = Math.max(0, inkTable[baseStep][1].y + inkTable[baseStep][1].height);
        var foot = { x: stemCenter - footW / 2, width: footW, height: stemW * 0.8 + sink, sink: sink };
        var left = Math.min(ink.x, foot.x);
        var right = Math.max(ink.x + ink.width, foot.x + foot.width);
        return { x: left, width: right - left, foot: foot };
    }

    readonly property real refCellH: {
        if (!ready) return 1;
        var m = 1;
        for (var d = 0; d < 10; d++) m = Math.max(m, inkTable[baseStep][d].height);
        return m;
    }
    readonly property real refRowW: {
        if (!ready) return 1;
        var sum = 0;
        for (var d = 0; d < 10; d++) sum += digitInk(String(d), 100).width;
        return 2 * sum / 10 + refGap;
    }

    function layoutRow(s) {
        var empty = { x: 0, width: 0, foot: null };
        if (!ready) return { wdth: 100, xs: [0, 0], inks: [empty, empty] };
        var a = s.charAt(0);
        var b = s.charAt(1);
        var lo = minWdth;
        var hi = maxWdth;
        for (var k = 0; k < 20; k++) {
            var mid = (lo + hi) / 2;
            if (digitInk(a, mid).width + digitInk(b, mid).width + refGap < refRowW) lo = mid;
            else hi = mid;
        }
        var w = (lo + hi) / 2;
        var ia = digitInk(a, w);
        var ib = digitInk(b, w);
        var start = (refRowW - ia.width - ib.width - refGap) / 2;
        return { wdth: w, xs: [start, start + ia.width + refGap], inks: [ia, ib] };
    }

    readonly property var topRow: layoutRow(h)
    readonly property var bottomRow: layoutRow(m)

    readonly property real effectivePixelSize: (fitWidth > 0 && fitHeight > 0)
        ? Math.min(fitWidth / refRowW, fitHeight / (2 * refCellH)) * 100
        : pixelSize
    readonly property real scaleFactor: effectivePixelSize / 100
    readonly property real cellH: refCellH * scaleFactor
    readonly property real cut: Math.max(1, refCut * scaleFactor)
    readonly property real pad: Math.ceil(cut * 2)
    readonly property real supersample: 2 * Screen.devicePixelRatio
    readonly property var cutOffsets: {
        var pts = [{ dx: 0, dy: 0 }];
        var steps = Math.min(96, Math.max(32, Math.ceil(2 * Math.PI * cut)));
        for (var k = 0; k < steps; k++) {
            var a = k * 2 * Math.PI / steps;
            pts.push({ dx: Math.cos(a) * cut, dy: Math.sin(a) * cut });
        }
        return pts;
    }

    function digitAt(i) {
        return (i < 2 ? h : m).charAt(i % 2);
    }

    function rowAt(i) {
        return i < 2 ? topRow : bottomRow;
    }

    function originX(i) {
        var r = rowAt(i);
        return (r.xs[i % 2] - r.inks[i % 2].x) * scaleFactor;
    }

    function footAt(i) {
        return rowAt(i).inks[i % 2].foot;
    }

    function inkRect(row, col) {
        var r = row === 0 ? topRow : bottomRow;
        var full = ready ? inkTable[baseStep][digitIndex((row === 0 ? h : m).charAt(col))] : Qt.rect(0, 0, 0, 0);
        return Qt.rect(r.xs[col] * scaleFactor, (row + 1) * cellH + full.y * scaleFactor, r.inks[col].width * scaleFactor, full.height * scaleFactor);
    }

    implicitWidth: refRowW * scaleFactor
    implicitHeight: cellH * 2
    width: implicitWidth
    height: implicitHeight

    FontLoader {
        id: fontLoader
        source: (typeof Caching !== "undefined" && Caching.serpantinumDir && Caching.serpantinumDir !== "")
            ? ("file://" + Caching.serpantinumDir + "/assets/fonts/GoogleSansFlex.ttf")
            : Qt.resolvedUrl("../../../assets/fonts/GoogleSansFlex.ttf")
    }

    component WidthMetrics: FontMetrics {
        property real wdth: 100
        font.family: root.fontName
        font.pixelSize: 100
        font.weight: Font.Black
        font.variableAxes: ({ "wght": root.weight, "ROND": root.roundness, "wdth": wdth })
    }

    WidthMetrics { id: metrics75; wdth: root.widthSteps[0] }
    WidthMetrics { id: metrics100; wdth: root.widthSteps[1] }
    WidthMetrics { id: metrics125; wdth: root.widthSteps[2] }

    readonly property string h: hours.padStart(2, "0")
    readonly property string m: minutes === "" ? "" : minutes.padStart(2, "0")

    component Digit: Item {
        id: digitItem
        property int slot: 0
        property color tint: "black"
        readonly property var foot: root.footAt(slot)
        readonly property real baseY: root.pad + (Math.floor(slot / 2) + 1) * root.cellH

        anchors.fill: parent

        Text {
            x: root.pad + root.originX(digitItem.slot)
            y: digitItem.baseY - baselineOffset
            text: root.digitAt(digitItem.slot)
            font.family: root.fontName
            font.pixelSize: root.effectivePixelSize
            font.weight: Font.Black
            font.variableAxes: ({ "wght": root.weight, "ROND": root.roundness, "wdth": root.rowAt(digitItem.slot).wdth })
            renderType: Text.CurveRendering
            color: digitItem.tint
        }

        Rectangle {
            x: digitItem.foot ? root.pad + root.originX(digitItem.slot) + digitItem.foot.x * root.scaleFactor : 0
            width: digitItem.foot ? digitItem.foot.width * root.scaleFactor : 0
            height: digitItem.foot ? digitItem.foot.height * root.scaleFactor : 0
            y: digitItem.baseY - height + (digitItem.foot ? digitItem.foot.sink * root.scaleFactor : 0)
            radius: height * 0.22
            color: digitItem.tint
        }
    }

    Repeater {
        model: 4

        delegate: Item {
            id: cell

            readonly property int row: Math.floor(index / 2)
            readonly property int slot: index
            readonly property bool cutByPartner: index % 2 === 0 && root.digitAt(index + 1) !== ""

            width: root.width
            height: root.height
            visible: root.digitAt(index) !== "" && root.ready

            Item {
                id: cutMask
                anchors.fill: parent
                anchors.margins: -root.pad
                visible: false
                layer.enabled: cell.cutByPartner && root.visible && width > 0 && height > 0
                layer.smooth: true
                layer.textureSize: Qt.size(Math.ceil(width * root.supersample), Math.ceil(height * root.supersample))

                Repeater {
                    model: cell.cutByPartner ? root.cutOffsets : []
                    delegate: Digit {
                        slot: cell.slot + 1
                        x: modelData.dx
                        y: modelData.dy
                        anchors.fill: undefined
                        width: cutMask.width
                        height: cutMask.height
                    }
                }
            }

            Item {
                anchors.fill: parent
                anchors.margins: -root.pad
                layer.enabled: cutMask.layer.enabled
                layer.smooth: true
                layer.textureSize: Qt.size(Math.ceil(width * root.supersample), Math.ceil(height * root.supersample))
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskInverted: true
                    maskSource: cutMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }

                Digit {
                    slot: cell.slot
                    tint: (cell.row + cell.slot % 2) % 2 === 0 ? root.colorA : root.colorB
                }
            }
        }
    }
}
