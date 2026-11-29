import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Shapes
import "../../"
import "../../reusables"
import "../../reusables/guide"
import "../../reusables/buttons"

SettingsGroup {
    id: section
    required property var tab
    readonly property var rootObj: tab.rootObj
    readonly property var monitors: section.tab.arrangementMonitors

    visible: section.tab.supportsArrangement
    settingId: "display_arrangement"
    searchKeywords: "display arrangement arrange monitors screens position left right above below side layout placement"
    icon: "󰍹"
    title: I18n.t("guide.display.arrangement.title", "Arrange displays")
    description: I18n.t("guide.display.arrangement.desc", "Drag displays to match their physical position")

    property var draft: ({})
    property var dragPos: null
    property string dragName: ""
    property bool dragging: false
    property bool dirty: false
    property bool justApplied: false
    property var viewBoundsCache: null
    property var layoutBounds: ({ minX: 0, minY: 0, maxX: 1, maxY: 1, width: 1, height: 1 })
    property var snapPreview: null
    property real dragStartX: 0
    property real dragStartY: 0
    property real dragStartCanvasX: 0
    property real dragStartCanvasY: 0

    function monitorFor(name) {
        for (let i = 0; i < section.monitors.length; i++) {
            if (section.monitors[i].name === name) return section.monitors[i];
        }
        return null;
    }

    function isPrimary(name) {
        return name === section.tab.primaryMonitor;
    }

    function positionsFromMonitors() {
        let out = ({});
        for (let i = 0; i < section.monitors.length; i++) {
            let m = section.monitors[i];
            out[m.name] = { x: Number(m.x), y: Number(m.y) };
        }
        return out;
    }

    function syncDraft() {
        section.draft = section.positionsFromMonitors();
        section.dirty = false;
        section.dragging = false;
        section.dragName = "";
        section.dragPos = null;
        section.refreshViewBounds();
    }

    function computeViewBounds() {
        let b = section.boundsOf(section.draft);
        let maxW = 1920;
        let maxH = 1080;
        for (let i = 0; i < section.monitors.length; i++) {
            let m = section.monitors[i];
            maxW = Math.max(maxW, Number(m.logicalWidth) || 0);
            maxH = Math.max(maxH, Number(m.logicalHeight) || 0);
        }

        // Symmetric padding around the layout: keeps the content centered in the
        // canvas, and is wide enough to drag a display to any side of the group.
        let padX = maxW * 1.1;
        let padY = maxH * 1.1;
        let cx = (b.minX + b.maxX) / 2;
        let cy = (b.minY + b.maxY) / 2;

        return {
            minX: cx - b.width / 2 - padX,
            maxX: cx + b.width / 2 + padX,
            minY: cy - b.height / 2 - padY,
            maxY: cy + b.height / 2 + padY,
            width: b.width + padX * 2,
            height: b.height + padY * 2
        };
    }

    function refreshViewBounds() {
        section.layoutBounds = section.boundsOf(section.draft);
        section.viewBoundsCache = section.computeViewBounds();
    }

    function positionsList() {
        let out = [];
        for (let i = 0; i < section.monitors.length; i++) {
            let m = section.monitors[i];
            let p = section.draft[m.name];
            if (p) out.push({ name: m.name, x: p.x, y: p.y });
            else out.push({ name: m.name, x: Number(m.x), y: Number(m.y) });
        }
        return out;
    }

    function mergeMonitorChanges() {
        let next = ({});
        for (let i = 0; i < section.monitors.length; i++) {
            let m = section.monitors[i];
            let p = section.draft[m.name];
            next[m.name] = p ? { x: p.x, y: p.y } : { x: Number(m.x), y: Number(m.y) };
        }
        section.draft = next;
        section.dirty = JSON.stringify(next) !== JSON.stringify(section.positionsFromMonitors());
        section.refreshViewBounds();
    }

    function boundsOf(draftObj) {
        let minX = Infinity;
        let minY = Infinity;
        let maxX = -Infinity;
        let maxY = -Infinity;
        for (let i = 0; i < section.monitors.length; i++) {
            let m = section.monitors[i];
            let p = draftObj[m.name];
            if (!p) continue;
            minX = Math.min(minX, p.x);
            minY = Math.min(minY, p.y);
            maxX = Math.max(maxX, p.x + m.logicalWidth);
            maxY = Math.max(maxY, p.y + m.logicalHeight);
        }
        if (!isFinite(minX) || !isFinite(minY)) {
            return { minX: 0, minY: 0, maxX: 1, maxY: 1, width: 1, height: 1 };
        }
        return { minX: minX, minY: minY, maxX: maxX, maxY: maxY, width: Math.max(1, maxX - minX), height: Math.max(1, maxY - minY) };
    }

    readonly property var activeBounds: section.viewBoundsCache ? section.viewBoundsCache : section.layoutBounds

    function positionFor(name) {
        if (section.dragging && name === section.dragName && section.dragPos) return section.dragPos;
        let p = section.draft[name];
        return p ? p : { x: 0, y: 0 };
    }

    function beginDrag(name, canvasX, canvasY) {
        if (section.isPrimary(name)) return;
        let m = section.monitorFor(name);
        let p = section.draft[name];
        if (!m || !p) return;
        if (!section.viewBoundsCache) section.refreshViewBounds();
        section.dragging = true;
        section.dragName = name;
        section.dragPos = { x: p.x, y: p.y };
        section.snapPreview = null;
        section.dragStartX = p.x;
        section.dragStartY = p.y;
        section.dragStartCanvasX = canvasX;
        section.dragStartCanvasY = canvasY;
        section.justApplied = false;
        if (section.rootObj) section.rootObj.dragBlocked = true;
    }

    function updateDrag(canvasX, canvasY) {
        if (!section.dragging) return;
        let m = section.monitorFor(section.dragName);
        if (!m || !section.dragPos) return;
        let moved = Math.abs(canvasX - section.dragStartCanvasX) + Math.abs(canvasY - section.dragStartCanvasY);
        if (moved < 5) {
            section.dragPos = { x: section.dragStartX, y: section.dragStartY };
            return;
        }
        let scale = section.pixelScale;
        if (!isFinite(scale) || scale <= 0) return;
        let padLogical = 8 / scale;
        let maxX = section.activeBounds.maxX - m.logicalWidth - padLogical;
        let minX = section.activeBounds.minX + padLogical;
        let maxY = section.activeBounds.maxY - m.logicalHeight - padLogical;
        let minY = section.activeBounds.minY + padLogical;
        let nx = section.dragStartX + (canvasX - section.dragStartCanvasX) / scale;
        let ny = section.dragStartY + (canvasY - section.dragStartCanvasY) / scale;
        nx = Math.max(minX, Math.min(maxX, nx));
        ny = Math.max(minY, Math.min(maxY, ny));
        section.dragPos = { x: nx, y: ny };
        section.snapPreview = section.bestAdjacentPosition(m, nx, ny);
    }

    function nearestTargetFor(monitor, rawX, rawY) {
        let mcx = rawX + monitor.logicalWidth / 2;
        let mcy = rawY + monitor.logicalHeight / 2;
        let best = null;
        let bestPos = null;
        let bestDist = Infinity;
        for (let i = 0; i < section.monitors.length; i++) {
            let other = section.monitors[i];
            if (other.name === monitor.name) continue;
            let op = section.draft[other.name];
            if (!op) continue;
            let ocx = op.x + other.logicalWidth / 2;
            let ocy = op.y + other.logicalHeight / 2;
            let dist = (ocx - mcx) * (ocx - mcx) + (ocy - mcy) * (ocy - mcy);
            if (dist < bestDist) {
                bestDist = dist;
                best = other;
                bestPos = op;
            }
        }
        return best ? { monitor: best, pos: bestPos } : null;
    }

    function clampPerpendicular(raw, targetStart, targetSize, draggedSize) {
        let minOverlap = Math.min(60, Math.min(targetSize, draggedSize) * 0.15);
        let minValue = targetStart + minOverlap - draggedSize;
        let maxValue = targetStart + targetSize - minOverlap;
        if (minValue > maxValue) return targetStart + (targetSize - draggedSize) / 2;
        return Math.max(minValue, Math.min(maxValue, raw));
    }

    function overlapLength(aStart, aSize, bStart, bSize) {
        return Math.min(aStart + aSize, bStart + bSize) - Math.max(aStart, bStart);
    }

    function snapToGuides(value, targetStart, targetSize, draggedSize) {
        let tol = 10 / Math.max(0.0001, section.pixelScale);
        let candidates = [
            targetStart,
            targetStart + targetSize - draggedSize,
            targetStart + (targetSize - draggedSize) / 2
        ];
        let best = value;
        let bestDist = tol;
        for (let i = 0; i < candidates.length; i++) {
            let d = Math.abs(candidates[i] - value);
            if (d < bestDist) {
                bestDist = d;
                best = candidates[i];
            }
        }
        return best;
    }

    function bestAdjacentPosition(monitor, rawX, rawY) {
        let mw = monitor.logicalWidth;
        let mh = monitor.logicalHeight;
        let target = section.nearestTargetFor(monitor, rawX, rawY);
        if (!target) return { x: Math.round(rawX), y: Math.round(rawY) };

        let other = target.monitor;
        let op = target.pos;
        let ow = other.logicalWidth;
        let oh = other.logicalHeight;

        let overlapX = section.overlapLength(rawX, mw, op.x, ow);
        let overlapY = section.overlapLength(rawY, mh, op.y, oh);

        let freeY = section.clampPerpendicular(section.snapToGuides(rawY, op.y, oh, mh), op.y, oh, mh);
        let freeX = section.clampPerpendicular(section.snapToGuides(rawX, op.x, ow, mw), op.x, ow, mw);

        let candidates = [
            { side: "left", x: op.x - mw, y: freeY },
            { side: "right", x: op.x + ow, y: freeY },
            { side: "above", x: freeX, y: op.y - mh },
            { side: "below", x: freeX, y: op.y + oh }
        ];

        // If the display is next to the target (vertically overlapping) prefer
        // the side attachment; only switch to above/below when it leaves the
        // target's vertical span entirely. This keeps corner fine-tuning calm.
        let preferSide = overlapY > 1;
        let preferStack = overlapX > 1;

        let best = candidates[0];
        let bestScore = Infinity;
        for (let i = 0; i < candidates.length; i++) {
            let c = candidates[i];
            let dx = c.x - rawX;
            let dy = c.y - rawY;
            let score = dx * dx + dy * dy;
            let isSide = (c.side === "left" || c.side === "right");
            if (isSide ? preferSide : preferStack) score *= 0.2;
            if (score < bestScore) {
                bestScore = score;
                best = c;
            }
        }

        return { x: Math.round(best.x), y: Math.round(best.y) };
    }

    function rectanglesOverlap(a, b) {
        let overlapW = Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x);
        let overlapH = Math.min(a.y + a.h, b.y + b.h) - Math.max(a.y, b.y);
        return overlapW > 0.5 && overlapH > 0.5;
    }

    function contactLength(a, b) {
        let eps = 0.75;
        if (Math.abs((a.x + a.w) - b.x) <= eps || Math.abs((b.x + b.w) - a.x) <= eps) {
            let len = Math.min(a.y + a.h, b.y + b.h) - Math.max(a.y, b.y);
            return len > 0.5 ? len : 0;
        }
        if (Math.abs((a.y + a.h) - b.y) <= eps || Math.abs((b.y + b.h) - a.y) <= eps) {
            let len = Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x);
            return len > 0.5 ? len : 0;
        }
        return 0;
    }

    function layoutIsValid(next) {
        let rects = [];
        for (let i = 0; i < section.monitors.length; i++) {
            let mon = section.monitors[i];
            let p = next[mon.name];
            if (!p) continue;
            rects.push({ x: p.x, y: p.y, w: Number(mon.logicalWidth), h: Number(mon.logicalHeight) });
        }
        if (rects.length <= 1) return true;

        let n = rects.length;
        let adj = [];
        for (let i = 0; i < n; i++) adj.push([]);
        for (let i = 0; i < n; i++) {
            for (let j = i + 1; j < n; j++) {
                if (section.rectanglesOverlap(rects[i], rects[j])) return false;
                if (section.contactLength(rects[i], rects[j]) > 0.5) {
                    adj[i].push(j);
                    adj[j].push(i);
                }
            }
        }

        let seen = [];
        for (let i = 0; i < n; i++) seen.push(false);
        let queue = [0];
        seen[0] = true;
        let count = 1;
        let head = 0;
        while (head < queue.length) {
            let i = queue[head];
            head++;
            for (let k = 0; k < adj[i].length; k++) {
                let j = adj[i][k];
                if (!seen[j]) {
                    seen[j] = true;
                    count++;
                    queue.push(j);
                }
            }
        }
        return count === n;
    }

    function endDrag() {
        if (!section.dragging) return;
        let m = section.monitorFor(section.dragName);
        let raw = section.dragPos;
        let snapped = (m && raw) ? section.bestAdjacentPosition(m, raw.x, raw.y) : null;

        if (!snapped) {
            section.dragging = false;
            section.dragName = "";
            section.dragPos = null;
            section.snapPreview = null;
            if (section.rootObj) section.rootObj.dragBlocked = canvasHover.hovered;
            return;
        }

        let next = ({});
        for (let i = 0; i < section.monitors.length; i++) {
            let mon = section.monitors[i];
            let p = section.draft[mon.name] || { x: 0, y: 0 };
            next[mon.name] = (mon.name === section.dragName) ? { x: Math.round(snapped.x), y: Math.round(snapped.y) } : { x: p.x, y: p.y };
        }

        if (!section.layoutIsValid(next)) {
            section.dragging = false;
            section.dragName = "";
            section.dragPos = null;
            section.snapPreview = null;
            if (section.rootObj) section.rootObj.dragBlocked = canvasHover.hovered;
            return;
        }

        section.dragging = false;
        section.dragName = "";
        section.dragPos = null;
        section.snapPreview = null;
        section.draft = next;
        section.dirty = JSON.stringify(next) !== JSON.stringify(section.positionsFromMonitors());
        section.refreshViewBounds();
        if (section.rootObj) section.rootObj.dragBlocked = canvasHover.hovered;
    }

    function autoArrange() {
        section.justApplied = false;
        let primary = section.tab.primaryMonitor;
        let primaryMon = section.monitorFor(primary);
        let primaryPos = section.draft[primary];
        let next = ({});

        let others = [];
        let orderedNames = (section.tab && typeof section.tab.orderedMonitorNames === "function") ? section.tab.orderedMonitorNames() : [];
        for (let i = 0; i < orderedNames.length; i++) {
            let m = section.monitorFor(orderedNames[i]);
            if (m && m.name !== primary) others.push(m);
        }
        for (let i = 0; i < section.monitors.length; i++) {
            let m = section.monitors[i];
            if (m.name !== primary && others.indexOf(m) < 0) others.push(m);
        }
        if (orderedNames.length === 0) {
            others.sort(function(a, b) {
                let pa = section.draft[a.name] || { x: 0, y: 0 };
                let pb = section.draft[b.name] || { x: 0, y: 0 };
                if (pa.x !== pb.x) return pa.x - pb.x;
                if (pa.y !== pb.y) return pa.y - pb.y;
                return a.name < b.name ? -1 : (a.name > b.name ? 1 : 0);
            });
        }

        if (primaryMon && primaryPos) {
            next[primary] = { x: primaryPos.x, y: primaryPos.y };

            if (others.length === 1) {
                // With a single secondary keep the familiar "to the right" default.
                next[others[0].name] = { x: primaryPos.x + primaryMon.logicalWidth, y: primaryPos.y };
            } else if (others.length >= 2) {
                let rightEdge = primaryPos.x + primaryMon.logicalWidth;

                // First secondary on the left, second on the right: primary stays centered.
                next[others[0].name] = { x: primaryPos.x - others[0].logicalWidth, y: primaryPos.y };
                next[others[1].name] = { x: rightEdge, y: primaryPos.y };
                rightEdge += others[1].logicalWidth;

                // Third secondary goes above the primary, centered on it.
                if (others.length >= 3) {
                    let above = others[2];
                    next[above.name] = {
                        x: Math.round(primaryPos.x + (primaryMon.logicalWidth - above.logicalWidth) / 2),
                        y: primaryPos.y - above.logicalHeight
                    };
                }

                // Any extra displays continue the row to the right.
                for (let i = 3; i < others.length; i++) {
                    next[others[i].name] = { x: rightEdge, y: primaryPos.y };
                    rightEdge += others[i].logicalWidth;
                }
            }
        } else {
            let x = 0;
            for (let i = 0; i < others.length; i++) {
                next[others[i].name] = { x: x, y: 0 };
                x += others[i].logicalWidth;
            }
        }

        section.draft = next;
        section.dirty = JSON.stringify(next) !== JSON.stringify(section.positionsFromMonitors());
        section.refreshViewBounds();
    }

    function isModified(name) {
        let p = section.draft[name];
        let m = section.monitorFor(name);
        if (!p || !m) return false;
        return Math.round(p.x) !== Math.round(Number(m.x)) || Math.round(p.y) !== Math.round(Number(m.y));
    }

    function resetLayout() {
        if (!section.dirty) return;
        section.justApplied = false;
        section.syncDraft();
    }

    function applyLayout() {
        if (!section.dirty) return;
        let safe = section.tab.applyMonitorArrangement(section.positionsList());
        if (!safe || safe.length === 0) return;
        let next = ({});
        for (let i = 0; i < safe.length; i++) {
            next[safe[i].name] = { x: Math.round(Number(safe[i].x)), y: Math.round(Number(safe[i].y)) };
        }
        section.draft = next;
        section.refreshViewBounds();
        section.dirty = false;
        section.justApplied = true;
        appliedTimer.restart();
    }

    function identifyScreens() {
        if (section.tab && typeof section.tab.identifyMonitors === "function") {
            section.tab.identifyMonitors();
        }
    }

    onMonitorsChanged: {
        if (section.dragging) return;
        if (section.dirty) section.mergeMonitorChanges();
        else section.syncDraft();
    }

    onVisibleChanged: {
        if (!section.visible && !section.dragging) section.syncDraft();
    }

    Component.onCompleted: section.syncDraft()

    Component.onDestruction: {
        if (section.rootObj) section.rootObj.dragBlocked = false;
    }

    Timer {
        id: appliedTimer
        interval: 2200
        repeat: false
        onTriggered: section.justApplied = false
    }

    readonly property real canvasPad: section.s(14)
    readonly property var canvasMetrics: ({ width: Math.max(1, canvas.width - section.canvasPad * 2), height: Math.max(1, canvas.height - section.canvasPad * 2) })

    readonly property real pixelScale: {
        let b = section.activeBounds;
        let m = section.canvasMetrics;
        let sx = m.width / Math.max(1, b.width);
        let sy = m.height / Math.max(1, b.height);
        let scale = Math.min(sx, sy);
        return (isFinite(scale) && scale > 0) ? scale : 0.1;
    }

    readonly property real offsetX: (canvas.width - section.activeBounds.width * section.pixelScale) / 2
    readonly property real offsetY: (canvas.height - section.activeBounds.height * section.pixelScale) / 2

    function boxWidth(mon) {
        return Math.max(section.s(32), mon.logicalWidth * section.pixelScale);
    }

    function boxHeight(mon) {
        return Math.max(section.s(24), mon.logicalHeight * section.pixelScale);
    }

    function previewWidth() {
        let m = section.dragName ? section.monitorFor(section.dragName) : null;
        return m ? section.boxWidth(m) : 0;
    }

    function previewHeight() {
        let m = section.dragName ? section.monitorFor(section.dragName) : null;
        return m ? section.boxHeight(m) : 0;
    }

    subSettings: [
        Rectangle {
            id: canvas
            Layout.fillWidth: true
            Layout.rightMargin: section.s(14)
            Layout.preferredHeight: section.s(520)
            radius: section.s(10)
            color: Qt.alpha(ThemeBackend.mantle, 0.45)
            border.width: 1
            border.color: Qt.alpha(ThemeBackend.surface2, 0.5)
            clip: true
            z: 1

            HoverHandler {
                id: canvasHover
                onHoveredChanged: {
                    if (!section.dragging && section.rootObj) section.rootObj.dragBlocked = hovered;
                }
            }

            ClickButton {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: section.s(10)
                z: 5
                width: implicitWidth
                height: implicitHeight
                buttonText: I18n.t("guide.display.arrangement.reset", "Reset")
                buttonIcon: "󰁯"
                iconFontSize: section.s(13)
                textFontSize: section.s(11)
                horizontalPadding: section.s(12)
                cornerRadius: section.s(8)
                implicitHeight: section.s(32)
                enabled: section.dirty
                opacity: section.dirty ? 1.0 : 0.45
                accentColor: ThemeBackend.surface1
                textColor: section.dirty ? ThemeBackend.text : ThemeBackend.subtext0
                onClicked: section.resetLayout()
            }

            Item {
                id: ghostLayer
                visible: section.dragging && section.snapPreview !== null
                x: section.s(2) + (section.snapPreview ? section.offsetX + (section.snapPreview.x - section.activeBounds.minX) * section.pixelScale : 0)
                y: section.s(2) + (section.snapPreview ? section.offsetY + (section.snapPreview.y - section.activeBounds.minY) * section.pixelScale : 0)
                width: Math.max(0, section.previewWidth() - section.s(4))
                height: Math.max(0, section.previewHeight() - section.s(4))
                z: 0

                Shape {
                    anchors.fill: parent
                    antialiasing: true

                    ShapePath {
                        strokeStyle: ShapePath.DashLine
                        dashPattern: [3.5, 2.5]
                        strokeWidth: Math.max(1.5, section.s(2))
                        strokeColor: Qt.alpha(ThemeBackend.mauve, 0.9)
                        fillColor: Qt.alpha(ThemeBackend.mauve, 0.07)
                        capStyle: ShapePath.FlatCap
                        startX: 0
                        startY: 0
                        PathLine { x: ghostLayer.width; y: 0 }
                        PathLine { x: ghostLayer.width; y: ghostLayer.height }
                        PathLine { x: 0; y: ghostLayer.height }
                        PathLine { x: 0; y: 0 }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: ghostLayer.width >= section.s(90) && ghostLayer.height >= section.s(38)
                    text: section.snapPreview
                        ? ("x " + Math.round(section.snapPreview.x) + "   y " + Math.round(section.snapPreview.y))
                        : ""
                    color: Qt.alpha(ThemeBackend.mauve, 0.95)
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: section.s(9)
                    font.bold: true
                }
            }

            Repeater {
                model: section.monitors

                delegate: Rectangle {
                    id: monBox
                    required property var modelData
                    readonly property var mon: modelData
                    readonly property bool activeDrag: section.dragging && section.dragName === mon.name
                    readonly property var pos: section.positionFor(mon.name)
                    readonly property bool compact: monBox.width < section.s(140) || monBox.height < section.s(68)

                    x: section.offsetX + (monBox.pos.x - section.activeBounds.minX) * section.pixelScale
                    y: section.offsetY + (monBox.pos.y - section.activeBounds.minY) * section.pixelScale
                    width: Math.max(section.s(32), mon.logicalWidth * section.pixelScale)
                    height: Math.max(section.s(24), mon.logicalHeight * section.pixelScale)
                    radius: section.s(8)
                    z: activeDrag ? 3 : 1
                    color: activeDrag
                        ? Qt.alpha(ThemeBackend.mauve, 0.24)
                        : (monBoxMouse.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.96) : Qt.alpha(ThemeBackend.surface0, 0.94))
                    border.width: activeDrag ? 2 : 1
                    border.color: (activeDrag || monBoxMouse.containsMouse)
                        ? ThemeBackend.mauve
                        : (section.isModified(mon.name)
                            ? Qt.alpha(ThemeBackend.yellow, 0.6)
                            : Qt.alpha(ThemeBackend.surface2, 0.85))

                    Behavior on x { NumberAnimation { duration: section.dragging ? 0 : 180; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: section.dragging ? 0 : 180; easing.type: Easing.OutCubic } }
                    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    Rectangle {
                        id: numberBadge
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.margins: monBox.compact ? section.s(3) : section.s(6)
                        width: monBox.compact ? section.s(16) : section.s(20)
                        height: width
                        radius: width / 2
                        color: Qt.alpha(ThemeBackend.mauve, 0.9)

                        Text {
                            anchors.centerIn: parent
                            text: section.tab.monitorNumberFor(monBox.mon.name)
                            color: ThemeBackend.crust
                            font.family: ThemeBackend.fontFamily
                            font.bold: true
                            font.pixelSize: monBox.compact ? section.s(8) : section.s(10)
                        }
                    }

                    Rectangle {
                        id: movedBadge
                        visible: section.isModified(monBox.mon.name) && !monBox.compact
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: section.s(6)
                        height: section.s(17)
                        width: movedLabel.implicitWidth + section.s(12)
                        radius: height / 2
                        color: Qt.alpha(ThemeBackend.yellow, 0.95)
                        border.width: 0

                        Text {
                            id: movedLabel
                            anchors.centerIn: parent
                            text: I18n.t("guide.display.arrangement.unsaved", "Unsaved")
                            color: ThemeBackend.crust
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: section.s(9)
                            font.bold: true
                        }
                    }

                    Text {
                        visible: section.isPrimary(monBox.mon.name) && !monBox.compact
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: section.s(7)
                        text: "󰌾"
                        color: Qt.alpha(ThemeBackend.mauve, 0.85)
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: section.s(12)
                    }

                    Column {
                        anchors.centerIn: parent
                        visible: !monBox.compact
                        width: Math.max(0, parent.width - section.s(8))
                        spacing: section.s(1)

                        Text {
                            width: parent.width
                            text: monBox.mon.name
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideMiddle
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(9, Math.min(section.s(13), monBox.height * 0.28, monBox.width * 0.16))
                            font.bold: true
                            color: ThemeBackend.text
                        }

                        Text {
                            width: parent.width
                            visible: monBox.height >= section.s(46)
                            text: monBox.mon.dimensions
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(8, Math.min(section.s(10), monBox.height * 0.18))
                            color: ThemeBackend.subtext0
                        }
                    }

                    MouseArea {
                        id: monBoxMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        enabled: !section.isPrimary(monBox.mon.name)
                        cursorShape: section.isPrimary(monBox.mon.name) ? Qt.ArrowCursor : (section.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor)

                        onPressed: function(mouse) {
                            let p = monBoxMouse.mapToItem(canvas, mouse.x, mouse.y);
                            section.beginDrag(monBox.mon.name, p.x, p.y);
                        }

                        onPositionChanged: function(mouse) {
                            if (!pressed || !section.dragging) return;
                            let p = monBoxMouse.mapToItem(canvas, mouse.x, mouse.y);
                            section.updateDrag(p.x, p.y);
                        }

                        onReleased: section.endDrag()
                        onCanceled: section.endDrag()
                    }
                }
            }
        },

        RowLayout {
            Layout.fillWidth: true
            Layout.rightMargin: section.s(14)
            Layout.bottomMargin: section.s(12)
            spacing: section.s(10)

            Text {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                text: section.justApplied
                    ? I18n.t("guide.display.arrangement.applied", "Display layout applied")
                    : (section.dirty
                        ? I18n.t("guide.display.arrangement.pending", "Adjust the layout, then press Apply.")
                        : I18n.t("guide.display.arrangement.hint", "Drag freely; the display attaches when you release."))
                color: section.justApplied ? ThemeBackend.green : ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: section.s(11)
                wrapMode: Text.WordWrap
                Behavior on color { ColorAnimation { duration: 180 } }
            }

            ClickButton {
                buttonText: I18n.t("guide.display.arrangement.identify", "Identify")
                buttonIcon: "󰈈"
                iconFontSize: section.s(13)
                textFontSize: section.s(11)
                horizontalPadding: section.s(12)
                cornerRadius: section.s(8)
                implicitHeight: section.s(34)
                accentColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                onClicked: section.identifyScreens()
            }

            ClickButton {
                buttonText: I18n.t("guide.display.arrangement.auto", "Auto arrange")
                buttonIcon: "󰕮"
                iconFontSize: section.s(13)
                textFontSize: section.s(11)
                horizontalPadding: section.s(12)
                cornerRadius: section.s(8)
                implicitHeight: section.s(34)
                accentColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                onClicked: section.autoArrange()
            }

            ClickButton {
                buttonText: I18n.t("guide.display.arrangement.apply", "Apply")
                buttonIcon: "󰄬"
                iconFontSize: section.s(13)
                textFontSize: section.s(11)
                horizontalPadding: section.s(12)
                cornerRadius: section.s(8)
                implicitHeight: section.s(34)
                enabled: section.dirty
                opacity: section.dirty ? 1.0 : 0.45
                accentColor: section.dirty ? ThemeBackend.mauve : ThemeBackend.surface1
                textColor: section.dirty ? ThemeBackend.crust : ThemeBackend.subtext0
                onClicked: section.applyLayout()
            }
        }
    ]
}
