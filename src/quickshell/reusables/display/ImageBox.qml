import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import "../../"
import "../"

Item {
    id: root
    implicitWidth: size
    implicitHeight: size

    property int size: 44
    property int cornerRadius: 12
    property int imageRadius: -1

    property string source: ""
    property bool isGif: false
    property bool playing: true
    property int fillMode: Image.PreserveAspectCrop

    property bool interactive: false
    property color backgroundColor: "transparent"
    property color borderColor: "transparent"
    property int borderWidth: 0

    property bool action_highlight: false
    property string clickSound: "reusables/imagebox/click.wav"

    signal clicked()
    signal doubleClicked()
    signal pressAndHold()

    property real flashOpacity: 0.0
    property real popScale: 1.0

    property bool isHoveredOrHighlighted: (btnMa.containsMouse || root.action_highlight) && root.interactive
    property bool isPressed: btnMa.pressed && root.interactive

    Rectangle {
        id: container
        anchors.fill: parent
        radius: root.cornerRadius
        color: glass.active ? "transparent" : root.backgroundColor
        clip: true

        GlassFill {
            id: glass
            anchors.fill: parent
            radius: parent.radius
            tintColor: root.backgroundColor
            tintAmount: 0.3
            shadow: root.interactive ? 1 : 0
            press: root.isPressed ? 1 : (root.isHoveredOrHighlighted ? 0.25 : 0)
            pulse: Math.min(1, root.flashOpacity * 2.5)
            Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
        }

        scale: (!root.interactive ? 1.0 : (root.isPressed ? 0.94 : (root.isHoveredOrHighlighted ? 1.04 : 1.0))) * root.popScale
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

        Item {
            id: mediaWrap
            anchors.fill: parent
            anchors.margins: root.borderWidth
            clip: !useMask

            readonly property int effectiveRadius: root.imageRadius >= 0 ? root.imageRadius : Math.max(0, root.cornerRadius - root.borderWidth)
            readonly property bool hasSource: root.source !== ""
            readonly property bool useMask: hasSource && effectiveRadius > 0
            readonly property bool maskActive: useMask && root.visible && width > 0 && height > 0

            Rectangle {
                id: maskRect
                anchors.fill: parent
                radius: mediaWrap.effectiveRadius
                color: "black"
                visible: false
                layer.enabled: mediaWrap.maskActive
            }

            BoundedImage {
                id: mediaImage
                anchors.fill: parent
                source: root.source
                fillMode: root.fillMode
                asynchronous: true
                allowAnimation: root.isGif || /\.(gif|webp)$/i.test(root.source)
                playing: root.playing && root.visible
                horizontalAlignment: Image.AlignHCenter
                verticalAlignment: Image.AlignVCenter
                visible: mediaWrap.hasSource && !mediaWrap.useMask
            }

            Loader {
                anchors.fill: parent
                active: mediaWrap.maskActive
                sourceComponent: Component {
                    MultiEffect {
                        anchors.fill: parent
                        source: mediaImage
                        maskEnabled: true
                        maskSource: maskRect
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1.0
                    }
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: root.borderWidth
            radius: root.imageRadius >= 0 ? root.imageRadius : Math.max(0, root.cornerRadius - root.borderWidth)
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
    }

    SequentialAnimation {
        id: btnPopAnim
        NumberAnimation { target: root; property: "popScale"; to: 1.08; duration: 110; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
    }

    MouseArea {
        id: btnMa
        anchors.fill: parent
        hoverEnabled: root.interactive
        enabled: root.interactive
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor

        onClicked: {
            if (!root.interactive) return;
            btnPopAnim.start();
            root.flashOpacity = 0.3;
            btnFlashAnim.start();
            Sounds.playSfx(root.clickSound);
            root.clicked();
        }

        onDoubleClicked: {
            if (!root.interactive) return;
            root.doubleClicked();
        }

        onPressAndHold: {
            if (!root.interactive) return;
            root.pressAndHold();
        }
    }
}
