import QtQuick
import Quickshell
import "../reusables"
import "../"

Item {
    id: board

    property Item background: null
    property rect region: Qt.rect(0, 0, 0, 0)
    property string tool: ""
    property var strokeHsv: ({ h: 0.994, s: 0.75, v: 0.9 })
    readonly property color strokeColor: Qt.hsva(strokeHsv.h, strokeHsv.s, strokeHsv.v, 1.0)
    property bool fillShapes: false
    property var sizes: ({ stroke: 5, text: 26, marker: 17, highlight: 22, blur: 10 })
    readonly property var sizeRanges: ({ stroke: [1, 30], text: [12, 96], marker: [10, 48], highlight: [8, 64], blur: [4, 32] })

    readonly property bool busy: draft !== null || moveIndex >= 0
    readonly property bool editingText: textEditor.visible
    readonly property bool isEmpty: shapeModel.count === 0
    readonly property bool canUndo: cursor > 0
    readonly property bool canRedo: cursor < history.length

    property var draft: null
    property int selectedIndex: -1
    property int moveIndex: -1
    property point moveOrigin: Qt.point(0, 0)
    property var moveFrom: null

    property var history: []
    property int cursor: 0

    property bool exporting: false
    property rect exportRegion: Qt.rect(0, 0, 0, 0)
    property size exportSize: Qt.size(1, 1)

    onToolChanged: {
        commitText();
        selectedIndex = -1;
    }

    function sizeFor(type) {
        return sizes[sizeKey(type)];
    }

    function sizeKey(type) {
        return sizes[type] !== undefined ? type : "stroke";
    }

    function setSize(type, value) {
        let range = sizeRanges[sizeKey(type)];
        let next = Object.assign({}, sizes);
        next[sizeKey(type)] = Math.round(Math.max(range[0], Math.min(range[1], value)));
        sizes = next;
    }

    function focusText() {
        textEditor.forceActiveFocus();
    }

    function reset() {
        textEditor.visible = false;
        draft = null;
        moveIndex = -1;
        selectedIndex = -1;
        history = [];
        cursor = 0;
        shapeModel.clear();
        exporting = false;
        tool = "";
    }

    function apply(op, forward) {
        if (op.kind === "move") {
            let offset = forward ? op.to : op.from;
            shapeModel.setProperty(op.index, "dx", offset.x);
            shapeModel.setProperty(op.index, "dy", offset.y);
        } else if ((op.kind === "add") === forward) {
            shapeModel.insert(op.index, op.row);
        } else {
            shapeModel.remove(op.index);
        }
    }

    function record(op) {
        history = history.slice(0, cursor).concat([op]);
        cursor++;
    }

    function undo() {
        commitText();
        if (!canUndo || busy) return;
        selectedIndex = -1;
        cursor--;
        apply(history[cursor], false);
    }

    function redo() {
        if (!canRedo || busy || editingText) return;
        selectedIndex = -1;
        apply(history[cursor], true);
        cursor++;
    }

    function add(shape) {
        let op = { kind: "add", index: shapeModel.count, row: { payload: JSON.stringify(shape), dx: 0, dy: 0 } };
        apply(op, true);
        record(op);
    }

    function removeSelected() {
        if (selectedIndex < 0 || busy) return;
        let row = shapeModel.get(selectedIndex);
        let op = { kind: "remove", index: selectedIndex, row: { payload: row.payload, dx: row.dx, dy: row.dy } };
        selectedIndex = -1;
        apply(op, true);
        record(op);
    }

    function hitAt(x, y) {
        for (let i = shapeModel.count - 1; i >= 0; i--) {
            let item = shapes.itemAt(i);
            if (item && item.hit(x - item.x, y - item.y)) return i;
        }
        return -1;
    }

    function nextNumber() {
        let highest = 0;
        for (let i = 0; i < shapeModel.count; i++) {
            highest = Math.max(highest, JSON.parse(shapeModel.get(i).payload).number || 0);
        }
        return highest + 1;
    }

    function begin(x, y) {
        selectedIndex = -1;
        if (tool === "text") {
            textEditor.text = "";
            textEditor.x = x;
            textEditor.y = y - sizeFor("text") * 0.6;
            textEditor.visible = true;
            textEditor.forceActiveFocus();
            return;
        }
        let shape = { type: tool, color: String(strokeColor), stroke: sizeFor(tool), pts: [x, y] };
        if (tool === "marker") shape.number = nextNumber();
        if (tool === "rect" || tool === "ellipse") shape.fill = fillShapes;
        draft = shape;
    }

    function beginMove(index, x, y) {
        let row = shapeModel.get(index);
        selectedIndex = index;
        moveIndex = index;
        moveOrigin = Qt.point(x, y);
        moveFrom = { x: row.dx, y: row.dy };
    }

    function update(x, y, constrain) {
        if (moveIndex >= 0) {
            shapeModel.setProperty(moveIndex, "dx", moveFrom.x + x - moveOrigin.x);
            shapeModel.setProperty(moveIndex, "dy", moveFrom.y + y - moveOrigin.y);
            return;
        }
        let pts = draft.pts;
        if (draft.type === "marker") {
            pts = [x, y];
        } else if (draft.type === "brush" || draft.type === "highlight") {
            if (Math.hypot(x - pts[pts.length - 2], y - pts[pts.length - 1]) < 2) return;
            pts = pts.concat([x, y]);
        } else {
            let dx = x - pts[0], dy = y - pts[1];
            if (constrain && (draft.type === "line" || draft.type === "arrow")) {
                let angle = Math.round(Math.atan2(dy, dx) / (Math.PI / 4)) * (Math.PI / 4);
                let length = Math.hypot(dx, dy);
                dx = Math.cos(angle) * length;
                dy = Math.sin(angle) * length;
            } else if (constrain) {
                let side = Math.max(Math.abs(dx), Math.abs(dy));
                dx = dx < 0 ? -side : side;
                dy = dy < 0 ? -side : side;
            }
            pts = [pts[0], pts[1], pts[0] + dx, pts[1] + dy];
        }
        draft = Object.assign({}, draft, { pts: pts });
    }

    function end() {
        if (moveIndex >= 0) {
            let row = shapeModel.get(moveIndex);
            if (row.dx !== moveFrom.x || row.dy !== moveFrom.y) {
                record({ kind: "move", index: moveIndex, from: moveFrom, to: { x: row.dx, y: row.dy } });
            }
            moveIndex = -1;
            return;
        }
        let shape = draft;
        draft = null;
        if (!shape) return;
        let freehand = shape.type === "brush" || shape.type === "highlight" || shape.type === "marker";
        if (freehand || (shape.pts.length === 4 && Math.hypot(shape.pts[2] - shape.pts[0], shape.pts[3] - shape.pts[1]) >= 3)) {
            add(shape);
        }
    }

    function commitText() {
        if (!textEditor.visible) return;
        textEditor.visible = false;
        if (textEditor.text.trim() === "") return;
        add({
            type: "text",
            color: String(textEditor.color),
            stroke: textEditor.font.pixelSize,
            text: textEditor.text,
            pts: [textEditor.x, textEditor.y]
        });
    }

    function grabLength(pixels, available, ratio) {
        let length = Math.ceil(pixels / ratio - 0.001);
        return Math.round(length * ratio) > available ? length - 1 : length;
    }

    function exportImage(rect, imageSize, callback) {
        let ratio = QsWindow.window.devicePixelRatio;
        let sx = imageSize.width / board.width, sy = imageSize.height / board.height;
        let left = Math.max(0, Math.round(rect.x * sx)), top = Math.max(0, Math.round(rect.y * sy));
        let right = Math.min(imageSize.width, Math.round((rect.x + rect.width) * sx));
        let bottom = Math.min(imageSize.height, Math.round((rect.y + rect.height) * sy));
        let grabSize = Qt.size(grabLength(right - left, imageSize.width, ratio), grabLength(bottom - top, imageSize.height, ratio));
        exportSize = Qt.size(Math.round(grabSize.width * ratio), Math.round(grabSize.height * ratio));
        left = Math.min(left, imageSize.width - exportSize.width);
        top = Math.min(top, imageSize.height - exportSize.height);
        exportRegion = Qt.rect(left / sx, top / sy, exportSize.width / sx, exportSize.height / sy);
        exporting = true;
        let started = viewport.grabToImage(result => {
            board.exporting = false;
            callback(result);
        }, grabSize);
        if (!started) exporting = false;
        return started;
    }

    ListModel { id: shapeModel }

    Item {
        id: viewport
        readonly property rect area: board.exporting ? board.exportRegion : board.region
        x: area.x
        y: area.y
        width: area.width
        height: area.height
        clip: true

        ShaderEffectSource {
            anchors.fill: parent
            visible: board.exporting
            sourceItem: board.exporting ? board.background : null
            sourceRect: board.exportRegion
            textureSize: board.exportSize
            smooth: false
        }

        Item {
            x: -viewport.x
            y: -viewport.y
            width: board.width
            height: board.height

            Repeater {
                id: shapes
                model: shapeModel
                delegate: AnnotationShape {
                    required property string payload
                    required property real dx
                    required property real dy
                    x: dx
                    y: dy
                    shape: JSON.parse(payload)
                    background: board.background
                }
            }

            AnnotationShape {
                visible: board.draft !== null
                shape: board.draft || ({})
                background: board.background
            }

            Rectangle {
                readonly property Item target: board.selectedIndex >= 0 ? shapes.itemAt(board.selectedIndex) : null
                visible: target !== null && !board.exporting
                x: target ? target.x + target.bounds.x - 4 : 0
                y: target ? target.y + target.bounds.y - 4 : 0
                width: target ? target.bounds.width + 8 : 0
                height: target ? target.bounds.height + 8 : 0
                color: "transparent"
                border.color: ThemeBackend.mauve
                border.width: 1
            }

            TextEdit {
                id: textEditor
                visible: false
                onVisibleChanged: if (!visible) focus = false
                color: board.strokeColor
                textFormat: TextEdit.PlainText
                renderType: TextEdit.QtRendering
                font.family: ThemeBackend.fontFamily
                font.weight: Font.DemiBold
                font.pixelSize: board.sizeFor("text")
                Keys.onPressed: (event) => {
                    if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                        board.commitText();
                        event.accepted = true;
                    }
                }
            }
        }
    }
}
