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

    property real minWidth: 60
    property real minHeight: 30
    property real maxWidth: 2000
    property real maxHeight: 800
    property real minAspect: 0.2
    property real maxAspect: 20.0
    property bool isRound: false

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode

    property string textContent: ""
    property string fontFamily: ""

    readonly property string fontPath: root.fontFamily !== "" && ThemeBackend.availableFontPaths ? (ThemeBackend.availableFontPaths[root.fontFamily.toLowerCase()] || "") : ""

    readonly property bool isEmpty: root.textContent.trim() === ""

    FontLoader {
        source: root.fontPath !== "" ? ("file://" + root.fontPath) : ""
    }

    Text {
        anchors.fill: parent
        anchors.margins: Math.min(parent.width, parent.height) * 0.05
        text: root.isEmpty ? I18n.t("widgets.text.placeholder", "Enter text") : root.textContent
        font.family: root.fontFamily !== "" ? root.fontFamily : ThemeBackend.fontFamily
        font.pixelSize: height
        fontSizeMode: Text.Fit
        minimumPixelSize: 8
        font.weight: Font.Bold
        color: ThemeBackend.text
        opacity: root.isEmpty ? 0.4 : 1.0
        wrapMode: Text.Wrap
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter

        layer.enabled: root.visible && width > 0 && height > 0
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
                readonly property real u: Math.max(0.36, Math.min(width, height) / 90)

                FestiveHolly {
                    visible: decorLayer.height >= 36
                    u: Math.max(0.32, Math.min(decorLayer.width, decorLayer.height) / 110)
                    mirrored: I18n.rtl
                    leafColor: Festive.green
                    berryColor: Festive.red
                    x: I18n.rtl ? Math.max(0, decorLayer.width - width - 2 * u) : 2 * u
                    y: 2 * u
                }

                WidgetTwinkleStars {
                    u: decorLayer.u
                    running: root.christmasRunning
                    maxOpacity: 0.58
                    seed: 463
                    customPoints: I18n.rtl ? [
                        { fx: 0.07, fy: 0.82, size: 5.2, gold: true, period: 1350 },
                        { fx: 0.08, fy: 0.18, size: 4.2, gold: false, period: 1650 },
                        { fx: 0.92, fy: 0.84, size: 4.0, gold: true, period: 1850 }
                    ] : [
                        { fx: 0.93, fy: 0.82, size: 5.2, gold: true, period: 1350 },
                        { fx: 0.92, fy: 0.18, size: 4.2, gold: false, period: 1650 },
                        { fx: 0.08, fy: 0.84, size: 4.0, gold: true, period: 1850 }
                    ]
                }
            }
        }
    }
}
