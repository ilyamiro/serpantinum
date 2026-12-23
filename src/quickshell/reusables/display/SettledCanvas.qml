import QtQuick

Canvas {
    id: canvas
    property real targetWidth: 0
    property real targetHeight: 0
    property real initialWidth: targetWidth
    property real initialHeight: targetHeight

    transform: Scale {
        xScale: canvas.width > 0 ? canvas.targetWidth / canvas.width : 1
        yScale: canvas.height > 0 ? canvas.targetHeight / canvas.height : 1
    }

    function settle() {
        width = targetWidth;
        height = targetHeight;
    }

    function scheduleSettle() {
        if (width <= 0 || height <= 0 || targetWidth > width * 1.5 || targetHeight > height * 1.5) settle();
        else if (width !== targetWidth || height !== targetHeight) settleTimer.restart();
    }

    onTargetWidthChanged: scheduleSettle()
    onTargetHeightChanged: scheduleSettle()

    Component.onCompleted: {
        width = initialWidth > 0 ? initialWidth : targetWidth;
        height = initialHeight > 0 ? initialHeight : targetHeight;
        scheduleSettle();
    }

    Timer {
        id: settleTimer
        interval: 150
        onTriggered: canvas.settle()
    }
}
