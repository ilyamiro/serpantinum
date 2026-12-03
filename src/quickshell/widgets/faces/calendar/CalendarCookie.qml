import QtQuick
import "../../../"

Item {
    id: cookie

    property color color: ThemeBackend.mauve
    property real shapeOpacity: 1.0
    property vector4d shape: Qt.vector4d(10, 0.055, 1, 1)

    ShaderEffect {
        anchors.centerIn: parent
        width: Math.min(cookie.width, cookie.height) / 0.72
        height: width
        opacity: cookie.shapeOpacity
        property vector2d itemSize: Qt.vector2d(width, height)
        property color accentColor: cookie.color
        property vector4d cfg1: cookie.shape
        property vector4d cfg2: cookie.shape
        property vector4d params: Qt.vector4d(0, 0, 0, 0)
        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/loader_blob.frag.qsb"
    }
}
