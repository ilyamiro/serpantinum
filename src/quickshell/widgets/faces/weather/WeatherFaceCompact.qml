import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../reusables"
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent
    clip: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    property real minWidth: 90
    property real minHeight: 90
    property real maxWidth: 600
    property real maxHeight: 600
    property real minAspect: 0.7
    property real maxAspect: 2.2

    property real dynMargin: Math.max(6, Math.min(16, Math.min(root.width, root.height) * 0.08))
    property real dynSpacing: Math.max(2, Math.min(8, Math.min(root.width, root.height) * 0.04))

    property bool isLoading: Weather.isLoading || !Weather.isReady

    property string currentHex: Weather.currentHex
    property color accentColor: (currentHex && currentHex.length === 7) ? currentHex : ThemeBackend.mauve
    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode
    readonly property real christmasU: Math.max(0.5, Math.min(root.width, root.height) / 140)

    Rectangle {
        anchors.fill: parent
        color: (ThemeBackend.liquidGlass && widgetBgBlur.active) ? "transparent" : Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * root.surfaceOpacity)
        radius: ThemeBackend.borderRadius * 2

        WallpaperBlur {
            id: widgetBgBlur
            z: -1
            opacity: root.surfaceOpacity
            anchors.fill: parent
            radius: ThemeBackend.borderRadius * 2
        }

        Loader {
            active: Festive.decorations
            opacity: root.surfaceOpacity
            anchors.fill: parent
            enabled: false
            sourceComponent: Component {
                Rectangle {
                    anchors.fill: parent
                    radius: ThemeBackend.borderRadius * 2
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: Qt.rgba(Festive.blue.r, Festive.blue.g, Festive.blue.b, 0.06) }
                        GradientStop { position: 1.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.06) }
                    }
                }
            }
        }
    }

    Loader {
        active: root.isLoading
        anchors.centerIn: parent
        width: Math.max(20, Math.min(44, Math.min(root.width, root.height) * 0.4))
        height: width
        sourceComponent: LoaderIcon {
            anchors.fill: parent
            accentColor: ThemeBackend.mauve
            running: root.isLoading
        }
    }

    GridLayout {
        anchors.fill: parent
        anchors.margins: root.dynMargin
        property bool isHorizontal: root.width > root.height * 1.15
        columns: isHorizontal ? 2 : 1
        rows: isHorizontal ? 1 : 2
        columnSpacing: root.dynSpacing
        rowSpacing: root.dynSpacing
        visible: !root.isLoading

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: parent.isHorizontal ? parent.width * 0.5 : parent.width
            Layout.preferredHeight: parent.isHorizontal ? parent.height : parent.height * 0.5

            Text {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: -6
                text: Weather.currentIcon !== "" ? Weather.currentIcon : ""
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Math.min(parent.width, parent.height) * 0.65
                color: root.accentColor
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: parent.isHorizontal ? parent.width * 0.5 : parent.width
            Layout.preferredHeight: parent.isHorizontal ? parent.height : parent.height * 0.5

            Text {
                anchors.centerIn: parent
                text: Weather.currentTemp !== "" ? Math.round(parseFloat(Weather.currentTemp)) + "°" : "--°"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Math.min(parent.width, parent.height) * 0.45
                font.weight: Font.Black
                color: ThemeBackend.text
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        enabled: false
        z: 5
        sourceComponent: Component {
            Item {
                anchors.fill: parent
                enabled: false

                WidgetSnowCap {
                    u: root.christmasU
                    radius: ThemeBackend.borderRadius * 2
                    seed: 701
                    thickness: 0.9
                    showIcicles: root.width >= 110
                }

                WidgetSnowDrift {
                    u: root.christmasU
                    running: root.christmasRunning
                    count: 3
                    seed: 703
                    maxOpacity: 0.26
                    minFaceSize: 100
                }

                FestiveHolly {
                    u: Math.max(0.42, root.christmasU * 0.65)
                    leafColor: Festive.green
                    berryColor: Festive.red
                    mirrored: !I18n.rtl
                    x: I18n.rtl
                        ? Math.max(3, root.dynMargin * 0.45)
                        : parent.width - width - Math.max(3, root.dynMargin * 0.45)
                    y: Math.max(2, root.dynMargin * 0.35)
                }
            }
        }
    }
}
