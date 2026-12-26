import QtQuick
import "../"
import "../reusables"

Rectangle {
    id: root

    property color baseColor: ThemeBackend.surface0

    color: cardGlass.active ? "transparent" : root.baseColor
    radius: ThemeBackend.borderRadius

    GlassFill {
        id: cardGlass
        z: -1
        anchors.fill: parent
        radius: root.radius
        tintColor: root.baseColor
        tintAmount: 0.25
    }
}
