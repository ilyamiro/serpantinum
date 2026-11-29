import QtQuick
import QtQuick.Effects
import "../../../reusables"
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent
    clip: true

    property bool previewMode: false

    property real minWidth: 80
    property real minHeight: 40
    property real maxWidth: 1200
    property real maxHeight: 600
    property real minAspect: 1.2
    property real maxAspect: 5.0
    property bool isRound: false

    readonly property bool christmasRunning: Festive.decorations && root.visible

    Text {
        anchors.fill: parent
        anchors.margins: Math.min(parent.width, parent.height) * 0.05
        text: DateTime.time
        font.family: ThemeBackend.fontFamily
        font.pixelSize: height
        fontSizeMode: Text.Fit
        minimumPixelSize: 10
        font.weight: Font.Black
        color: ThemeBackend.text
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter

        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: "#000000"
            shadowVerticalOffset: Scaler.s(1.5)
            shadowHorizontalOffset: 0
            shadowBlur: 0.35
            shadowOpacity: 0.55
        }
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: 2
        sourceComponent: Component {
            Item {
                id: decorLayer
                enabled: false
                readonly property real u: Math.max(0.38, Math.min(width, height) / 96)

                WidgetTwinkleStars {
                    u: decorLayer.u
                    running: root.christmasRunning
                    maxOpacity: 0.58
                    seed: 419
                    customPoints: [
                        { fx: 0.92, fy: 0.22, size: 4.8, gold: true, period: 1450 },
                        { fx: 0.08, fy: 0.80, size: 4.4, gold: false, period: 1650 },
                        { fx: 0.88, fy: 0.82, size: 4.0, gold: true, period: 1850 }
                    ]
                }

                SantaHat {
                    visible: decorLayer.height >= 44
                    u: Math.max(0.36, Math.min(decorLayer.width, decorLayer.height) / 115)
                    swaying: root.christmasRunning
                    baseRotation: I18n.rtl ? 12 : -12
                    x: I18n.rtl ? Math.max(0, decorLayer.width - width - 2 * u) : Math.min(decorLayer.width - width, 2 * u)
                    y: Math.max(0, 1.5 * u)
                }
            }
        }
    }
}
