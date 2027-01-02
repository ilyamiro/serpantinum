import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "../reusables"
import "../"

Item {
    id: annotation

    property var shape: ({})
    property Item background: null

    readonly property string type: shape.type || ""
    readonly property var pts: shape.pts || []
    readonly property real stroke: shape.stroke || 1
    readonly property int last: pts.length - 2
    readonly property rect bounds: {
        if (pts.length < 2) return Qt.rect(0, 0, 0, 0);
        if (type === "text") return Qt.rect(pts[0], pts[1], textItem.implicitWidth, textItem.implicitHeight);
        if (type === "marker") return Qt.rect(pts[0] - stroke, pts[1] - stroke, stroke * 2, stroke * 2);
        let left = pts[0], right = pts[0], top = pts[1], bottom = pts[1];
        for (let i = 2; i < pts.length; i += 2) {
            left = Math.min(left, pts[i]);
            right = Math.max(right, pts[i]);
            top = Math.min(top, pts[i + 1]);
            bottom = Math.max(bottom, pts[i + 1]);
        }
        let pad = type === "blur" ? 0 : (type === "arrow" ? stroke * 2.5 : stroke / 2);
        return Qt.rect(left - pad, top - pad, right - left + pad * 2, bottom - top + pad * 2);
    }

    function segmentDistance(x, y, ax, ay, bx, by) {
        let dx = bx - ax, dy = by - ay;
        let length = dx * dx + dy * dy;
        let t = length > 0 ? Math.max(0, Math.min(1, ((x - ax) * dx + (y - ay) * dy) / length)) : 0;
        return Math.hypot(x - ax - t * dx, y - ay - t * dy);
    }

    function hit(x, y) {
        let reach = Math.max(stroke / 2, 8);
        let b = bounds;
        if (x < b.x - reach || y < b.y - reach || x > b.x + b.width + reach || y > b.y + b.height + reach) return false;
        if (type === "text" || type === "marker" || type === "blur" || shape.fill) return true;
        if (type === "rect") {
            return x < b.x + stroke + reach || y < b.y + stroke + reach
                || x > b.x + b.width - stroke - reach || y > b.y + b.height - stroke - reach;
        }
        if (type === "ellipse") {
            let rx = Math.max(1, Math.abs(pts[2] - pts[0]) / 2), ry = Math.max(1, Math.abs(pts[3] - pts[1]) / 2);
            let r = Math.hypot((x - (pts[0] + pts[2]) / 2) / rx, (y - (pts[1] + pts[3]) / 2) / ry);
            return Math.abs(r - 1) * Math.min(rx, ry) <= reach;
        }
        if (last === 0) return true;
        for (let i = 0; i < last; i += 2) {
            if (segmentDistance(x, y, pts[i], pts[i + 1], pts[i + 2], pts[i + 3]) <= reach) return true;
        }
        return false;
    }

    readonly property var arrowHead: {
        if (type !== "arrow" || last < 2) return null;
        let dx = pts[2] - pts[0], dy = pts[3] - pts[1];
        let length = Math.hypot(dx, dy);
        if (length < 1) return null;
        let ux = dx / length, uy = dy / length;
        let size = Math.min(length, stroke * 4.5);
        let bx = pts[2] - ux * size, by = pts[3] - uy * size;
        return { bx: bx, by: by, wx: -uy * size * 0.5, wy: ux * size * 0.5 };
    }

    readonly property string linePath: {
        if (last < 0) return "";
        let start = "M " + pts[0] + " " + pts[1];
        if (type === "brush" || type === "highlight") {
            if (last === 0) return start + " l 0.01 0";
            let d = start;
            for (let i = 2; i < last; i += 2) {
                d += " Q " + pts[i] + " " + pts[i + 1] + " " + (pts[i] + pts[i + 2]) / 2 + " " + (pts[i + 1] + pts[i + 3]) / 2;
            }
            return d + " L " + pts[last] + " " + pts[last + 1];
        }
        if (last < 2) return "";
        if (type === "line") return start + " L " + pts[2] + " " + pts[3];
        if (type === "arrow") return arrowHead ? start + " L " + arrowHead.bx + " " + arrowHead.by : "";
        if (type === "ellipse") {
            let rx = Math.abs(pts[2] - pts[0]) / 2, ry = Math.abs(pts[3] - pts[1]) / 2;
            if (rx < 0.5 || ry < 0.5) return "";
            let left = Math.min(pts[0], pts[2]), cy = (pts[1] + pts[3]) / 2;
            let arc = " A " + rx + " " + ry + " 0 0 1 ";
            return "M " + left + " " + cy + arc + (left + rx * 2) + " " + cy + arc + left + " " + cy + " Z";
        }
        return "";
    }

    readonly property string headPath: arrowHead
        ? "M " + pts[2] + " " + pts[3] + " L " + (arrowHead.bx + arrowHead.wx) + " " + (arrowHead.by + arrowHead.wy)
            + " L " + (arrowHead.bx - arrowHead.wx) + " " + (arrowHead.by - arrowHead.wy) + " Z"
        : ""

    Item {
        id: strokeBox
        x: Math.floor(annotation.bounds.x) - 1
        y: Math.floor(annotation.bounds.y) - 1
        width: Math.ceil(annotation.bounds.width) + 3
        height: Math.ceil(annotation.bounds.height) + 3
        visible: annotation.linePath !== ""
        opacity: annotation.type === "highlight" ? 0.4 : 1.0
        layer.enabled: annotation.type === "highlight"

        Shape {
            x: -strokeBox.x
            y: -strokeBox.y
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: annotation.shape.color || "transparent"
                strokeWidth: annotation.stroke
                fillColor: annotation.shape.fill ? annotation.shape.color : "transparent"
                capStyle: annotation.type === "arrow" ? ShapePath.FlatCap : ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: annotation.linePath }
            }

            ShapePath {
                strokeColor: "transparent"
                fillColor: annotation.shape.color || "transparent"
                PathSvg { path: annotation.headPath }
            }
        }
    }

    Rectangle {
        visible: annotation.type === "rect" && annotation.last >= 2
        x: Math.round(annotation.bounds.x)
        y: Math.round(annotation.bounds.y)
        width: Math.round(annotation.bounds.width)
        height: Math.round(annotation.bounds.height)
        radius: annotation.stroke / 2
        color: annotation.shape.fill ? annotation.shape.color : "transparent"
        border.color: annotation.shape.color || "transparent"
        border.width: annotation.stroke
    }

    Text {
        id: textItem
        visible: annotation.type === "text"
        x: annotation.pts[0] || 0
        y: annotation.pts[1] || 0
        text: annotation.shape.text || ""
        textFormat: Text.PlainText
        renderType: Text.QtRendering
        color: annotation.shape.color || "transparent"
        font.family: ThemeBackend.fontFamily
        font.weight: Font.DemiBold
        font.pixelSize: annotation.type === "text" ? annotation.stroke : 1
    }

    Rectangle {
        visible: annotation.type === "marker"
        x: annotation.bounds.x
        y: annotation.bounds.y
        width: annotation.bounds.width
        height: width
        radius: width / 2
        color: annotation.shape.color || "transparent"

        Text {
            anchors.centerIn: parent
            text: annotation.shape.number || ""
            renderType: Text.QtRendering
            color: (0.2126 * parent.color.r + 0.7152 * parent.color.g + 0.0722 * parent.color.b) > 0.55 ? "#000000" : "#ffffff"
            font.family: ThemeBackend.fontFamily
            font.weight: Font.Bold
            font.pixelSize: Math.max(1, annotation.stroke * 1.1)
        }
    }

    Loader {
        active: annotation.type === "blur" && annotation.bounds.width >= 1 && annotation.bounds.height >= 1
        x: annotation.bounds.x
        y: annotation.bounds.y
        width: annotation.bounds.width
        height: annotation.bounds.height

        sourceComponent: Item {
            ShaderEffectSource {
                id: mosaic
                anchors.fill: parent
                sourceItem: annotation.background
                sourceRect: Qt.rect(annotation.x + annotation.bounds.x, annotation.y + annotation.bounds.y, width, height)
                textureSize: Qt.size(Math.ceil(width / annotation.stroke), Math.ceil(height / annotation.stroke))
                smooth: true
            }

            MultiEffect {
                anchors.fill: parent
                source: mosaic
                autoPaddingEnabled: false
                blurEnabled: true
                blurMax: 32
                blur: 1.0
            }
        }
    }
}
