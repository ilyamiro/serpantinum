import QtQuick
import QtQuick.Window
import QtQuick.Effects
import QtQuick.Shapes
import "../"

Item {
    id: borderLayer
    required property var root
    property alias maskRectOuter: borderProxy
    property alias chargeAnim: chargeAnim

    readonly property bool borderActive: root.active && !ThemeBackend.liquidGlass && !Festive.decorations

    anchors.fill: parent
    visible: !ThemeBackend.liquidGlass

    readonly property real sw: root.s(6)
    readonly property real inset: (sw / 2) + root.s(0.5)
    readonly property real r: ThemeBackend.borderRadius - inset
    readonly property real straightLines: 2 * (width - 2 * inset - 2 * r) + 2 * (height - 2 * inset - 2 * r)
    readonly property real arcLines: 2 * Math.PI * r
    readonly property real perimeter: Math.max(1, straightLines + arcLines)

    QtObject {
        id: borderProxy
        property real drawProgress: 0
        readonly property real perimeter: borderLayer.perimeter
    }

    NumberAnimation {
        id: chargeAnim
        target: borderProxy
        property: "drawProgress"
        from: 0
        to: borderLayer.perimeter
        duration: 1200
        easing.type: Easing.OutCubic
        running: false
    }

    Loader {
        id: borderLoader
        anchors.fill: parent
        active: borderLayer.borderActive && borderLayer.width > 0 && borderLayer.height > 0
        sourceComponent: Component {
            Item {
                anchors.fill: parent

                Shape {
                    id: maskRectOuterShape
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true
                    preferredRendererType: Shape.GeometryRenderer

                    readonly property real sw: borderLayer.sw
                    readonly property real inset: borderLayer.inset
                    readonly property real w: width
                    readonly property real h: height
                    readonly property real r: borderLayer.r
                    readonly property real perimeter: borderLayer.perimeter

                    ShapePath {
                        strokeWidth: maskRectOuterShape.sw
                        strokeColor: "black"
                        fillColor: "transparent"
                        capStyle: ShapePath.FlatCap

                        dashPattern: [maskRectOuterShape.perimeter / maskRectOuterShape.sw, maskRectOuterShape.perimeter / maskRectOuterShape.sw]
                        dashOffset: (maskRectOuterShape.perimeter - borderProxy.drawProgress) / maskRectOuterShape.sw

                        startX: maskRectOuterShape.inset
                        startY: maskRectOuterShape.h - maskRectOuterShape.inset - maskRectOuterShape.r

                        PathLine { x: maskRectOuterShape.inset; y: maskRectOuterShape.inset + maskRectOuterShape.r }
                        PathArc {
                            x: maskRectOuterShape.inset + maskRectOuterShape.r; y: maskRectOuterShape.inset
                            radiusX: maskRectOuterShape.r; radiusY: maskRectOuterShape.r; direction: PathArc.Clockwise
                        }
                        PathLine { x: maskRectOuterShape.w - maskRectOuterShape.inset - maskRectOuterShape.r; y: maskRectOuterShape.inset }
                        PathArc {
                            x: maskRectOuterShape.w - maskRectOuterShape.inset; y: maskRectOuterShape.inset + maskRectOuterShape.r
                            radiusX: maskRectOuterShape.r; radiusY: maskRectOuterShape.r; direction: PathArc.Clockwise
                        }
                        PathLine { x: maskRectOuterShape.w - maskRectOuterShape.inset; y: maskRectOuterShape.h - maskRectOuterShape.inset - maskRectOuterShape.r }
                        PathArc {
                            x: maskRectOuterShape.w - maskRectOuterShape.inset - maskRectOuterShape.r; y: maskRectOuterShape.h - maskRectOuterShape.inset
                            radiusX: maskRectOuterShape.r; radiusY: maskRectOuterShape.r; direction: PathArc.Clockwise
                        }
                        PathLine { x: maskRectOuterShape.inset + maskRectOuterShape.r; y: maskRectOuterShape.h - maskRectOuterShape.inset }
                        PathArc {
                            x: maskRectOuterShape.inset; y: maskRectOuterShape.h - maskRectOuterShape.inset - maskRectOuterShape.r
                            radiusX: maskRectOuterShape.r; radiusY: maskRectOuterShape.r; direction: PathArc.Clockwise
                        }
                    }
                }

                Item {
                    id: gradContainer
                    anchors.fill: parent
                    visible: false
                    opacity: ThemeBackend.elementOpacity
                    clip: true
                    layer.enabled: true
                    layer.smooth: true
                    layer.textureSize: Qt.size(Math.max(1, Math.round(width / 4)), Math.max(1, Math.round(height / 4)))

                    Rectangle {
                        width: Math.max(parent.width, parent.height) * 2
                        height: width
                        anchors.centerIn: parent

                        NumberAnimation on rotation {
                            from: 0; to: 360; duration: 5000
                            loops: Animation.Infinite
                            running: borderLayer.borderActive
                        }

                        gradient: Gradient {
                            GradientStop { position: 0.0; color: root.bc1; Behavior on color { ColorAnimation { duration: 800; easing.type: Easing.InOutQuad } } }
                            GradientStop { position: 0.33; color: root.bc2; Behavior on color { ColorAnimation { duration: 800; easing.type: Easing.InOutQuad } } }
                            GradientStop { position: 0.66; color: root.bc3; Behavior on color { ColorAnimation { duration: 800; easing.type: Easing.InOutQuad } } }
                            GradientStop { position: 1.0; color: root.bc4; Behavior on color { ColorAnimation { duration: 800; easing.type: Easing.InOutQuad } } }
                        }
                    }
                }

                MultiEffect {
                    source: gradContainer
                    anchors.fill: parent
                    maskEnabled: true
                    maskSource: maskRectOuterShape
                }
            }
        }
    }
}
