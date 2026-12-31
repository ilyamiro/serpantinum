import QtQuick
import "../../"
import ".."
import "../../reusables"
import "../../reusables/canvas/CanvasGeometry.js" as CanvasGeometry

Rectangle {
    id: card

    required property var entry
    property var hostScreen: null
    property bool inView: false
    property string sampleImage: ""

    signal picked()

    readonly property bool picksFile: !WidgetRegistry.isPluginType(card.entry.id) && WidgetRegistry.pickerFor(card.entry.id) !== null
    readonly property string faceType: card.picksFile ? "image" : card.entry.id
    readonly property string faceVariant: WidgetRegistry.defaultVariant(card.faceType)
    readonly property var baseSize: WidgetRegistry.defaultSize(card.entry.id, "", card.hostScreen)
    property var faceSize: card.baseSize
    property bool wanted: false

    onInViewChanged: if (inView) wanted = true
    Component.onCompleted: if (inView) wanted = true

    radius: ThemeBackend.borderRadius
    color: Qt.alpha(ThemeBackend.surface1, cardMa.containsMouse ? 1 : 0)
    Behavior on color { ColorAnimation { duration: 150 } }

    Item {
        id: previewArea
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: nameText.top
        anchors.margins: Scaler.s(10)

        Item {
            id: stage
            readonly property Item glassCoordSpace: stage
            readonly property point glassCoordOffset: card.hostScreen
                ? Qt.point((card.hostScreen.width - stage.width) / 2, (card.hostScreen.height - stage.height) / 2)
                : Qt.point(0, 0)
            anchors.centerIn: parent
            width: card.faceSize.w
            height: card.faceSize.h
            scale: Math.min(1, previewArea.width / Math.max(1, width), previewArea.height / Math.max(1, height))
            opacity: face.status === Loader.Ready ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }

            Loader {
                id: face
                anchors.fill: parent
                enabled: false
                asynchronous: true
                active: card.wanted
                visible: card.inView
                readonly property url faceUrl: WidgetRegistry.faceFile(card.faceType, card.faceVariant)
                onFaceUrlChanged: WidgetRegistry.applyFace(face, card.faceType, faceUrl)
                Component.onCompleted: WidgetRegistry.applyFace(face, card.faceType, faceUrl)
                onLoaded: {
                    if (item.previewMode !== undefined) item.previewMode = true;
                    if (item.previewDemo !== undefined) item.previewDemo = true;
                    if (item.variant !== undefined) item.variant = card.faceVariant;
                    if (card.picksFile) item.imagePath = Qt.binding(() => card.sampleImage);
                    let props = WidgetRegistry.variantProps(card.faceType, card.faceVariant);
                    if (props) CanvasGeometry.applyCustomProps(item, props);
                    card.faceSize = CanvasGeometry.clampResize(item, card.baseSize.w, card.baseSize.h, 0, 0, true);
                }
            }
        }

        Rectangle {
            visible: card.picksFile || face.status === Loader.Error
            anchors.centerIn: parent
            width: Scaler.s(40)
            height: width
            radius: Math.min(ThemeBackend.borderRadius, width / 2)
            color: ThemeBackend.base

            Text {
                anchors.centerIn: parent
                text: card.entry.icon
                font.family: ThemeBackend.iconFont
                font.pixelSize: Scaler.s(20)
                color: ThemeBackend.text
            }
        }
    }

    Text {
        id: nameText
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Scaler.s(10)
        horizontalAlignment: Text.AlignHCenter
        text: card.entry.name
        textFormat: Text.PlainText
        elide: Text.ElideRight
        maximumLineCount: 1
        font.family: ThemeBackend.fontFamily
        font.pixelSize: Scaler.s(11)
        font.bold: true
        color: ThemeBackend.text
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
