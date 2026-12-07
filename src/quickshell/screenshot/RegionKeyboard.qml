import QtQuick

Item {
    id: root

    property bool handling: false
    property int heldDirections: 0
    property int modifiers: Qt.NoModifier
    property double repeatAfter: 0

    signal nudge(int directions, string mode, int step)

    function direction(key) {
        switch (key) {
        case Qt.Key_A: return 1;
        case Qt.Key_D: return 2;
        case Qt.Key_W: return 4;
        case Qt.Key_S: return 8;
        default: return 0;
        }
    }

    function nudgeDirections(directions, step) {
        let mode = (root.modifiers & Qt.ControlModifier) ? "shrink"
            : (root.modifiers & Qt.ShiftModifier) ? "expand" : "move";
        root.nudge(directions, mode, step);
    }

    function selectionRect(rect, bounds, hasSelection, directions, mode, step) {
        function clamp(value, min, max) {
            return Math.max(min, Math.min(max, value));
        }

        function adjustAxis(start, end, limit, backward, forward, initialSize) {
            if (!hasSelection) {
                let size = Math.min(initialSize, limit);
                let first = Math.floor((limit - size) / 2);
                return [first, first + size];
            }

            let minSize = Math.min(10, limit);
            let first = clamp(Math.min(start, end), 0, limit - minSize);
            let last = clamp(Math.max(start, end), first + minSize, limit);
            if (mode === "move") {
                let delta = clamp((Number(forward) - Number(backward)) * step, -first, limit - last);
                return [first + delta, last + delta];
            }
            if (mode === "expand") {
                return [Math.max(0, first - (backward ? step : 0)), Math.min(limit, last + (forward ? step : 0))];
            }

            // The edge moves in the direction of the key, including when both edges shrink.
            let space = last - first - minSize;
            let amount = Math.min(step, backward && forward ? space / 2 : space);
            return [first + (forward ? amount : 0), last - (backward ? amount : 0)];
        }

        let horizontal = adjustAxis(rect.x, rect.x + rect.width, bounds.width, !!(directions & 1), !!(directions & 2), 400);
        let vertical = adjustAxis(rect.y, rect.y + rect.height, bounds.height, !!(directions & 4), !!(directions & 8), 300);
        return Qt.rect(horizontal[0], vertical[0], horizontal[1] - horizontal[0], vertical[1] - vertical[0]);
    }

    onHandlingChanged: if (!handling) heldDirections = 0
    onActiveFocusChanged: if (!activeFocus) heldDirections = 0

    Keys.onPressed: event => {
        if (!root.handling) return;
        let mask = root.direction(event.key);
        if (event.key === Qt.Key_Shift || event.key === Qt.Key_Control) {
            root.modifiers = event.modifiers | (event.key === Qt.Key_Shift ? Qt.ShiftModifier : Qt.ControlModifier);
        }
        if (!mask || (event.modifiers & ~(Qt.ShiftModifier | Qt.ControlModifier))) return;

        event.accepted = true;
        if (event.isAutoRepeat || (root.heldDirections & mask)) return;
        if (!root.heldDirections) root.repeatAfter = Date.now() + 250;
        root.modifiers = event.modifiers;
        root.heldDirections |= mask;
        root.nudgeDirections(mask, 10);
    }

    Keys.onReleased: event => {
        if (!root.handling || event.isAutoRepeat) return;
        if (event.key === Qt.Key_Shift || event.key === Qt.Key_Control) {
            root.modifiers = event.modifiers & ~(event.key === Qt.Key_Shift ? Qt.ShiftModifier : Qt.ControlModifier);
        }
        let mask = root.direction(event.key);
        if (!mask || !(root.heldDirections & mask)) return;
        root.heldDirections &= ~mask;
        event.accepted = true;
    }

    // One timer handles all held directions, independent of native key repeat.
    Timer {
        interval: 32
        repeat: true
        running: root.activeFocus && root.handling && root.heldDirections !== 0
        onTriggered: if (Date.now() >= root.repeatAfter) root.nudgeDirections(root.heldDirections, 40)
    }
}
