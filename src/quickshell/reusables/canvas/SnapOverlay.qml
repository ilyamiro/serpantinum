import QtQuick
import "../../"

Item {
    id: snapOverlay
    anchors.fill: parent
    z: 100000

    property var guideLines: []
    property var measureLines: []
    property real unit: 1.0

    function s(val) { return Scaler.s(val) * snapOverlay.unit; }

    readonly property real lineWidth: s(1)
    readonly property real capLength: s(7)

    readonly property int guideCount: snapOverlay.guideLines ? snapOverlay.guideLines.length : 0
    readonly property int measureCount: snapOverlay.measureLines ? snapOverlay.measureLines.length : 0
    property int guidePoolSize: 0
    property int measurePoolSize: 0

    onGuideCountChanged: if (guideCount > guidePoolSize) guidePoolSize = guideCount
    onMeasureCountChanged: if (measureCount > measurePoolSize) measurePoolSize = measureCount

    Repeater {
        model: snapOverlay.guidePoolSize
        delegate: Rectangle {
            required property int index
            readonly property var entry: (snapOverlay.guideLines && index < snapOverlay.guideLines.length) ? snapOverlay.guideLines[index] : null
            visible: entry !== null
            x: entry && entry.x !== undefined ? entry.x : 0
            y: entry && entry.y !== undefined ? entry.y : 0
            width: entry && entry.w !== undefined ? entry.w : 0
            height: entry && entry.h !== undefined ? entry.h : 0
            color: ThemeBackend.mauve
        }
    }

    Repeater {
        model: snapOverlay.measurePoolSize
        delegate: Item {
            id: measure
            required property int index
            readonly property var entry: (snapOverlay.measureLines && index < snapOverlay.measureLines.length) ? snapOverlay.measureLines[index] : null
            readonly property bool horizontal: !!(entry && entry.horizontal)
            readonly property real lineLen: entry && entry.length !== undefined ? entry.length : 0
            readonly property bool labelFits: horizontal
                ? lineLen >= measureLabel.width + snapOverlay.capLength * 2
                : lineLen >= measureLabel.height + snapOverlay.capLength * 2

            visible: entry !== null
            x: entry && entry.x !== undefined ? entry.x : 0
            y: entry && entry.y !== undefined ? entry.y : 0
            width: horizontal ? lineLen : 0
            height: horizontal ? 0 : lineLen

            Rectangle {
                x: measure.horizontal ? 0 : -width / 2
                y: measure.horizontal ? -height / 2 : 0
                width: measure.horizontal ? measure.width : snapOverlay.lineWidth
                height: measure.horizontal ? snapOverlay.lineWidth : measure.height
                color: ThemeBackend.mauve
            }

            Rectangle {
                width: measure.horizontal ? snapOverlay.lineWidth : snapOverlay.capLength
                height: measure.horizontal ? snapOverlay.capLength : snapOverlay.lineWidth
                x: -width / 2
                y: -height / 2
                color: ThemeBackend.mauve
            }

            Rectangle {
                width: measure.horizontal ? snapOverlay.lineWidth : snapOverlay.capLength
                height: measure.horizontal ? snapOverlay.capLength : snapOverlay.lineWidth
                x: measure.horizontal ? measure.width - width / 2 : -width / 2
                y: measure.horizontal ? -height / 2 : measure.height - height / 2
                color: ThemeBackend.mauve
            }

            Rectangle {
                id: measureLabel
                width: measureText.implicitWidth + snapOverlay.s(12)
                height: snapOverlay.s(20)
                radius: Math.min(ThemeBackend.borderRadius * snapOverlay.unit, height / 2)
                color: ThemeBackend.mauve
                x: measure.horizontal
                    ? (measure.width - width) / 2
                    : (measure.labelFits ? -width / 2 : snapOverlay.s(6))
                y: measure.horizontal
                    ? (measure.labelFits ? -height / 2 : -height - snapOverlay.s(6))
                    : (measure.height - height) / 2

                Text {
                    id: measureText
                    anchors.centerIn: parent
                    text: measure.entry && measure.entry.value !== undefined ? measure.entry.value : ""
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: snapOverlay.s(11)
                    font.bold: true
                    color: ThemeBackend.crust
                }
            }
        }
    }
}
