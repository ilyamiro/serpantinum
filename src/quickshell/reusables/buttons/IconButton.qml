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

    property string buttonIcon: ""
    property string iconFont: ThemeBackend.iconFont
    property int iconFontSize: 18
    property int iconOffsetX: 0
    property int iconOffsetY: 0

    property color accentColor: ThemeBackend.surface0
    property color textColor: ThemeBackend.crust
    property real bgOpacity: 1.0
    property real glassShadow: 1
    property bool preserveRadius: false
    property bool glassSurface: false
    readonly property real effectiveRadius: (ThemeBackend.liquidGlass && root.preserveRadius) ? root.cornerRadius : ThemeBackend.glassControlRadius(root.cornerRadius, height)
    readonly property real effectiveBgOpacity: ThemeBackend.liquidGlass ? (root.bgOpacity > 0.01 ? 1.0 : 0.0) : root.bgOpacity
    readonly property bool isAccentButton: !ThemeBackend.isNeutralColor(accentColor)
    readonly property color displayTextColor: {
        if (!ThemeBackend.liquidGlass) return textColor;
        if (isAccentButton && effectiveBgOpacity > 0.2 && accentColor.a > 0.35) return ThemeBackend.glassContrastText(accentColor);
        const l = 0.2126 * textColor.r + 0.7152 * textColor.g + 0.0722 * textColor.b;
        return (!ThemeBackend.isLightTheme && l < 0.45) || (ThemeBackend.isLightTheme && l > 0.65) ? ThemeBackend.text : textColor;
    }

    activeFocusOnTab: root.enabled
    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            btnMa.clicked({ button: Qt.LeftButton });
            event.accepted = true;
        }
    }

    property bool action_highlight: false
    property string clickSound: "reusables/iconbutton/click.wav"
    property int acceptedButtons: Qt.LeftButton

    signal clicked()
    signal rightClicked()
    signal triggered()

    property real flashOpacity: 0.0
    property real popScale: 1.0

    readonly property bool pressed: btnMa.pressed

    property bool isHoveredOrHighlighted: (btnMa.containsMouse || root.action_highlight) && root.enabled

    Item {
        id: btnContainer
        anchors.fill: parent

        scale: ThemeBackend.liquidGlass
            ? (!root.enabled ? 1.0 : (btnMa.pressed ? 1.08 : 1.0))
            : ((!root.enabled ? 1.0 : (btnMa.pressed ? 0.96 : (root.isHoveredOrHighlighted ? 1.04 : 1.0))) * root.popScale)
        Behavior on scale { NumberAnimation { duration: ThemeBackend.liquidGlass ? 260 : 250; easing.type: ThemeBackend.liquidGlass ? Easing.OutBack : Easing.OutQuint; easing.overshoot: 2.2 } }

        SequentialAnimation {
            id: btnPopAnim
            NumberAnimation { target: root; property: "popScale"; to: 1.1; duration: 110; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
        }

        Rectangle {
            id: btnShape
            anchors.fill: parent
            radius: root.effectiveRadius
            clip: !ThemeBackend.liquidGlass
            color: ThemeBackend.liquidGlass ? "transparent" : (!root.enabled ? root.accentColor : (btnMa.pressed ? Qt.darker(root.accentColor, 1.12) : (root.isHoveredOrHighlighted ? Qt.lighter(root.accentColor, 1.12) : root.accentColor)))
            opacity: (root.enabled ? 1.0 : (ThemeBackend.liquidGlass ? 0.4 : 0.5)) * root.effectiveBgOpacity

            Behavior on color { enabled: !ThemeBackend.liquidGlass; ColorAnimation { duration: 150 } }
            Behavior on opacity { NumberAnimation { duration: 150 } }

            GlassFill {
                id: glass
                anchors.fill: parent
                allowed: parent.opacity > 0.005 && (root.glassSurface || root.isAccentButton || root.isHoveredOrHighlighted || btnMa.pressed)
                lens: true
                lensAmount: root.enabled ? Math.min(1, press * 1.4) : 0
                role: root.isAccentButton ? "accent" : (root.glassSurface ? "elevated" : "hover")
                shadow: 0
                rim: root.isAccentButton ? 0.55 : (btnMa.pressed ? 0.45 : (root.glassSurface ? 0.40 : 0.20))
                press: btnMa.pressed ? 1 : (root.isHoveredOrHighlighted ? 0.35 : 0)
                pulse: Math.min(1, root.flashOpacity * 2.5)
                Behavior on press { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                radius: root.effectiveRadius
                tintColor: root.accentColor
                tintAmount: btnMa.pressed ? 0.62 : (root.isHoveredOrHighlighted ? 0.56 : (root.glassSurface ? 0.44 : 0.52))
                Behavior on tintAmount { NumberAnimation { duration: 150 } }
            }
        }

        Text {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: root.iconOffsetX
            anchors.verticalCenterOffset: root.iconOffsetY
            text: root.buttonIcon
            font.family: root.iconFont
            font.pixelSize: root.iconFontSize
            color: root.displayTextColor
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            opacity: root.enabled ? 1.0 : (ThemeBackend.liquidGlass ? 0.4 : 0.5)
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
            acceptedButtons: root.acceptedButtons
            cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

            onClicked: (mouse) => {
                if (!root.enabled) return;
                if (mouse.button === Qt.RightButton) {
                    root.rightClicked();
                    return;
                }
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
