import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../"
import "../../"

Item {
    id: root
    implicitWidth: mainRow.implicitWidth + horizontalPadding * 2
    implicitHeight: 32

    property int horizontalPadding: 10
    property int cornerRadius: 16
    property real trackWidth: 44
    property real trackHeight: 24

    property string buttonText: ""
    property string buttonIcon: ""
    property int iconFontSize: 15
    property int textFontSize: 12

    property bool checked: false
    property color accentColor: ThemeBackend.blue
    property color baseColor: ThemeBackend.surface0
    property color handleColor: ThemeBackend.crust
    property color handleOffColor: ThemeBackend.text
    property color textColor: ThemeBackend.text

    activeFocusOnTab: root.enabled
    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            btnMa.clicked(null);
            event.accepted = true;
        }
    }

    property bool action_highlight: false
    property string toggleSound: "reusables/toggle/sfx.wav"

    signal toggled(bool checked)
    signal clicked()
    signal triggered()

    property real flashOpacity: 0.0
    property real popScale: 1.0
    property real stretch: 0.0

    onCheckedChanged: {
        if (ThemeBackend.liquidGlass) stretchAnim.restart();
    }

    SequentialAnimation {
        id: stretchAnim
        NumberAnimation { target: root; property: "stretch"; to: 1.0; duration: 90; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "stretch"; to: 0.0; duration: 220; easing.type: Easing.OutCubic }
    }

    property bool isHoveredOrHighlighted: (btnMa.containsMouse || root.action_highlight) && root.enabled

    RowLayout {
        id: mainRow
        layoutDirection: I18n.layoutDirection
        anchors.centerIn: parent
        spacing: 10

        Text {
            id: iconLabel
            visible: root.buttonIcon !== ""
            text: root.buttonIcon
            font.family: ThemeBackend.iconFont
            font.pixelSize: root.iconFontSize
            color: root.textColor
            Layout.alignment: Qt.AlignVCenter
        }

        Text {
            id: mainLabel
            visible: root.buttonText !== ""
            text: root.buttonText
            font.family: ThemeBackend.fontFamily
            font.weight: Font.Bold
            font.pixelSize: root.textFontSize
            color: root.textColor
            Layout.alignment: Qt.AlignVCenter
        }

        Item {
            id: track
            implicitWidth: root.trackWidth
            implicitHeight: root.trackHeight
            opacity: root.enabled ? 1.0 : (ThemeBackend.liquidGlass ? 0.4 : 0.5)
            Layout.alignment: Qt.AlignVCenter

            Behavior on opacity { NumberAnimation { duration: 150 } }

            scale: ThemeBackend.liquidGlass ? 1.0 : ((!root.enabled ? 1.0 : (btnMa.pressed ? 0.96 : (root.isHoveredOrHighlighted ? 1.04 : 1.0))) * root.popScale)
            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

            Rectangle {
                id: trackVisual
                anchors.fill: parent
                radius: Math.min(height / 2, root.cornerRadius)
                color: ThemeBackend.liquidGlass
                    ? "transparent"
                    : (root.checked ? root.accentColor : (root.isHoveredOrHighlighted ? Qt.lighter(root.baseColor, 1.2) : root.baseColor))

                Behavior on color { enabled: !ThemeBackend.liquidGlass; ColorAnimation { duration: 250 } }

                GlassFill {
                    id: trackGlass
                    anchors.fill: parent
                    radius: parent.radius
                    role: root.checked ? "accent" : "well"
                    tintColor: root.checked ? root.accentColor : root.baseColor
                    tintAmount: root.checked ? 0.62 : 0.24
                    rim: root.checked ? 0.65 : 0.45
                    press: btnMa.pressed ? 0.45 : (root.isHoveredOrHighlighted ? 0.18 : 0)
                    Behavior on press { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    Behavior on tintAmount { NumberAnimation { duration: 220 } }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "#ffffff"
                    opacity: root.flashOpacity
                    visible: !ThemeBackend.liquidGlass && root.flashOpacity > 0.001
                }
            }

            Item {
                id: handle
                z: 2
                readonly property real inset: Math.max(2, Math.round(parent.height / 8))
                readonly property real baseThumbH: parent.height - inset * 2
                readonly property real baseThumbW: ThemeBackend.liquidGlass ? Math.round(baseThumbH * 1.44) : baseThumbH
                property real slidePos: root.checked ? 1.0 : 0.0
                Behavior on slidePos { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 0.85 } }
                readonly property bool sliding: Math.abs(slidePos - (root.checked ? 1.0 : 0.0)) > 0.02
                property real pressStretch: (ThemeBackend.liquidGlass && btnMa.pressed) ? 1.0 : 0.0
                Behavior on pressStretch { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                property real glassReveal: (ThemeBackend.liquidGlass && (btnMa.pressed || sliding || root.stretch > 0.02)) ? 1.0 : 0.0
                Behavior on glassReveal { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                width: baseThumbW + (ThemeBackend.liquidGlass ? Math.max(5 * pressStretch, 7 * root.stretch) : 0)
                height: baseThumbH + (ThemeBackend.liquidGlass ? 3 * glassReveal : 0)
                readonly property real radius: Math.min(height / 2, Math.max(0, root.cornerRadius - inset + (ThemeBackend.liquidGlass ? 2 * glassReveal : 0)))
                anchors.verticalCenter: parent.verticalCenter
                x: inset + slidePos * Math.max(0, parent.width - width - inset * 2)

                Rectangle {
                    anchors.fill: parent
                    radius: handle.radius
                    visible: !ThemeBackend.liquidGlass
                    color: root.checked ? root.handleColor : root.handleOffColor
                    Behavior on color { enabled: !ThemeBackend.liquidGlass; ColorAnimation { duration: 150 } }
                }

                LiquidLensOverlay {
                    z: 0
                    anchors.fill: parent
                    sourceItem: trackVisual
                    sampleX: handle.x
                    sampleY: handle.y
                    sampleWidth: handle.width
                    sampleHeight: handle.height
                    radius: handle.radius
                    activeAmount: handle.glassReveal
                    motion: Math.max(root.stretch, handle.pressStretch * 0.4)
                    energy: handle.glassReveal * 0.75
                    tintColor: "#ffffff"
                    tintAmount: 0.72
                    frost: 0.34
                    ior: 1.30
                    dispersion: 0.025
                    rim: 0.88
                    shadowAmt: 0.0
                    glassPad: 2
                }

                GlassFill {
                    id: handleGlass
                    z: 1
                    anchors.fill: parent
                    radius: handle.radius
                    role: "thumb"
                    tintColor: "#ffffff"
                    shadow: 0.92
                    rim: 0.82
                    press: btnMa.pressed ? 0.90 : (handle.glassReveal > 0.02 ? 0.75 : (root.isHoveredOrHighlighted ? 0.25 : 0))
                    opacity: Math.max(0.84, 1.0 - 0.14 * handle.glassReveal)
                    Behavior on press { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                }
            }

            NumberAnimation {
                id: btnFlashAnim
                target: root
                property: "flashOpacity"
                to: 0
                duration: 400
                easing.type: Easing.OutExpo
            }
        }
    }

    SequentialAnimation {
        id: btnPopAnim
        NumberAnimation { target: root; property: "popScale"; to: 1.05; duration: 100; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
    }

    MouseArea {
        id: btnMa
        anchors.fill: parent
        hoverEnabled: root.enabled
        enabled: root.enabled
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

        onClicked: {
            if (!root.enabled) return;
            root.checked = !root.checked;
            btnPopAnim.start();
            if (!ThemeBackend.liquidGlass) {
                root.flashOpacity = 0.2;
                btnFlashAnim.start();
            }
            if (typeof Sounds !== "undefined") {
                Sounds.playSfx(root.toggleSound);
            }
            root.toggled(root.checked);
            root.clicked();
            root.triggered();
        }
    }
}
