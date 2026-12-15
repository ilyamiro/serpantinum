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
        NumberAnimation { target: root; property: "stretch"; to: 1.0; duration: 120; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "stretch"; to: 0.0; duration: 400; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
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
            opacity: root.enabled ? 1.0 : 0.5
            Layout.alignment: Qt.AlignVCenter

            Behavior on opacity { NumberAnimation { duration: 150 } }

            scale: (!root.enabled ? 1.0 : (btnMa.pressed ? 0.96 : (root.isHoveredOrHighlighted ? 1.04 : 1.0))) * root.popScale
            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

            Rectangle {
                id: trackVisual
                anchors.fill: parent
                radius: Math.min(height / 2, root.cornerRadius)
                color: ThemeBackend.liquidGlass
                    ? (root.checked ? ThemeBackend.glassAccentColor(root.accentColor) : (root.isHoveredOrHighlighted ? ThemeBackend.glassPlatter : ThemeBackend.glassWell))
                    : (root.checked ? root.accentColor : (root.isHoveredOrHighlighted ? Qt.lighter(root.baseColor, 1.2) : root.baseColor))

                Behavior on color { ColorAnimation { duration: 250 } }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "#ffffff"
                    opacity: root.flashOpacity
                    visible: root.flashOpacity > 0.001
                }
            }

            Item {
                id: handle
                z: 2
                readonly property real inset: Math.max(2, Math.round(parent.height / 8))
                property real glassReveal: (ThemeBackend.liquidGlass && (btnMa.pressed || root.stretch > 0.015)) ? 1.0 : 0.0
                Behavior on glassReveal { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

                width: parent.height - inset * 2 + (ThemeBackend.liquidGlass && btnMa.pressed ? 9 : 0) + (ThemeBackend.liquidGlass ? 11 * root.stretch : 0)
                height: parent.height - inset * 2 + (ThemeBackend.liquidGlass ? 4 * glassReveal : 0)
                readonly property real radius: Math.min(height / 2, Math.max(0, root.cornerRadius - inset + (ThemeBackend.liquidGlass ? 2 * glassReveal : 0)))
                anchors.verticalCenter: parent.verticalCenter
                x: root.checked ? parent.width - width - inset : inset

                Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }
                Behavior on x { NumberAnimation { duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }

                Rectangle {
                    anchors.fill: parent
                    radius: handle.radius
                    color: ThemeBackend.liquidGlass ? "#ffffff" : (root.checked ? root.handleColor : root.handleOffColor)
                    opacity: ThemeBackend.liquidGlass ? (1.0 - 0.88 * handle.glassReveal) : 1.0
                    Behavior on color { ColorAnimation { duration: 150 } }
                }

                LiquidLensOverlay {
                    anchors.fill: parent
                    sourceItem: trackVisual
                    sampleX: handle.x
                    sampleY: handle.y
                    sampleWidth: handle.width
                    sampleHeight: handle.height
                    radius: handle.radius
                    activeAmount: handle.glassReveal
                    motion: root.stretch
                    energy: handle.glassReveal
                    ior: 1.62
                    dispersion: 0.075
                    rim: 0.96
                    shadowAmt: 0.36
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
            root.flashOpacity = 0.2;
            btnFlashAnim.start();
            if (typeof Sounds !== "undefined") {
                Sounds.playSfx(root.toggleSound);
            }
            root.toggled(root.checked);
            root.clicked();
            root.triggered();
        }
    }
}
