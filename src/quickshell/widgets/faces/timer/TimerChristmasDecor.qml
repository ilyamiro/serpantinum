pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: decorRoot
    anchors.fill: parent
    enabled: false

    property int fixedMode: 0
    property bool running: false
    property bool overlay: true

    readonly property real playSize: Scaler.s(64)
    readonly property real playX: (width - playSize) / 2
    readonly property real playY: height - Scaler.s(84)

    readonly property color accentColor: fixedMode === 1
        ? Festive.blue
        : (fixedMode === 2 ? (FocusTimer.pomoState === 1 ? Festive.green : Festive.red) : Festive.red)
    readonly property bool isActive: fixedMode === 1
        ? FocusTimer.isStopwatchRunning
        : (fixedMode === 2 ? FocusTimer.isPomoRunning : FocusTimer.isTimerRunning)
    readonly property string detailKind: fixedMode === 1 ? "holly" : (fixedMode === 2 ? "bow" : "star")

    Loader {
        active: !decorRoot.overlay
        x: decorRoot.playX
        y: decorRoot.playY
        width: decorRoot.playSize
        height: decorRoot.playSize
        enabled: false
        sourceComponent: Component {
            WidgetControlGlow {
                glowColor: decorRoot.accentColor
                activeGlow: decorRoot.isActive
                running: decorRoot.running
            }
        }
    }

    Loader {
        active: decorRoot.overlay
        anchors.fill: parent
        enabled: false
        sourceComponent: Component {
            Item {
                anchors.fill: parent
                enabled: false

                Item {
                    x: decorRoot.playX
                    y: decorRoot.playY
                    width: decorRoot.playSize
                    height: decorRoot.playSize
                    enabled: false

                    WidgetControlOver {
                        detailKind: decorRoot.detailKind
                        running: decorRoot.running
                        accentColor: decorRoot.accentColor
                        seed: 751 + decorRoot.fixedMode * 11
                    }
                }

                WidgetGarland {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    u: Scaler.s(1)
                    running: decorRoot.running
                    inset: Scaler.s(36)
                    hookY: Scaler.s(4)
                    sag: Scaler.s(5)
                    bulbScale: 0.72
                    seed: 757 + decorRoot.fixedMode * 7
                }

                FestiveHolly {
                    u: Scaler.s(0.72)
                    leafColor: Festive.green
                    berryColor: decorRoot.accentColor
                    mirrored: false
                    x: Scaler.s(14)
                    y: Scaler.s(4)
                }

                FestiveHolly {
                    u: Scaler.s(0.72)
                    leafColor: Festive.green
                    berryColor: decorRoot.accentColor
                    mirrored: true
                    x: parent.width - width - Scaler.s(14)
                    y: Scaler.s(4)
                }
            }
        }
    }
}
