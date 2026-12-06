import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Services.Mpris
import "../../../reusables"
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent
    clip: true

    property bool previewMode: false

    readonly property bool christmasRunning: Festive.decorations && root.visible
    readonly property real decorU: Math.max(0.5, Math.min(root.width, root.height) / 140)

    property real minWidth: 180
    property real minHeight: 60
    property real maxWidth: 2400
    property real maxHeight: 1200
    property real minAspect: 0.5
    property real maxAspect: 8.0
    property bool isRound: false

    SubscriptionGate {
        target: Lyrics
        wanted: root.visible && !root.previewMode
    }

    property int lyricsLines: 1
    property string lyricsAlignment: "left"
    property bool hideText: false
    property real lyricsFontSize: 100

    function getThemePrimaryColor() {
        if (typeof ThemeBackend !== "undefined") {
            if (ThemeBackend.primary) return Qt.color(ThemeBackend.primary);
            if (ThemeBackend.blue) return Qt.color(ThemeBackend.blue);
            if (ThemeBackend.mauve) return Qt.color(ThemeBackend.mauve);
        }
        if (typeof MprisController !== "undefined" && MprisController.primaryColor) {
            return Qt.color(MprisController.primaryColor);
        }
        return Qt.color("#89b4fa");
    }

    readonly property color primaryColor: getThemePrimaryColor()
    readonly property color activeLineColor: root.primaryColor

    readonly property real sideMargin: Math.max(Scaler.s(12), root.width * 0.05)
    readonly property real refWidth: Scaler.s(320)
    readonly property real refHeight: Scaler.s(100)
    readonly property real effectiveSize: Math.sqrt((root.width / Math.max(1, refWidth)) * (root.height / Math.max(1, refHeight)))
    readonly property real fontScale: Math.pow(Math.max(0.3, effectiveSize), 0.38)

    readonly property real baseActiveFont: Math.max(Scaler.s(11), Math.min(root.height * 0.24, Scaler.s(15) * fontScale)) * Math.max(50, Math.min(200, root.lyricsFontSize)) / 100

    LyricsView {
        id: lyricsViewport
        anchors.fill: parent
        alignment: root.lyricsAlignment
        visible: opacity > 0.0
        opacity: (Lyrics.isMediaActive && Lyrics.hasLyrics) ? 1.0 : 0.0
        linesBehind: Math.max(0, Math.min(4, Math.round(root.lyricsLines)))
        linesAfter: Math.max(0, Math.min(4, Math.round(root.lyricsLines)))
        sideMargin: root.sideMargin
        baseActiveFont: root.baseActiveFont
        lineHeight: Math.max(Scaler.s(18), root.baseActiveFont * 1.4)
        lineSpacing: Math.max(Scaler.s(2), root.baseActiveFont * 0.25)
        activeLineColor: root.activeLineColor
        inactiveLineColor: "#ffffff"
        inactiveOpacity: 0.70
        fontFamily: (typeof ThemeBackend !== "undefined" && ThemeBackend.fontFamily) ? ThemeBackend.fontFamily : "sans-serif"

        layer.enabled: root.visible && visible && width > 0 && height > 0
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: "#000000"
            shadowVerticalOffset: Scaler.s(1.5)
            shadowHorizontalOffset: 0
            shadowBlur: 0.35
            shadowOpacity: 0.55
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 250
                easing.type: Easing.OutQuad
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: !(Lyrics.isMediaActive && Lyrics.hasLyrics) && !root.hideText
        text: {
            if (typeof I18n !== "undefined") {
                if (!Lyrics.isMediaActive) return I18n.t("music.nothing_playing");
                if (Lyrics.loading) return I18n.t("music.searching_lyrics");
                return I18n.t("music.no_lyrics");
            }
            if (!Lyrics.isMediaActive) return "Nothing is playing";
            if (Lyrics.loading) return "Searching lyrics...";
            return "No lyrics available";
        }
        font.family: (typeof ThemeBackend !== "undefined" && ThemeBackend.fontFamily) ? ThemeBackend.fontFamily : "sans-serif"
        font.weight: Font.DemiBold
        font.pixelSize: Scaler.s(12)
        color: (typeof ThemeBackend !== "undefined" && ThemeBackend.subtext0) ? ThemeBackend.subtext0 : "#a6adc8"

        layer.enabled: root.visible && visible && width > 0 && height > 0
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
        z: 5
        sourceComponent: Item {
            anchors.fill: parent
            enabled: false

            readonly property bool textRight: root.lyricsAlignment === "right" || (root.lyricsAlignment === "left" && I18n.rtl)
            readonly property bool textCenter: root.lyricsAlignment === "center"
            readonly property bool hollyOnLeft: textCenter ? I18n.rtl : textRight

            WidgetSnowDrift {
                anchors.fill: parent
                u: root.decorU
                running: root.christmasRunning
                count: 2
                maxOpacity: 0.24
                minFaceSize: 90
                seed: 541
            }

            WidgetTwinkleStars {
                anchors.fill: parent
                u: root.decorU
                running: root.christmasRunning
                maxOpacity: 0.55
                seed: 441
                customPoints: textCenter
                    ? [
                        { fx: 0.07, fy: 0.16, size: 5.8, gold: true, period: 1400 },
                        { fx: 0.93, fy: 0.18, size: 5.2, gold: false, period: 1700 },
                        { fx: 0.12, fy: 0.84, size: 4.8, gold: false, period: 1900 },
                        { fx: 0.88, fy: 0.82, size: 5.6, gold: true, period: 1500 }
                      ]
                    : (textRight
                        ? [
                            { fx: 0.08, fy: 0.16, size: 5.8, gold: true, period: 1400 },
                            { fx: 0.22, fy: 0.84, size: 5.0, gold: false, period: 1800 },
                            { fx: 0.92, fy: 0.16, size: 5.2, gold: true, period: 1600 }
                          ]
                        : [
                            { fx: 0.92, fy: 0.16, size: 5.8, gold: true, period: 1400 },
                            { fx: 0.78, fy: 0.84, size: 5.0, gold: false, period: 1800 },
                            { fx: 0.08, fy: 0.16, size: 5.2, gold: true, period: 1600 }
                          ])
            }

            FestiveHolly {
                visible: root.height >= 72
                u: root.decorU * 0.62
                mirrored: hollyOnLeft
                leafColor: Festive.green
                berryColor: Festive.red
                x: hollyOnLeft ? Math.max(2, 4 * root.decorU) : Math.max(0, parent.width - width - 4 * root.decorU)
                y: Math.max(2, 4 * root.decorU)
                rotation: hollyOnLeft ? -10 : 10
            }
        }
    }
}
