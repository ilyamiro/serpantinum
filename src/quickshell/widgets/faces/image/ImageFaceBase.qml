import QtQuick
import QtQuick.Window
import "../../../reusables"
import "../../../"

Item {
    id: root
    anchors.fill: parent
    clip: root.shape === "rect"

    property bool previewMode: false
    property string shape: "rect"
    property string imagePath: ""

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode

    readonly property bool roundShape: root.shape === "round"
    readonly property bool roundedShape: root.shape === "rounded"

    property real minWidth: root.roundShape ? 40 : 30
    property real minHeight: root.roundShape ? 40 : 30
    property real maxWidth: root.roundShape ? 3000 : 4000
    property real maxHeight: root.roundShape ? 3000 : 4000
    property real minAspect: root.roundShape ? 1.0 : 0.02
    property real maxAspect: root.roundShape ? 1.0 : 50.0
    property bool isRound: root.roundShape

    readonly property string imageSource: root.imagePath !== "" ? (root.imagePath.startsWith("file://") ? root.imagePath : "file://" + root.imagePath) : ""
    readonly property real cornerRadius: root.roundShape ? (width / 2) : (root.roundedShape ? (ThemeBackend.borderRadius !== undefined ? ThemeBackend.borderRadius : 12) : 0)

    Rectangle {
        anchors.fill: parent
        color: (root.imagePath === "" || srcImage.status !== Image.Ready) ? ThemeBackend.surface0 : "transparent"
        radius: root.cornerRadius
        clip: root.shape === "rect"
        antialiasing: root.shape !== "rect"

        BoundedImage {
            id: srcImage
            anchors.fill: parent
            source: root.imageSource
            fillMode: root.roundShape ? Image.PreserveAspectCrop : Image.PreserveAspectFit
            asynchronous: true
            cache: true
            smooth: true
            antialiasing: true
            allowAnimation: true
            playing: root.visible && !root.previewMode && (!root.Window.window || root.Window.window.visible)
            visible: status === Image.Ready
            opacity: root.shape === "rect" ? 1.0 : 0.001
        }

        Loader {
            anchors.fill: parent
            active: root.roundShape && root.imagePath !== "" && srcImage.status === Image.Ready && srcImage.image !== null
            sourceComponent: ShaderEffect {
                anchors.fill: parent
                property variant src: srcImage.image
                property vector2d itemSize: Qt.vector2d(width, height)
                property vector2d texSize: Qt.vector2d(
                    srcImage.image ? srcImage.image.implicitWidth : width,
                    srcImage.image ? srcImage.image.implicitHeight : height
                )
                property real radius: Math.min(width, height) / 2
                property real expandProgress: 0.0
                property real fitMargin: 0.0
                property real dpr: (Screen.devicePixelRatio && Screen.devicePixelRatio > 0) ? Screen.devicePixelRatio : 1
                fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/rounded_image.frag.qsb"
            }
        }

        Loader {
            anchors.fill: parent
            active: root.roundedShape && root.imagePath !== "" && srcImage.status === Image.Ready && srcImage.image !== null
            sourceComponent: Item {
                anchors.fill: parent
                ShaderEffect {
                    readonly property real pw: srcImage.paintedWidth > 0 ? srcImage.paintedWidth : parent.width
                    readonly property real ph: srcImage.paintedHeight > 0 ? srcImage.paintedHeight : parent.height
                    x: Math.round((parent.width - pw) / 2)
                    y: Math.round((parent.height - ph) / 2)
                    width: Math.round(pw)
                    height: Math.round(ph)
                    property variant src: srcImage.image
                    property vector2d itemSize: Qt.vector2d(width, height)
                    property vector4d radii: Qt.vector4d(root.cornerRadius, root.cornerRadius, root.cornerRadius, root.cornerRadius)
                    property real fillAlpha: 0.0
                    fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/rounded_mask.frag.qsb"
                }
            }
        }

        Item {
            anchors.fill: parent
            visible: root.imagePath === "" || srcImage.status !== Image.Ready

            Text {
                anchors.centerIn: parent
                text: "󰋩"
                font.family: ThemeBackend.iconFont
                font.pixelSize: Math.max(16, Math.min(root.width, root.height) * 0.35)
                color: ThemeBackend.subtext0
            }
        }
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: 10
        sourceComponent: ImageChristmasDecor {
            readonly property bool hasImg: root.imagePath !== "" && srcImage.status === Image.Ready && srcImage.paintedWidth > 0 && srcImage.paintedHeight > 0
            readonly property bool usePainted: !root.roundShape && hasImg
            shape: root.shape
            cornerRadius: root.cornerRadius
            frameX: usePainted ? Math.round((root.width - srcImage.paintedWidth) / 2) : 0
            frameY: usePainted ? Math.round((root.height - srcImage.paintedHeight) / 2) : 0
            frameW: usePainted ? Math.round(srcImage.paintedWidth) : root.width
            frameH: usePainted ? Math.round(srcImage.paintedHeight) : root.height
            running: root.christmasRunning
        }
    }
}
