import QtQuick
import QtQuick.Effects
import "../../"
import "../../reusables"

Item {
    id: decor
    required property var card
    anchors.fill: parent

    readonly property real iconBoxX: I18n.rtl ? width - card.s(10) - card.s(40) : card.s(10)
    readonly property real iconBoxY: card.contentTopPad
    readonly property bool ready: photoImage.status === Image.Ready

    Item {
        id: polaroid
        visible: decor.card.showIcon
        width: decor.card.s(40)
        height: decor.card.s(46)
        x: decor.iconBoxX + decor.card.s(20) - width / 2
        y: decor.iconBoxY + decor.card.s(21) - height / 2
        transformOrigin: Item.Center
        property real sway: 0
        SequentialAnimation on sway {
            running: decor.card.decorActive && polaroid.visible
            loops: Animation.Infinite
            NumberAnimation { to: 1; duration: 2300; easing.type: Easing.InOutSine }
            NumberAnimation { to: -1; duration: 2300; easing.type: Easing.InOutSine }
        }
        rotation: (I18n.rtl ? 5 : -5) + sway * 1.4

        Rectangle {
            anchors.fill: parent
            anchors.topMargin: decor.card.s(1.5)
            anchors.bottomMargin: -decor.card.s(1.5)
            radius: decor.card.s(2.5)
            color: Qt.rgba(0, 0, 0, 0.28)
        }

        Rectangle {
            id: paper
            anchors.fill: parent
            radius: decor.card.s(2.5)
            color: Festive.cream
            border.width: Math.max(0.5, decor.card.s(0.6))
            border.color: Festive.snowShade
        }

        Item {
            id: photo
            x: decor.card.s(3)
            y: decor.card.s(3)
            width: parent.width - decor.card.s(6)
            height: decor.card.s(34)
            clip: true

            Rectangle {
                anchors.fill: parent
                color: Qt.darker(Festive.green, 2.6)
            }

            Text {
                anchors.centerIn: parent
                visible: !decor.ready
                text: "󰄀"
                font.family: ThemeBackend.iconFont
                font.pixelSize: decor.card.s(16)
                color: Festive.gold
            }

            BoundedImage {
                id: photoImage
                anchors.fill: parent
                source: decor.card.imageSource
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                opacity: decor.ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            }

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.22) }
                    GradientStop { position: 0.45; color: "transparent" }
                }
            }
        }

        Rectangle {
            x: decor.card.s(3)
            y: photo.y + photo.height + decor.card.s(3.5)
            width: decor.card.s(14)
            height: Math.max(1, decor.card.s(1.4))
            radius: height / 2
            color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.55)
        }

        Canvas {
            id: tape
            readonly property real u: decor.card.s(1)
            width: 17 * u
            height: 6.5 * u
            x: parent.width - width * 0.62
            y: parent.height - height * 0.5
            rotation: -40
            onUChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                ctx.scale(u, u);
                ctx.globalAlpha = 0.88;
                ctx.fillStyle = "#fbfdff";
                ctx.fillRect(0, 0, 17, 6.5);
                ctx.fillStyle = Festive.red;
                for (let x = -8; x < 20; x += 5) {
                    ctx.beginPath();
                    ctx.moveTo(x, 6.5);
                    ctx.lineTo(x + 2.5, 6.5);
                    ctx.lineTo(x + 2.5 + 6.5, 0);
                    ctx.lineTo(x + 6.5, 0);
                    ctx.closePath();
                    ctx.fill();
                }
            }
        }
    }

    Loader {
        anchors.fill: parent
        Component.onCompleted: setSource(Qt.resolvedUrl("ChristmasOver.qml"), { card: decor.card })
    }
}
