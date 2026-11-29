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

    MaterialDigitGrid {
        anchors.centerIn: parent
        hours: root.hoursStr
        minutes: root.minutesStr
        fitWidth: root.width * 0.94
        fitHeight: root.height * 0.94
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

                SantaHat {
                    u: Math.max(0.42, Math.min(decorLayer.width, decorLayer.height) / 155)
                    swaying: root.christmasRunning
                    baseRotation: I18n.rtl ? 13 : -13
                    x: I18n.rtl ? Math.max(0, decorLayer.width - width - 3 * u) : Math.min(decorLayer.width - width, 3 * u)
                    y: Math.max(0, 2 * u)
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
