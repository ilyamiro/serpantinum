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

    readonly property bool christmasRunning: Festive.decorations && root.visible
    readonly property bool isStacked: (width / height) < 1.25
    readonly property color hourColor: Festive.decorations ? Festive.red : ThemeBackend.mauve
    readonly property color minuteColor: ThemeBackend.text
    readonly property color dateColor: ThemeBackend.subtext0
    readonly property string stackedDateText: root.meridiemText !== "" ? root.meridiemText + "  ·  " + root.dateText : root.dateText

    property var currentTime: (typeof DateTime !== "undefined" && DateTime.now) ? DateTime.now : new Date()
    property string timeFormat: {
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.time && Config.rawSettings.bar.time.format !== undefined) {
            return Config.rawSettings.bar.time.format;
        }
        return "HH:mm:ss";
    }
    readonly property bool is12h: root.timeFormat.includes("h") || root.timeFormat.toLowerCase().includes("ap")
    readonly property string hourFmt: root.is12h ? (root.timeFormat.includes("hh") ? "hh" : "h") : (root.timeFormat.includes("H") && !root.timeFormat.includes("HH") ? "H" : "HH")
    readonly property string hoursText: Qt.formatDateTime(root.currentTime, root.hourFmt)
    readonly property string minutesText: Qt.formatDateTime(root.currentTime, "mm")
    readonly property string meridiemText: root.is12h ? Qt.formatDateTime(root.currentTime, "AP") : ""
    readonly property string dateText: root.currentTime.toLocaleDateString(Qt.locale(I18n.qtLocaleName), "dddd, d MMMM").toUpperCase()

    Connections {
        target: typeof DateTime !== "undefined" ? DateTime : null
        function onNowChanged() {
            root.currentTime = DateTime.now;
        }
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
            color: Qt.rgba(0, 0, 0, 0.32)
            text: parent.text
            z: -1
        }
    }

    ColumnLayout {
        visible: root.isStacked
        anchors.centerIn: parent
        spacing: Scaler.s(8)
        scale: Math.min(root.width / Math.max(1, implicitWidth), root.height / Math.max(1, implicitHeight))

        ShadowText {
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: -Scaler.s(28)
            text: root.hoursText
            color: root.hourColor
            font.pixelSize: Scaler.s(150)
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

    ColumnLayout {
        visible: !root.isStacked
        anchors.centerIn: parent
        spacing: Scaler.s(8)
        scale: Math.min(root.width / Math.max(1, implicitWidth), root.height / Math.max(1, implicitHeight))

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Scaler.s(4)

            ShadowText {
                text: root.hoursText
                color: root.hourColor
                font.pixelSize: Scaler.s(120)
            }

            ShadowText {
                Layout.alignment: Qt.AlignVCenter
                text: ":"
                color: root.dateColor
                font.pixelSize: Scaler.s(80)
            }

            ShadowText {
                text: root.minutesText
                color: root.minuteColor
                font.pixelSize: Scaler.s(120)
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

                SantaHat {
                    u: Math.max(0.42, Math.min(decorLayer.width, decorLayer.height) / 140)
                    swaying: root.christmasRunning
                    baseRotation: I18n.rtl ? 13 : -13
                    x: I18n.rtl
                        ? Math.max(0, decorLayer.width - width - (root.isStacked ? decorLayer.width * 0.12 : 4 * u))
                        : Math.min(decorLayer.width - width, root.isStacked ? decorLayer.width * 0.12 : 4 * u)
                    y: Math.max(0, 2 * u)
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
