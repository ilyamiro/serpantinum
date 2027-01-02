import QtQuick
import QtQuick.Effects
import "../../"

Item {
    id: root

    property string source: ""
    property bool muted: false
    property int decodeWidth: 1280
    property real radius: ThemeBackend.borderRadius
    readonly property bool ready: image.status === Image.Ready
    readonly property real aspect: image.implicitHeight > 0 ? image.implicitWidth / image.implicitHeight : 1.6

    Rectangle {
        id: mask
        anchors.fill: parent
        radius: root.radius
        visible: false
        layer.enabled: true
    }

    Image {
        id: image
        anchors.fill: parent
        source: root.source
        asynchronous: true
        cache: false
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: root.decodeWidth
        mipmap: true
        opacity: root.muted ? 0.35 : 1.0
        Behavior on opacity { NumberAnimation { duration: 150 } }
        layer.enabled: true
        layer.effect: MultiEffect {
            saturation: root.muted ? -1.0 : 0.0
            Behavior on saturation { NumberAnimation { duration: 150 } }
            maskEnabled: true
            maskSource: mask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    }
}
