import QtQuick
import QtQuick.Layouts
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent

    property bool previewMode: false

    property real minWidth: 160
    property real minHeight: 80
    property real maxWidth: 1600
    property real maxHeight: 800
    property real minAspect: 0.8
    property real maxAspect: 2.8
    property bool isRound: false

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode
    readonly property bool isStacked: (width / height) < 1.25
    readonly property color hourColor: Festive.decorations ? Festive.red : (ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.mauve)
    readonly property color minuteColor: ThemeBackend.text
    readonly property color dateColor: ThemeBackend.liquidGlass ? Qt.alpha(ThemeBackend.text, 0.90) : ThemeBackend.subtext0
    readonly property string stackedDateText: root.meridiemText !== "" ? root.meridiemText + "  ·  " + root.dateText : root.dateText

    readonly property string timeFormat: (typeof DateTime !== "undefined" && DateTime.timeFormat) ? DateTime.timeFormat : "HH:mm:ss"
    readonly property bool is12h: root.timeFormat.includes("h") || root.timeFormat.toLowerCase().includes("ap")
    readonly property string hourFmt: root.is12h ? (root.timeFormat.includes("hh") ? "hh" : "h") : (root.timeFormat.includes("H") && !root.timeFormat.includes("HH") ? "H" : "HH")
    readonly property string hoursText: {
        let h24 = (typeof DateTime !== "undefined") ? DateTime.currentHour24 : (new Date()).getHours();
        if (root.is12h) {
            let h12 = String(h24 % 12 || 12);
            return root.hourFmt === "hh" ? h12.padStart(2, "0") : h12;
        }
        let hs = String(h24);
        return root.hourFmt === "HH" ? hs.padStart(2, "0") : hs;
    }
    readonly property string minutesText: {
        let m = (typeof DateTime !== "undefined") ? DateTime.currentMinuteInt : (new Date()).getMinutes();
        return String(m).padStart(2, "0");
    }
    readonly property string meridiemText: {
        if (!root.is12h) return "";
        let h24 = (typeof DateTime !== "undefined") ? DateTime.currentHour24 : (new Date()).getHours();
        return h24 >= 12 ? "PM" : "AM";
    }
    readonly property string dateKey: (typeof DateTime !== "undefined" && DateTime.dateKey !== "") ? DateTime.dateKey : Qt.formatDate(new Date(), "yyyy-MM-dd")
    readonly property string dateText: {
        let p = root.dateKey.split("-");
        let d = new Date(parseInt(p[0]), parseInt(p[1]) - 1, parseInt(p[2]));
        return d.toLocaleDateString(Qt.locale(I18n.qtLocaleName), "dddd, d MMMM").toUpperCase();
    }

    component ShadowText: Text {
        font.family: ThemeBackend.fontFamily
        font.weight: Font.Bold

        Text {
            anchors.fill: parent
            anchors.topMargin: Scaler.s(3)
            anchors.bottomMargin: -Scaler.s(3)
            font.family: parent.font.family
            font.pixelSize: parent.font.pixelSize
            font.weight: parent.font.weight
            font.letterSpacing: parent.font.letterSpacing
            color: ThemeBackend.liquidGlass ? Qt.rgba(0, 0, 0, ThemeBackend.isLightTheme ? 0.16 : 0.45) : Qt.rgba(0, 0, 0, 0.32)
            text: parent.text
            z: -1
        }
    }

    component HourHatOverlay: Loader {
        id: hatLoader
        required property var targetText
        property bool rightSide: false
        anchors.fill: parent
        z: 5
        sourceComponent: Component {
            Item {
                id: hatWrap
                anchors.fill: parent
                enabled: false

                FontMetrics {
                    id: fm
                    font.family: hatLoader.targetText.fontInfo.family !== "" ? hatLoader.targetText.fontInfo.family : hatLoader.targetText.font.family
                    font.weight: hatLoader.targetText.font.weight
                    font.pixelSize: hatLoader.targetText.font.pixelSize
                }

                readonly property string txt: hatLoader.targetText.text || "0"
                readonly property string ch: hatLoader.rightSide ? txt.charAt(txt.length - 1) : txt.charAt(0)
                readonly property rect tb: {
                    let _f = fm.font;
                    let _a = fm.ascent;
                    let _pw = hatLoader.targetText.paintedWidth;
                    let _ph = hatLoader.targetText.paintedHeight;
                    return fm.tightBoundingRect(ch);
                }
                readonly property real textLeft: (hatWrap.width - hatLoader.targetText.paintedWidth) / 2
                readonly property real lineTop: (hatWrap.height - hatLoader.targetText.paintedHeight) / 2
                readonly property real baselineY: lineTop + fm.ascent
                readonly property real prefixAdvance: {
                    let _f = fm.font;
                    let _pw = hatLoader.targetText.paintedWidth;
                    return hatLoader.rightSide ? fm.advanceWidth(txt.slice(0, Math.max(0, txt.length - 1))) : 0;
                }

                ClockDigitHat {
                    digit: hatWrap.ch
                    digitX: hatWrap.textLeft + hatWrap.prefixAdvance + hatWrap.tb.x
                    digitY: hatWrap.baselineY + hatWrap.tb.y
                    digitWidth: hatWrap.tb.width
                    digitHeight: hatWrap.tb.height
                    mirrored: hatLoader.rightSide
                    running: root.christmasRunning
                    minY: -hatWrap.height * 0.25
                    boundsWidth: hatWrap.width + width
                    boundsHeight: hatWrap.height
                }
            }
        }
    }

    Loader {
        anchors.centerIn: parent
        active: root.isStacked
        sourceComponent: Component {
            ColumnLayout {
                spacing: Scaler.s(8)
                scale: Math.min(root.width / Math.max(1, implicitWidth), root.height / Math.max(1, implicitHeight))

                ShadowText {
                    id: stackedHours
                    Layout.alignment: Qt.AlignHCenter
                    Layout.bottomMargin: -Scaler.s(28)
                    text: root.hoursText
                    color: root.hourColor
                    font.pixelSize: Scaler.s(150)

                    HourHatOverlay {
                        active: Festive.decorations && root.isStacked
                        targetText: stackedHours
                        rightSide: I18n.rtl
                    }
                }

                ShadowText {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.minutesText
                    color: root.minuteColor
                    font.pixelSize: Scaler.s(150)
                }

                ShadowText {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.stackedDateText
                    color: root.dateColor
                    font.pixelSize: Scaler.s(16)
                    font.weight: Font.Medium
                    font.letterSpacing: 1.4
                }
            }
        }
    }

    Loader {
        anchors.centerIn: parent
        active: !root.isStacked
        sourceComponent: Component {
            ColumnLayout {
                spacing: Scaler.s(8)
                scale: Math.min(root.width / Math.max(1, implicitWidth), root.height / Math.max(1, implicitHeight))

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Scaler.s(4)

                    ShadowText {
                        id: wideHours
                        text: root.hoursText
                        color: root.hourColor
                        font.pixelSize: Scaler.s(120)

                        HourHatOverlay {
                            active: Festive.decorations && !root.isStacked && !I18n.rtl
                            targetText: wideHours
                            rightSide: false
                        }
                    }

                    ShadowText {
                        Layout.alignment: Qt.AlignVCenter
                        text: ":"
                        color: root.dateColor
                        font.pixelSize: Scaler.s(80)
                    }

                    ShadowText {
                        id: wideMinutes
                        text: root.minutesText
                        color: root.minuteColor
                        font.pixelSize: Scaler.s(120)

                        HourHatOverlay {
                            active: Festive.decorations && !root.isStacked && I18n.rtl
                            targetText: wideMinutes
                            rightSide: true
                        }
                    }

                    ShadowText {
                        visible: text !== ""
                        Layout.alignment: Qt.AlignBottom
                        Layout.bottomMargin: Scaler.s(24)
                        text: root.meridiemText
                        color: root.dateColor
                        font.pixelSize: Scaler.s(28)
                    }
                }

                ShadowText {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.dateText
                    color: root.dateColor
                    font.pixelSize: Scaler.s(16)
                    font.weight: Font.Medium
                    font.letterSpacing: 1.4
                }
            }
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
                readonly property real u: Math.max(0.45, Math.min(width, height) / 140)

                WidgetTwinkleStars {
                    u: decorLayer.u
                    running: root.christmasRunning
                    maxOpacity: 0.62
                    seed: 443
                    customPoints: root.isStacked ? [
                        { fx: 0.14, fy: 0.22, size: 5.2, gold: true, period: 1350 },
                        { fx: 0.86, fy: 0.18, size: 4.8, gold: false, period: 1550 },
                        { fx: 0.12, fy: 0.72, size: 4.6, gold: true, period: 1700 },
                        { fx: 0.88, fy: 0.68, size: 5.0, gold: false, period: 1450 }
                    ] : [
                        { fx: 0.07, fy: 0.76, size: 5.0, gold: true, period: 1350 },
                        { fx: 0.93, fy: 0.20, size: 4.8, gold: false, period: 1550 },
                        { fx: 0.50, fy: 0.08, size: 4.4, gold: true, period: 1700 },
                        { fx: 0.92, fy: 0.78, size: 4.6, gold: false, period: 1450 }
                    ]
                }

                FestiveHolly {
                    u: Math.max(0.40, Math.min(decorLayer.width, decorLayer.height) / 155)
                    mirrored: !I18n.rtl
                    leafColor: Festive.green
                    berryColor: Festive.red
                    x: I18n.rtl ? 4 * u : Math.max(0, decorLayer.width - width - 4 * u)
                    y: Math.max(0, decorLayer.height - height - 2 * u)
                }
            }
        }
    }
}
