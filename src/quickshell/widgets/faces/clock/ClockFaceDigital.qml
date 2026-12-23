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

    property real minWidth: 120
    property real minHeight: 60
    property real maxWidth: 1400
    property real maxHeight: 700
    property real minAspect: 1.2
    property real maxAspect: 5.0
    property bool isRound: false

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode

    Text {
        id: timeText
        anchors.fill: parent
        anchors.margins: Math.min(parent.width, parent.height) * 0.06
        text: DateTime.hour + DateTime.minute
        font.family: ThemeBackend.fontFamily
        font.pixelSize: height
        fontSizeMode: Text.Fit
        minimumPixelSize: 12
        font.weight: Font.Black
        font.letterSpacing: height * 0.01
        color: Festive.decorations
            ? Qt.tint(ThemeBackend.text, Qt.alpha(Festive.red, 0.12))
            : Qt.tint(ThemeBackend.text, Qt.alpha(ThemeBackend.mauve, 0.14))
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter

        layer.enabled: root.visible && width > 0 && height > 0
        layer.smooth: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: "#000000"
            shadowVerticalOffset: Scaler.s(3)
            shadowBlur: 0.55
            shadowOpacity: 0.5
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
                readonly property real u: Math.max(0.42, Math.min(width, height) / 110)

                FontMetrics {
                    id: fm
                    font.family: timeText.fontInfo.family !== "" ? timeText.fontInfo.family : timeText.font.family
                    font.weight: timeText.font.weight
                    font.letterSpacing: timeText.font.letterSpacing
                    font.pixelSize: Math.max(8, timeText.fontInfo.pixelSize > 0 ? timeText.fontInfo.pixelSize : timeText.font.pixelSize)
                }

                readonly property string fullStr: timeText.text || "0000"
                readonly property string targetChar: I18n.rtl ? fullStr.charAt(fullStr.length - 1) : fullStr.charAt(0)
                readonly property rect targetTight: {
                    let _f = fm.font;
                    let _a = fm.ascent;
                    let _pw = timeText.paintedWidth;
                    let _ph = timeText.paintedHeight;
                    return fm.tightBoundingRect(targetChar);
                }
                readonly property real textLeft: timeText.x + (timeText.width - timeText.paintedWidth) / 2
                readonly property real lineTop: timeText.y + (timeText.height - timeText.paintedHeight) / 2
                readonly property real baselineY: lineTop + fm.ascent
                readonly property real prefixAdvance: {
                    let _f = fm.font;
                    let _pw = timeText.paintedWidth;
                    return I18n.rtl ? fm.advanceWidth(fullStr.slice(0, Math.max(0, fullStr.length - 1))) : 0;
                }

                WidgetTwinkleStars {
                    u: decorLayer.u
                    running: root.christmasRunning
                    maxOpacity: 0.62
                    seed: 411
                    customPoints: [
                        { fx: 0.08, fy: 0.80, size: 5.2, gold: true, period: 1300 },
                        { fx: 0.92, fy: 0.22, size: 4.8, gold: false, period: 1550 },
                        { fx: 0.50, fy: 0.10, size: 4.4, gold: true, period: 1700 },
                        { fx: 0.82, fy: 0.84, size: 4.2, gold: false, period: 1400 }
                    ]
                }

                ClockDigitHat {
                    visible: decorLayer.height >= 48
                    digit: decorLayer.targetChar
                    digitX: decorLayer.textLeft + decorLayer.prefixAdvance + decorLayer.targetTight.x
                    digitY: decorLayer.baselineY + decorLayer.targetTight.y
                    digitWidth: decorLayer.targetTight.width
                    digitHeight: decorLayer.targetTight.height
                    mirrored: I18n.rtl
                    running: root.christmasRunning
                    boundsWidth: decorLayer.width
                    boundsHeight: decorLayer.height
                }

                FestiveHolly {
                    u: Math.max(0.38, Math.min(decorLayer.width, decorLayer.height) / 135)
                    mirrored: !I18n.rtl
                    leafColor: Festive.green
                    berryColor: Festive.red
                    x: I18n.rtl ? 2 * u : Math.max(0, decorLayer.width - width - 2 * u)
                    y: Math.max(0, decorLayer.height - height - 2 * u)
                }
            }
        }
    }
}
