import QtQuick
import "../../"
import "../"

Item {
    id: root

    property Item sourceItem: null
    property real activeAmount: 0
    property real radius: Math.min(width, height) / 2
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    property real sampleX: x
    property real sampleY: y
    property real sampleWidth: width
    property real sampleHeight: height
    property real glassPad: 6
    property real shadowAmt: 0.34
    property real energy: activeAmount
    property real motion: 0
    property real morph: 0
    property real frost: 0.25
    property real ior: 1.58
    property real dispersion: 0.065
    property real rim: 0.92
    property real saturation: 1.18
    property color tintColor: ThemeBackend.isLightTheme ? "#ffffff" : ThemeBackend.base
    property real tintAmount: 0.0
    property point cursorPos: Qt.point(width * 0.5, height * 0.5)
    property real hover: 0

    readonly property bool liveActive: ThemeBackend.liquidGlass
        && sourceItem !== null
        && activeAmount > 0.008
        && width > 2
        && height > 2
        && sourceItem.width > 2
        && sourceItem.height > 2

    visible: liveActive
    opacity: Math.max(0, Math.min(1, activeAmount))

    Loader {
        id: lensLoader
        anchors.centerIn: parent
        width: root.width + root.glassPad * 2
        height: root.height + root.glassPad * 2
        active: root.liveActive
        visible: active
        sourceComponent: lensComp
    }

    Component {
        id: lensComp

        Item {
            id: lensRoot
            anchors.fill: parent

            readonly property real srcW: Math.max(1, root.sourceItem ? root.sourceItem.width : 1)
            readonly property real srcH: Math.max(1, root.sourceItem ? root.sourceItem.height : 1)
            readonly property real frameX: root.sampleX - root.glassPad
            readonly property real frameY: root.sampleY - root.glassPad
            readonly property real frameW: Math.max(1, root.sampleWidth + root.glassPad * 2)
            readonly property real frameH: Math.max(1, root.sampleHeight + root.glassPad * 2)
            readonly property real vx0: Math.max(0.0, Math.min(0.98, (1 - frameX) / frameW))
            readonly property real vy0: Math.max(0.0, Math.min(0.98, (1 - frameY) / frameH))
            readonly property real vx1: Math.max(vx0 + 0.01, Math.min(1.0, (srcW - 1 - frameX) / frameW))
            readonly property real vy1: Math.max(vy0 + 0.01, Math.min(1.0, (srcH - 1 - frameY) / frameH))

            ShaderEffectSource {
                id: localSrc
                visible: false
                sourceItem: root.sourceItem
                hideSource: false
                live: true
                mipmap: true
                smooth: true
                recursive: false
                textureSize: Qt.size(Math.min(1024, Math.max(2, Math.ceil(lensRoot.srcW))), Math.min(1024, Math.max(2, Math.ceil(lensRoot.srcH))))
            }

            LiquidGlass {
                anchors.fill: parent
                src: localSrc
                glassPad: root.glassPad
                shadowAmt: root.shadowAmt
                topLeftRadius: root.topLeftRadius
                topRightRadius: root.topRightRadius
                bottomLeftRadius: root.bottomLeftRadius
                bottomRightRadius: root.bottomRightRadius
                tintColor: root.tintColor
                tintAmount: root.tintAmount
                bezel: Math.max(4, Math.min(18, Math.min(root.width, root.height) * 0.42))
                thickness: bezel * 1.25
                ior: root.ior
                dispersion: root.dispersion
                frost: root.frost
                rim: root.rim
                saturation: root.saturation
                clear: 1
                energy: root.energy
                motion: root.motion
                morph: root.morph
                hover: root.hover
                cursorPos: Qt.point(root.cursorPos.x + root.glassPad, root.cursorPos.y + root.glassPad)
                sourceRect: Qt.rect(lensRoot.frameX / lensRoot.srcW, lensRoot.frameY / lensRoot.srcH, lensRoot.frameW / lensRoot.srcW, lensRoot.frameH / lensRoot.srcH)
                validRect: Qt.rect(lensRoot.vx0, lensRoot.vy0, lensRoot.vx1 - lensRoot.vx0, lensRoot.vy1 - lensRoot.vy0)
                unpremul: 1
            }
        }
    }
}
