import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../../reusables"
import "../../../"
import "../../"
import "../christmas"

BarFaceBase {
    id: root

    property string weatherIcon: Weather.currentIcon
    property string weatherTemp: {
        if (!isVertical) return Weather.currentTempFormatted;
        let raw = Weather.currentTemp !== "" ? Weather.currentTemp : Weather.currentTempFormatted;
        if (!raw || raw === "") return "--°";
        let intPart = raw.split(".")[0].replace(/[^\d-]/g, "");
        return (intPart !== "" ? intPart : "--") + "°";
    }
    property string weatherHex: Weather.currentHex
    property bool isWeatherLoading: Weather.isLoading || !Weather.isReady

    readonly property string weatherStyle: String(readSetting("weatherStyle", "", "default"))
    readonly property bool isChristmas: weatherStyle === "christmas"
    readonly property bool showIcon: Boolean(readSetting("weatherShowIcon", "", true))
    readonly property bool iconShown: showIcon && !isWeatherLoading && weatherIcon !== ""

    readonly property bool animateDecor: isChristmas && visible && moduleActive && barShown && (!barWindow || barWindow.isStartupReady === undefined || Boolean(barWindow.isStartupReady))
    readonly property bool showHolly: isChristmas && !isVertical && !isCompact && !isWeatherLoading
    readonly property real decorU: s(10) / 10 * (isCompact ? 0.86 : 1)

    property real lengthPadding: isVertical ? s(isCompact ? 10 : 12) : s(isCompact ? 12 : 14)
    property real targetLength: (isVertical ? weatherLayout.implicitHeight : weatherLayout.implicitWidth) + (lengthPadding * 2)

    implicitWidth: isVertical ? (parent ? parent.width : 0) : targetLength
    implicitHeight: isVertical ? targetLength : (parent ? parent.height : 0)

    MouseArea {
        id: bgMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.togglePanel("calendar")
    }

    component GradientText: Item {
        id: gradText
        property alias text: label.text
        property alias font: label.font
        property color fromColor: ThemeBackend.text
        property color toColor: ThemeBackend.blue
        implicitWidth: label.implicitWidth
        implicitHeight: label.implicitHeight

        Text {
            id: label
            width: gradText.width
            height: gradText.height
            color: "white"
            visible: false
            layer.enabled: true
        }

        Rectangle {
            id: gradFill
            anchors.fill: parent
            visible: false
            layer.enabled: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.15; color: gradText.fromColor }
                GradientStop { position: 1.0; color: gradText.toColor }
            }
        }

        MultiEffect {
            anchors.fill: parent
            source: gradFill
            maskEnabled: true
            maskSource: label
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    }

    ShaderEffect {
        id: snowLayer
        anchors.fill: parent
        visible: root.isChristmas && snowTimeline.running

        FestiveTimeline {
            id: snowTimeline
            running: root.isChristmas && root.animateDecor && snowLayer.height > 0
        }

        property vector2d itemSize: Qt.vector2d(width, height)
        property real time: snowTimeline.elapsed
        property real count: 4
        property real swayAmp: root.decorU * 1.5
        property real flakeOpacity: 0.75
        property vector4d laneX: Qt.vector4d(0.12, 0.88, 0.38, 0.66)
        property vector4d sizes: Qt.vector4d(root.decorU * 3.6, root.decorU * 4.4, root.decorU * 3.6, root.decorU * 4.4)
        property vector4d fallDur: Qt.vector4d(5.6, 6.4, 7.2, 8.0)
        property vector4d delays: Qt.vector4d(0, 1.5, 3.0, 4.5)
        property vector4d swayDur: Qt.vector4d(1.4, 1.75, 2.1, 2.45)
        property vector4d rotDur: Qt.vector4d(9, 11, 13, 15)

        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/festive_snowfall.frag.qsb"
    }

    Item {
        id: topArea
        anchors.fill: parent

        AxisFlow {
            id: weatherLayout
            vertical: root.isVertical
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            anchors.centerIn: parent
            spacing: root.isVertical ? root.s(root.isCompact ? 2 : 3) : root.s(root.isCompact ? 6 : 8)

            LoaderIcon {
                id: weatherLoader
                width: root.isVertical ? root.s(root.isCompact ? 18 : 20) : root.s(root.isCompact ? 20 : 22)
                height: width
                accentColor: ThemeBackend.mauve
                running: root.isWeatherLoading
                visible: root.isWeatherLoading
            }

            Text {
                id: iconText
                text: root.weatherIcon
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.isVertical ? root.s(root.isCompact ? 16 : 18) : root.s(root.isCompact ? 18 : 20)
                color: ThemeBackend.liquidGlass ? Qt.alpha(ThemeBackend.text, 0.92) : Qt.tint(root.weatherHex, Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, root.isCompact ? 0.3 : 0.4))
                visible: root.iconShown
            }

            GradientText {
                id: tempText
                text: root.weatherTemp
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.isVertical ? root.s(root.isCompact ? 11 : 12) : root.s(root.isCompact ? 14 : 15)
                font.weight: ThemeBackend.liquidGlass ? Font.DemiBold : Font.Black
                toColor: ThemeBackend.liquidGlass ? ThemeBackend.text : (root.isChristmas ? Qt.lighter(ThemeBackend.blue, 1.12) : ThemeBackend.blue)
                visible: !root.isWeatherLoading
            }

            FestiveHolly {
                u: root.decorU * 0.5
                mirrored: true
                leafColor: Festive.green
                berryColor: Festive.red
                visible: root.showHolly

                FestiveBulb {
                    u: root.decorU * 0.7
                    x: parent.width * 0.62
                    y: parent.height * 0.5
                    bulbColor: Festive.blue
                    period: 1100
                    running: root.animateDecor && root.showHolly
                }
            }
        }

        SantaHat {
            readonly property Item perch: root.iconShown ? iconText : tempText
            readonly property point perchPos: {
                let _x = weatherLayout.x + perch.x;
                let _y = weatherLayout.y + perch.y;
                return Qt.point(_x, _y);
            }
            u: root.decorU * (root.iconShown ? 0.42 : 0.36)
            visible: root.isChristmas && !root.isWeatherLoading && perch.visible
            swaying: root.animateDecor
            baseRotation: 14
            x: perchPos.x + perch.width * 0.3 - width * 0.3
            y: perchPos.y - height + root.decorU * (root.iconShown ? 5 : 4)
        }
    }
}
