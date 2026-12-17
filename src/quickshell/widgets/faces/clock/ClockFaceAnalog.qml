import QtQuick
import "../../../reusables"
import "../../../"
import "../christmas"

Item {
    id: root
    anchors.fill: parent
    clip: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    property real minWidth: 100
    property real minHeight: 100
    property real maxWidth: 800
    property real maxHeight: 800
    property real minAspect: 1.0
    property real maxAspect: 1.0
    property bool isRound: true

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode

    property var fallbackTime: new Date()
    readonly property var currentTime: root.previewMode ? fallbackTime : (DateTime.hasSeconds ? DateTime.now : fallbackTime)

    Timer {
        interval: 1000
        running: root.visible && !root.previewMode && !DateTime.hasSeconds
        repeat: true
        onTriggered: root.fallbackTime = new Date()
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: (ThemeBackend.liquidGlass && widgetBgBlur.active) ? "transparent" : Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * root.surfaceOpacity)

        WallpaperBlur {
            id: widgetBgBlur
            z: -1
            opacity: root.surfaceOpacity
            anchors.fill: parent
            radius: parent.radius
        }

        Loader {
            active: Festive.decorations
            opacity: root.surfaceOpacity
            anchors.fill: parent
            z: 0
            sourceComponent: Component {
                Canvas {
                    anchors.fill: parent
                    enabled: false
                    property color goldColor: Festive.gold
                    property color greenColor: Festive.green
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onGoldColorChanged: requestPaint()
                    onGreenColorChanged: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.reset();
                        if (width <= 0 || height <= 0) return;
                        let cx = width / 2;
                        let cy = height / 2;
                        let r = Math.min(width, height) / 2;
                        let g = ctx.createRadialGradient(cx, cy, 0, cx, cy, r);
                        g.addColorStop(0, Qt.rgba(goldColor.r, goldColor.g, goldColor.b, 0.10));
                        g.addColorStop(0.65, Qt.rgba(greenColor.r, greenColor.g, greenColor.b, 0.06));
                        g.addColorStop(1, "transparent");
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, Math.PI * 2);
                        ctx.fillStyle = g;
                        ctx.fill();
                    }
                }
            }
        }

        Rectangle {
            width: parent.width * 0.045
            height: parent.height * 0.32
            color: ThemeBackend.text
            anchors.bottom: parent.verticalCenter
            anchors.horizontalCenter: parent.horizontalCenter
            transformOrigin: Item.Bottom
            rotation: (root.currentTime.getHours() % 12) * 30 + root.currentTime.getMinutes() * 0.5 + root.currentTime.getSeconds() * (0.5 / 60)
            radius: width / 2

            Behavior on rotation {
                enabled: root.visible && !root.previewMode
                RotationAnimation {
                    duration: 1000
                    direction: RotationAnimation.Clockwise
                    easing.type: Easing.Linear
                }
            }
        }

        Rectangle {
            width: parent.width * 0.03
            height: parent.height * 0.42
            color: ThemeBackend.subtext0
            anchors.bottom: parent.verticalCenter
            anchors.horizontalCenter: parent.horizontalCenter
            transformOrigin: Item.Bottom
            rotation: root.currentTime.getMinutes() * 6 + root.currentTime.getSeconds() * 0.1
            radius: width / 2

            Behavior on rotation {
                enabled: root.visible && !root.previewMode
                RotationAnimation {
                    duration: 1000
                    direction: RotationAnimation.Clockwise
                    easing.type: Easing.Linear
                }
            }
        }

        Rectangle {
            width: parent.width * 0.015
            height: parent.height * 0.46
            color: Festive.decorations ? Festive.red : ThemeBackend.mauve
            anchors.bottom: parent.verticalCenter
            anchors.horizontalCenter: parent.horizontalCenter
            transformOrigin: Item.Bottom
            rotation: root.currentTime.getSeconds() * 6
            radius: width / 2

            Behavior on rotation {
                enabled: root.visible && !root.previewMode
                RotationAnimation {
                    duration: 1000
                    direction: RotationAnimation.Clockwise
                    easing.type: Easing.Linear
                }
            }
        }

        Rectangle {
            width: parent.width * 0.05
            height: width
            color: Festive.decorations ? Festive.gold : ThemeBackend.mauve
            anchors.centerIn: parent
            radius: width / 2
        }

        Loader {
            active: Festive.decorations
            anchors.fill: parent
            z: 5
            sourceComponent: Component {
                WidgetWreathRing {
                    diameter: Math.min(width, height)
                    running: root.christmasRunning
                    lightCount: 8
                    showBow: true
                    insetRatio: 0.035
                    seed: 613
                }
            }
        }
    }
}
