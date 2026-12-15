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

    readonly property bool glassActive: ThemeBackend.liquidGlass

    color: ThemeBackend.liquidGlass
        ? ThemeBackend.glassAccent(highlight.accent, 0.86)
        : ((widget && widget.isCompact) ? Qt.lighter(highlight.accent, 1.05) : highlight.accent)
    border.width: ThemeBackend.liquidGlass ? 1 : 0
    border.color: Qt.rgba(1, 1, 1, 0.22)

    property int prevIdx: 0

    onCurIdxChanged: {
        if (curIdx >= 0 && prevIdx >= 0) {
            if (curIdx > prevIdx) {
                endAnim.duration = highlight.fastDuration;
                startAnim.duration = highlight.slowDuration;
            } else if (curIdx < prevIdx) {
                startAnim.duration = highlight.fastDuration;
                endAnim.duration = highlight.slowDuration;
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
    property real lift: (highlight.glassActive && isMoving) ? 1.0 : 0.0
    Behavior on lift { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
    scale: 1.0 + 0.14 * lift
    transformOrigin: Item.Center

    x: isVertical ? layoutOffsetX + (layoutWidth - width) / 2 : (useLayoutOffsetOnMain ? layoutOffsetX + actualStart : actualStart)
    y: isVertical ? (useLayoutOffsetOnMain ? layoutOffsetY + actualStart : actualStart) : layoutOffsetY + (layoutHeight - height) / 2
    width: isVertical ? crossThickness : actualEnd - actualStart
    height: isVertical ? actualEnd - actualStart : crossThickness

    opacity: (widget && widget.workspaceCount > 0 && widget.activeIndex >= 0) ? 1.0 : 0.0
    Behavior on opacity { NumberAnimation { duration: highlight.opacityDuration } }
}
