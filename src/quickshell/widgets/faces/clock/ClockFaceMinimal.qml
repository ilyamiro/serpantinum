import QtQuick
import QtQuick.Effects
import "../../../reusables"
import "../../../"
import "../christmas"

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

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode

    Text {
        id: timeText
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
                readonly property real u: Math.max(0.38, Math.min(width, height) / 96)

                FontMetrics {
                    id: fm
                    font.family: timeText.fontInfo.family !== "" ? timeText.fontInfo.family : timeText.font.family
                    font.weight: timeText.font.weight
                    font.pixelSize: Math.max(8, timeText.fontInfo.pixelSize > 0 ? timeText.fontInfo.pixelSize : timeText.font.pixelSize)
                }

                readonly property string fullStr: timeText.text || "00:00"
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
                    maxOpacity: 0.58
                    seed: 419
                    customPoints: [
                        { fx: 0.92, fy: 0.22, size: 4.8, gold: true, period: 1450 },
                        { fx: 0.08, fy: 0.80, size: 4.4, gold: false, period: 1650 },
                        { fx: 0.88, fy: 0.82, size: 4.0, gold: true, period: 1850 }
                    ]
                }

                ClockDigitHat {
                    visible: decorLayer.height >= 40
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
            }
        }
    }
}
