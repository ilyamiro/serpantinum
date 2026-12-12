import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../../reusables"
import "../../../"
import "../../"

BarFaceBase {
    id: root

    readonly property bool isRecording: RecordingState.isRecording
    readonly property string recTimeFormatted: RecordingState.recTimeFormatted

    SubscriptionGate {
        target: RecordingState
        wanted: root.moduleActive
    }

    readonly property var timerEntries: FocusTimer.entries
    readonly property bool isTimerActive: timerEntries.length > 0
    readonly property color greenColor: (typeof ThemeBackend !== "undefined" && ThemeBackend.green !== undefined) ? ThemeBackend.green : Qt.rgba(166/255, 227/255, 161/255, 1.0)

    readonly property bool hasActiveContent: isRecording || isTimerActive

    property alias recRow: recLayout
    property alias recCol: recLayout
    property alias timerRow: timerLayout
    property alias timerCol: timerLayout

    property real lengthPadding: s(isCompact ? 10 : 12)
    property real innerSpacing: isVertical ? s(isCompact ? 8 : 10) : s(isCompact ? 10 : 12)

    property real recLength: isRecording ? (isVertical ? recLayout.implicitHeight : recLayout.implicitWidth) : 0
    property real timerLength: isTimerActive ? (isVertical ? timerLayout.implicitHeight : timerLayout.implicitWidth) : 0
    property real activeSpacing: (isRecording && isTimerActive) ? innerSpacing : 0
    property real targetLength: hasActiveContent ? (recLength + timerLength + activeSpacing + (lengthPadding * 2)) : 0
    property bool showLayout: false
    property bool isFaceVisible: showLayout && hasActiveContent && targetLength > 0

    implicitWidth: isVertical ? (parent ? parent.width : 0) : targetLength
    implicitHeight: isVertical ? targetLength : (parent ? parent.height : 0)

    Timer {
        running: barWindow && barWindow.isStartupReady
        interval: 120
        onTriggered: root.showLayout = true
    }

    Item {
        id: topArea
        anchors.fill: parent

        AxisFlow {
            id: centerActiveLayout
            vertical: root.isVertical
            horizontalItemAlignment: Grid.AlignHCenter
            anchors.centerIn: parent
            spacing: root.innerSpacing

            AxisFlow {
                id: recLayout
                vertical: root.isVertical
                horizontalItemAlignment: Grid.AlignHCenter
                verticalItemAlignment: Grid.AlignVCenter
                spacing: root.isVertical ? root.s(root.isCompact ? 3 : 4) : root.s(root.isCompact ? 5 : 6)
                visible: root.isRecording
                opacity: root.isRecording ? 1.0 : 0.0
                Behavior on opacity {
                    enabled: barWindow ? !barWindow.positionChanging : true
                    NumberAnimation { duration: 250 }
                }

                Rectangle {
                    id: recDot
                    width: root.s(root.isCompact ? 8 : 10)
                    height: root.s(root.isCompact ? 8 : 10)
                    radius: width * 0.5
                    color: root.isCompact ? Qt.lighter(ThemeBackend.red, 1.08) : ThemeBackend.red

                    SequentialAnimation on opacity {
                        running: root.isRecording && root.visible && root.moduleActive && (!root.barWindow || root.barWindow.isRevealed !== false)
                        loops: Animation.Infinite
                        onRunningChanged: if (!running) recDot.opacity = 1.0
                        NumberAnimation { to: 0.3; duration: 600; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0; duration: 600; easing.type: Easing.InOutSine }
                    }
                }

                Text {
                    id: recText
                    text: root.recTimeFormatted
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.isVertical ? root.s(root.isCompact ? 11 : 12) : root.s(root.isCompact ? 13 : 14)
                    font.weight: Font.Bold
                    color: root.isCompact ? Qt.lighter(ThemeBackend.red, 1.08) : ThemeBackend.red
                }
            }

            AxisFlow {
                id: timerLayout
                vertical: root.isVertical
                horizontalItemAlignment: Grid.AlignHCenter
                spacing: root.innerSpacing
                visible: root.isTimerActive

                Repeater {
                    model: root.timerEntries.length

                    AxisFlow {
                        id: timerItem
                        vertical: root.isVertical
                        horizontalItemAlignment: Grid.AlignHCenter
                        verticalItemAlignment: Grid.AlignVCenter
                        required property int index
                        readonly property var entry: root.timerEntries[index] || ({ icon: "", time: "", colorType: "" })
                        readonly property color entryColor: entry.colorType === "green" ? root.greenColor : ThemeBackend.mauve
                        spacing: root.isVertical ? root.s(root.isCompact ? 3 : 4) : root.s(root.isCompact ? 5 : 6)

                        Text {
                            text: timerItem.entry.icon
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: root.isVertical ? root.s(root.isCompact ? 10 : 11) : root.s(root.isCompact ? 11 : 12)
                            color: root.isCompact ? Qt.lighter(timerItem.entryColor, 1.08) : timerItem.entryColor
                            Behavior on color { ColorAnimation { duration: 250 } }
                        }

                        Text {
                            text: timerItem.entry.time
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.isVertical ? root.s(root.isCompact ? 11 : 12) : root.s(root.isCompact ? 13 : 14)
                            font.weight: Font.Bold
                            color: root.isCompact ? Qt.lighter(timerItem.entryColor, 1.08) : timerItem.entryColor
                            Behavior on color { ColorAnimation { duration: 250 } }
                        }
                    }
                }
            }
        }
    }
}
