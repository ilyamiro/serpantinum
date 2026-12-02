import QtQuick
import "../../../"
import "../../../reusables"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent
    clip: true

    property bool previewMode: false

    property real minWidth: 100
    property real minHeight: 100
    property real maxWidth: 900
    property real maxHeight: 900
    property real minAspect: 0.7
    property real maxAspect: 1.3
    property bool isRound: false

    readonly property bool christmasRunning: Festive.decorations && root.visible

    property var currentTime: DateTime.now

    readonly property string hoursStr: {
        if (typeof DateTime !== "undefined" && DateTime.hour !== undefined && String(DateTime.hour) !== "") {
            return String(DateTime.hour).padStart(2, "0");
        }
        return String(currentTime.getHours()).padStart(2, "0");
    }

    readonly property string minutesStr: {
        if (typeof DateTime !== "undefined" && DateTime.minute !== undefined && String(DateTime.minute) !== "") {
            return String(DateTime.minute).padStart(2, "0");
        }
        return String(currentTime.getMinutes()).padStart(2, "0");
    }

    readonly property real hatRoom: Festive.decorations ? root.height * 0.08 : 0

    MaterialDigitGrid {
        id: digitGrid
        anchors.centerIn: parent
        anchors.verticalCenterOffset: root.hatRoom / 2
        hours: root.hoursStr
        minutes: root.minutesStr
        fitWidth: root.width * 0.94
        fitHeight: root.height * 0.94 - root.hatRoom
        colorA: ThemeBackend.onSurface ?? ThemeBackend.text
        colorB: Festive.decorations ? Festive.red : (ThemeBackend.primary ?? ThemeBackend.mauve)
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: 2
        sourceComponent: Component {
            Item {
                id: decorLayer
                enabled: false
                readonly property real u: Math.max(0.45, Math.min(width, height) / 140)
                readonly property int targetCol: I18n.rtl ? 1 : 0
                readonly property string targetChar: root.hoursStr.charAt(targetCol) || "0"
                readonly property int digitIdx: (targetChar >= "0" && targetChar <= "9") ? Number(targetChar) : 0
                readonly property var ink: digitGrid.inkRects[digitIdx]
                readonly property real inkW: ink ? ink.width * digitGrid.scaleFactor : digitGrid.cellW * 0.65
                readonly property real inkH: ink ? ink.height * digitGrid.scaleFactor : digitGrid.cellH * 0.85
                readonly property real inkX: digitGrid.x + targetCol * digitGrid.cellW + (digitGrid.cellW - inkW) / 2
                readonly property real inkY: digitGrid.y + digitGrid.cellH + (ink ? ink.y * digitGrid.scaleFactor : -inkH)

                WidgetTwinkleStars {
                    u: decorLayer.u
                    running: root.christmasRunning
                    maxOpacity: 0.6
                    seed: 431
                    customPoints: [
                        { fx: 0.92, fy: 0.10, size: 5.2, gold: true, period: 1350 },
                        { fx: 0.08, fy: 0.90, size: 4.8, gold: false, period: 1600 },
                        { fx: 0.50, fy: 0.05, size: 4.4, gold: true, period: 1800 }
                    ]
                }

                ClockDigitHat {
                    digit: decorLayer.targetChar
                    digitX: decorLayer.inkX
                    digitY: decorLayer.inkY
                    digitWidth: decorLayer.inkW
                    digitHeight: decorLayer.inkH
                    mirrored: I18n.rtl
                    running: root.christmasRunning
                    boundsWidth: decorLayer.width
                    boundsHeight: decorLayer.height
                }

                FestiveHolly {
                    u: Math.max(0.42, Math.min(decorLayer.width, decorLayer.height) / 150)
                    mirrored: !I18n.rtl
                    leafColor: Festive.green
                    berryColor: Festive.red
                    x: I18n.rtl ? 3 * u : Math.max(0, decorLayer.width - width - 3 * u)
                    y: Math.max(0, decorLayer.height - height - 3 * u)
                }
            }
        }
    }
}
