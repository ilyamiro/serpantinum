import QtQuick
import QtQuick.Effects
import "../../"
import ".."
import "../../reusables"
import "../../reusables/canvas/CanvasGeometry.js" as CanvasGeometry

Rectangle {
    id: card

    required property var entry
    property var hostScreen: null
    property bool inView: false
    property bool loadAllowed: true
    property string wallpaper: ""

    signal picked()

    readonly property real inset: Scaler.s(4)
    readonly property bool picksFile: !WidgetRegistry.isPluginType(card.entry.id) && WidgetRegistry.pickerFor(card.entry.id) !== null
    readonly property string faceVariant: WidgetRegistry.defaultVariant(card.entry.id)
    readonly property var baseSize: WidgetRegistry.defaultSize(card.entry.id, "", card.hostScreen)
    property var faceSize: card.baseSize
    property bool wanted: false
    property bool seen: false

    readonly property bool loadNow: inView && loadAllowed
    onInViewChanged: if (inView) seen = true
    onLoadNowChanged: if (loadNow) wanted = true
    Component.onCompleted: {
        if (inView) seen = true;
        if (loadNow) wanted = true;
    }

    implicitHeight: well.height + nameRow.height + inset
    radius: ThemeBackend.borderRadius
    color: cardGlass.active ? "transparent" : (cardMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0)
    scale: cardMa.pressed ? 0.97 : 1
    Behavior on color { ColorAnimation { duration: 150 } }
    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

    GlassFill {
        id: cardGlass
        anchors.fill: parent
        radius: parent.radius
        tintColor: cardMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0
        tintAmount: cardMa.containsMouse ? 0.45 : 0.25
    }

    Rectangle {
        id: well
        x: card.inset
        y: card.inset
        width: card.width - card.inset * 2
        height: Scaler.s(56)
        radius: Math.max(0, card.radius - card.inset)
        color: ThemeBackend.mantle

        Rectangle {
            id: wellMask
            anchors.fill: parent
            radius: parent.radius
            visible: false
            layer.enabled: card.seen
        }

        Image {
            anchors.fill: parent
            visible: card.inView
            source: card.seen ? Caching.fileUrl(card.wallpaper) : ""
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: Scaler.s(480)
            mipmap: true
            opacity: status === Image.Ready ? (card.picksFile ? 0.35 : 1) : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            layer.enabled: card.seen
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: wellMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }
        }

        Item {
            id: stage
            readonly property Item glassBackdropItem: null
            readonly property Item glassCoordSpace: stage
            readonly property point glassCoordOffset: card.hostScreen
                ? Qt.point((card.hostScreen.width - stage.width) / 2, (card.hostScreen.height - stage.height) / 2)
                : Qt.point(0, 0)
            readonly property real fit: Math.min(1, (well.width - Scaler.s(12)) / Math.max(1, width), (well.height - Scaler.s(10)) / Math.max(1, height))
            property real lift: cardMa.containsMouse ? 1.06 : 1
            Behavior on lift { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

            anchors.centerIn: parent
            width: card.faceSize.w
            height: card.faceSize.h
            scale: fit * lift
            visible: !card.picksFile
            opacity: face.status === Loader.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }

            Loader {
                id: face
                anchors.fill: parent
                enabled: false
                asynchronous: true
                active: card.wanted && !card.picksFile
                visible: card.inView
                readonly property url faceUrl: WidgetRegistry.faceFile(card.entry.id, card.faceVariant)
                onFaceUrlChanged: WidgetRegistry.applyFace(face, card.entry.id, faceUrl)
                Component.onCompleted: WidgetRegistry.applyFace(face, card.entry.id, faceUrl)
                onLoaded: {
                    if (item.previewMode !== undefined) item.previewMode = true;
                    if (item.previewDemo !== undefined) item.previewDemo = true;
                    if (item.variant !== undefined) item.variant = card.faceVariant;
                    let props = WidgetRegistry.variantProps(card.entry.id, card.faceVariant);
                    if (props) CanvasGeometry.applyCustomProps(item, props);
                    card.faceSize = CanvasGeometry.clampResize(item, card.baseSize.w, card.baseSize.h, 0, 0, true);
                }
            }
        }

        Rectangle {
            visible: card.picksFile || face.status === Loader.Error
            anchors.centerIn: parent
            width: Scaler.s(28)
            height: width
            radius: Math.min(ThemeBackend.borderRadius, width / 2)
            scale: stage.lift
            color: ThemeBackend.surface0

            Text {
                anchors.centerIn: parent
                text: card.entry.icon
                font.family: ThemeBackend.iconFont
                font.pixelSize: Scaler.s(14)
                color: ThemeBackend.mauve
            }
        }
    }

    Item {
        id: nameRow
        anchors.top: well.bottom
        anchors.left: well.left
        anchors.right: well.right
        anchors.leftMargin: Scaler.s(3)
        anchors.rightMargin: Scaler.s(3)
        height: Scaler.s(20)

        Text {
            id: nameIcon
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: card.entry.icon
            font.family: ThemeBackend.iconFont
            font.pixelSize: Scaler.s(11)
            color: cardMa.containsMouse ? ThemeBackend.mauve : ThemeBackend.subtext0
            Behavior on color { ColorAnimation { duration: 150 } }
        }

        Text {
            anchors.left: nameIcon.right
            anchors.right: addIcon.left
            anchors.leftMargin: Scaler.s(5)
            anchors.rightMargin: Scaler.s(4)
            anchors.verticalCenter: parent.verticalCenter
            text: card.entry.name
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.family: ThemeBackend.fontFamily
            font.pixelSize: Scaler.s(10)
            font.bold: true
            color: ThemeBackend.text
        }

        Text {
            id: addIcon
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "󰐕"
            font.family: ThemeBackend.iconFont
            font.pixelSize: Scaler.s(11)
            color: ThemeBackend.mauve
            opacity: cardMa.containsMouse ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }
    }

    MouseArea {
        id: cardMa
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            Sounds.playSfx("reusables/clickbutton/click.wav");
            card.picked();
        }
    }
}
