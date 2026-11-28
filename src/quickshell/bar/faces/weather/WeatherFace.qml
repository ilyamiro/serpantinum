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

    readonly property bool animateDecor: isChristmas && visible && moduleActive && (!barWindow || barWindow.isStartupReady === undefined || Boolean(barWindow.isStartupReady))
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

    Item {
        id: snowLayer
        anchors.fill: parent
        clip: true
        visible: root.isChristmas

        Repeater {
            model: root.isChristmas ? 4 : 0

            Item {
                id: fall
                required property int index
                readonly property var lanes: [0.12, 0.88, 0.38, 0.66]
                width: root.decorU * (3.6 + (index % 2) * 0.8)
                height: width
                x: snowLayer.width * lanes[index] - width / 2
                y: -height
                opacity: 0.75

                property real sway: 0
                SequentialAnimation on sway {
                    running: root.animateDecor
                    loops: Animation.Infinite
                    NumberAnimation { to: 1; duration: 1400 + fall.index * 350; easing.type: Easing.InOutSine }
                    NumberAnimation { to: -1; duration: 1400 + fall.index * 350; easing.type: Easing.InOutSine }
                }

                SequentialAnimation on y {
                    running: root.animateDecor && snowLayer.height > 0
                    loops: Animation.Infinite
                    PauseAnimation { duration: fall.index * 1500 }
                    NumberAnimation { from: -fall.height; to: snowLayer.height; duration: 5600 + fall.index * 800 }
                }

                FestiveSnowflake {
                    size: fall.width
                    x: fall.sway * root.decorU * 1.5
                    RotationAnimation on rotation {
                        running: root.animateDecor
                        loops: Animation.Infinite
                        from: 0
                        to: 360
                        duration: 9000 + fall.index * 2000
                    }
                }
            }
        }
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
                color: Qt.tint(root.weatherHex, Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, root.isCompact ? 0.3 : 0.4))
                visible: root.iconShown
            }

            GradientText {
                id: tempText
                text: root.weatherTemp
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.isVertical ? root.s(root.isCompact ? 11 : 12) : root.s(root.isCompact ? 14 : 15)
                font.weight: Font.Black
                toColor: root.isChristmas ? Qt.lighter(ThemeBackend.blue, 1.12) : ThemeBackend.blue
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
