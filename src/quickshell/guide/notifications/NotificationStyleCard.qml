import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"

Rectangle {
    id: styleCard
    required property var tab
    required property var variant
    property bool selected: false
    property string faceFile: "Default.qml"
    property var sampleModel: ({})
    readonly property bool onScreen: typeof tab.inView === "function" ? tab.inView(styleCard) : tab.visible

    onOnScreenChanged: loadPreview()

    function loadPreview() {
        if (!onScreen) {
            if (preview.status !== Loader.Null) preview.source = "";
            return;
        }
        if (preview.status !== Loader.Null) return;
        preview.setSource(Qt.resolvedUrl("../../notifications/types/" + faceFile), {
            root: rootObj,
            cardStyle: variant.id,
            model: sampleModel
        });
    }

    readonly property var rootObj: tab.rootObj
    property real popScale: 1.0
    property real flashOpacity: 0.0

    signal picked(string id)

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    Layout.alignment: Qt.AlignTop
    implicitHeight: innerCol.implicitHeight + rootObj.s(16)
    radius: ThemeBackend.borderRadius + (selected ? 0.8 * Math.min(8, ThemeBackend.borderRadius) : 0)
    Behavior on radius { NumberAnimation { duration: 400; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.42, 1.67, 0.21, 0.9, 1, 1] } }
    clip: true

    color: ThemeBackend.liquidGlass ? "transparent" : (mouse.pressed
        ? Qt.darker(ThemeBackend.surface0, 1.15)
        : (selected
            ? (mouse.containsMouse ? Qt.lighter(ThemeBackend.surface0, 1.30) : Qt.lighter(ThemeBackend.surface0, 1.24))
            : (mouse.containsMouse ? Qt.lighter(ThemeBackend.surface0, 1.10) : ThemeBackend.surface0)))

    GlassFill {
        id: glass
        anchors.fill: parent
        allowed: styleCard.onScreen
        radius: parent.radius
        tintColor: ThemeBackend.surface0
        tintAmount: styleCard.selected ? 0.45 : 0.25
        press: mouse.pressed ? 0.8 : (mouse.containsMouse ? 0.25 : 0)
        pulse: Math.min(1, styleCard.flashOpacity * 2.5)
        Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
    }

    Behavior on color { ColorAnimation { duration: 150 } }

    scale: (mouse.pressed ? 0.985 : (mouse.containsMouse ? 1.015 : 1.0)) * styleCard.popScale
    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: "#ffffff"
        opacity: styleCard.flashOpacity
        visible: !glass.active && styleCard.flashOpacity > 0.001
    }

    NumberAnimation {
        id: flashAnim
        target: styleCard
        property: "flashOpacity"
        to: 0
        duration: 400
        easing.type: Easing.OutExpo
    }

    SequentialAnimation {
        id: popAnim
        NumberAnimation { target: styleCard; property: "popScale"; to: 1.02; duration: 100; easing.type: Easing.OutQuad }
        NumberAnimation { target: styleCard; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
    }

    ColumnLayout {
        id: innerCol
        anchors.fill: parent
        anchors.margins: rootObj.s(8)
        spacing: rootObj.s(8)

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitHeight: preview.item ? preview.item.implicitHeight : 0

            Loader {
                id: preview
                width: parent.width
                anchors.verticalCenter: parent.verticalCenter
                enabled: false
                visible: styleCard.onScreen
                Component.onCompleted: styleCard.loadPreview()
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.leftMargin: rootObj.s(2)
            Layout.rightMargin: rootObj.s(2)
            Layout.bottomMargin: rootObj.s(2)
            horizontalAlignment: I18n.textAlignment
            text: styleCard.variant.name
            font.family: ThemeBackend.fontFamily
            font.pixelSize: rootObj.s(13)
            font.weight: Font.Bold
            color: ThemeBackend.text
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            popAnim.start();
            styleCard.flashOpacity = 0.15;
            flashAnim.start();
            Sounds.playSfx("reusables/clickbutton/click.wav");
            styleCard.picked(styleCard.variant.id);
        }
    }
}
