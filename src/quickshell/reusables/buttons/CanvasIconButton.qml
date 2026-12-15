import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../"
import "../"

Item {
    id: root
    implicitWidth: size
    implicitHeight: size

    property int size: 44
    property int cornerRadius: 12

    property int iconSize: 18

    property color accentColor: ThemeBackend.blue
    property color textColor: ThemeBackend.crust
    property real bgOpacity: 1.0
    property real glassShadow: 1
    readonly property real effectiveRadius: ThemeBackend.glassControlRadius(root.cornerRadius, height)
    readonly property real effectiveBgOpacity: ThemeBackend.liquidGlass ? (root.bgOpacity > 0.01 ? 1.0 : 0.0) : root.bgOpacity
    readonly property bool isAccentButton: !ThemeBackend.isNeutralColor(accentColor)
    readonly property color displayTextColor: {
        if (!ThemeBackend.liquidGlass) return textColor;
        if (isAccentButton && effectiveBgOpacity > 0.2 && accentColor.a > 0.35) return ThemeBackend.glassContrastText(accentColor);
        const l = 0.2126 * textColor.r + 0.7152 * textColor.g + 0.0722 * textColor.b;
        return (!ThemeBackend.isLightTheme && l < 0.45) || (ThemeBackend.isLightTheme && l > 0.65) ? ThemeBackend.text : textColor;
    }
    function withBgOpacity(c) { return Qt.rgba(c.r, c.g, c.b, c.a * root.bgOpacity); }

    property bool action_highlight: false
    property string clickSound: "reusables/iconbutton/click.wav"

    property var paintCanvas: function(ctx, canvas) {}

    signal clicked()
    signal triggered()

    property real flashOpacity: 0.0
    property real popScale: 1.0

    property bool isHoveredOrHighlighted: (btnMa.containsMouse || root.action_highlight) && root.enabled

    function requestPaint() {
        iconCanvas.requestPaint()
    }

    Rectangle {
        id: btnShape
        anchors.fill: parent
        radius: root.effectiveRadius
        clip: !ThemeBackend.liquidGlass
        color: ThemeBackend.liquidGlass ? "transparent" : root.withBgOpacity(!root.enabled ? root.accentColor : (btnMa.pressed ? Qt.darker(root.accentColor, 1.12) : (root.isHoveredOrHighlighted ? Qt.lighter(root.accentColor, 1.12) : root.accentColor)))
        opacity: root.enabled ? 1.0 : (ThemeBackend.liquidGlass ? 0.4 : 0.5)

        Behavior on color { enabled: !ThemeBackend.liquidGlass; ColorAnimation { duration: 150 } }
        Behavior on opacity { NumberAnimation { duration: 150 } }

        GlassFill {
            id: glass
            anchors.fill: parent
            allowed: root.effectiveBgOpacity > 0.01 && (root.isAccentButton || root.isHoveredOrHighlighted || btnMa.pressed)
            role: root.isAccentButton ? "accent" : "hover"
            shadow: 0
            rim: root.isAccentButton ? 0.55 : (btnMa.pressed ? 0.35 : 0.20)
            press: btnMa.pressed ? 1 : (root.isHoveredOrHighlighted ? 0.35 : 0)
            pulse: Math.min(1, root.flashOpacity * 2.5)
            Behavior on press { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            radius: root.effectiveRadius
            tintColor: root.accentColor
            tintAmount: (btnMa.pressed ? 0.62 : (root.isHoveredOrHighlighted ? 0.56 : 0.52)) * root.effectiveBgOpacity
            Behavior on tintAmount { NumberAnimation { duration: 150 } }
        }

        scale: ThemeBackend.liquidGlass
            ? (!root.enabled ? 1.0 : (btnMa.pressed ? 0.94 : 1.0))
            : ((!root.enabled ? 1.0 : (btnMa.pressed ? 1.08 : (root.isHoveredOrHighlighted ? 1.04 : 1.0))) * root.popScale)
        Behavior on scale { NumberAnimation { duration: ThemeBackend.liquidGlass ? 140 : 250; easing.type: ThemeBackend.liquidGlass ? Easing.OutCubic : Easing.OutQuint } }

        SequentialAnimation {
            id: btnPopAnim
            NumberAnimation { target: root; property: "popScale"; to: 1.1; duration: 110; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
        }

        Canvas {
            id: iconCanvas
            anchors.centerIn: parent
            width: root.iconSize
            height: root.iconSize

            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                if (root.paintCanvas) {
                    root.paintCanvas(ctx, iconCanvas)
                }
            }

            Connections {
                target: root
                function onTextColorChanged() { iconCanvas.requestPaint() }
                function onDisplayTextColorChanged() { iconCanvas.requestPaint() }
                function onIconSizeChanged() { iconCanvas.requestPaint() }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: root.cornerRadius
            color: "#ffffff"
            opacity: root.flashOpacity
            visible: !glass.active && root.flashOpacity > 0.001
        }

        NumberAnimation {
            id: btnFlashAnim
            target: root
            property: "flashOpacity"
            to: 0
            duration: 400
            easing.type: Easing.OutExpo
        }

        MouseArea {
            id: btnMa
            anchors.fill: parent
            hoverEnabled: root.enabled
            enabled: root.enabled
            cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

            onClicked: {
                if (!root.enabled) return;
                btnPopAnim.start();
                root.flashOpacity = 0.4;
                btnFlashAnim.start();
                if (typeof Sounds !== "undefined") {
                    Sounds.playSfx(root.clickSound);
                }
                root.clicked();
                root.triggered();
            }
        }
    }
}
