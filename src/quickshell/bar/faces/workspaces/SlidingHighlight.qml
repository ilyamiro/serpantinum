import QtQuick
import "../../../reusables"
import "../../../"

Rectangle {
    id: highlight

    property var widget: null
    readonly property color accent: widget && widget.moduleAccent !== undefined ? widget.moduleAccent : ThemeBackend.mauve
    property bool isVertical: false
    property real crossThickness: 18
    property real layoutOffsetX: 0
    property real layoutOffsetY: 0
    property real layoutWidth: 0
    property real layoutHeight: 0
    property real targetStart: 0
    property real targetEnd: 0
    property int curIdx: -1
    property int fastDuration: 200
    property int slowDuration: 350
    property int baseDuration: 250
    property int slideEasing: Easing.OutExpo
    property int opacityDuration: 250
    property bool useLayoutOffsetOnMain: false
    property bool monochrome: false

    readonly property bool glassActive: ThemeBackend.liquidGlass

    color: ThemeBackend.liquidGlass
        ? (highlight.monochrome ? ThemeBackend.text : ThemeBackend.glassAccent(highlight.accent, 0.86))
        : ((widget && widget.isCompact) ? Qt.lighter(highlight.accent, 1.05) : highlight.accent)

    property int prevIdx: 0

    onCurIdxChanged: {
        if (curIdx >= 0 && prevIdx >= 0) {
            if (curIdx > prevIdx) {
                endAnim.duration = highlight.fastDuration;
                endAnim.easing.type = Easing.OutCubic;
                endAnim.easing.overshoot = 0;
                startAnim.duration = highlight.slowDuration;
                startAnim.easing.type = ThemeBackend.liquidGlass ? Easing.OutBack : highlight.slideEasing;
                startAnim.easing.overshoot = ThemeBackend.liquidGlass ? 0.72 : 0;
            } else if (curIdx < prevIdx) {
                startAnim.duration = highlight.fastDuration;
                startAnim.easing.type = Easing.OutCubic;
                startAnim.easing.overshoot = 0;
                endAnim.duration = highlight.slowDuration;
                endAnim.easing.type = ThemeBackend.liquidGlass ? Easing.OutBack : highlight.slideEasing;
                endAnim.easing.overshoot = ThemeBackend.liquidGlass ? 0.72 : 0;
            }
        }
        if (curIdx >= 0) {
            prevIdx = curIdx;
        }
    }

    property real actualStart: targetStart
    property real actualEnd: targetEnd

    Behavior on actualStart { NumberAnimation { id: startAnim; duration: highlight.baseDuration; easing.type: highlight.slideEasing } }
    Behavior on actualEnd { NumberAnimation { id: endAnim; duration: highlight.baseDuration; easing.type: highlight.slideEasing } }

    readonly property bool isMoving: Math.abs(actualStart - targetStart) > 0.5 || Math.abs(actualEnd - targetEnd) > 0.5
    readonly property real targetSpan: Math.max(1, targetEnd - targetStart)
    readonly property real stretchNorm: Math.min(1, Math.max(0, ((actualEnd - actualStart) - targetSpan) / Math.max(12, targetSpan)))
    property real lift: (highlight.glassActive && isMoving) ? 1.0 : 0.0
    Behavior on lift { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    transform: Scale {
        origin.x: highlight.width * 0.5
        origin.y: highlight.height * 0.5
        xScale: highlight.isVertical ? (1.0 + 0.08 * highlight.lift - 0.08 * highlight.stretchNorm) : (1.0 + 0.14 * highlight.lift)
        yScale: highlight.isVertical ? (1.0 + 0.14 * highlight.lift) : (1.0 + 0.08 * highlight.lift - 0.08 * highlight.stretchNorm)
    }

    x: isVertical ? layoutOffsetX + (layoutWidth - width) / 2 : (useLayoutOffsetOnMain ? layoutOffsetX + actualStart : actualStart)
    y: isVertical ? (useLayoutOffsetOnMain ? layoutOffsetY + actualStart : actualStart) : layoutOffsetY + (layoutHeight - height) / 2
    width: isVertical ? crossThickness : actualEnd - actualStart
    height: isVertical ? actualEnd - actualStart : crossThickness

    opacity: (widget && widget.workspaceCount > 0 && widget.activeIndex >= 0) ? 1.0 : 0.0
    Behavior on opacity { NumberAnimation { duration: highlight.opacityDuration } }
}
