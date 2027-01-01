import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../"
import "../../reusables"
import "../../lock/LockIntro.js" as LockIntro

Rectangle {
    id: tile
    required property var tab
    required property string introId
    property bool selected: false
    property bool interactive: true

    signal picked()

    readonly property var rootObj: tab.rootObj
    readonly property bool hovered: mouse.containsMouse
    readonly property int duration: tab.introDuration(introId)
    readonly property real restProgress: LockIntro.restProgress(introId)
    property real popScale: 1.0
    property real flashOpacity: 0.0
    property real progress: restProgress

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: innerCol.implicitHeight + rootObj.s(16)
    radius: ThemeBackend.borderRadius + (selected ? 0.8 * Math.min(8, ThemeBackend.borderRadius) : 0)
    Behavior on radius { NumberAnimation { duration: 400; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.42, 1.67, 0.21, 0.9, 1, 1] } }
    clip: true

    color: ThemeBackend.liquidGlass ? "transparent" : (mouse.pressed && tile.interactive
        ? Qt.darker(ThemeBackend.surface0, 1.15)
        : (selected
            ? (hovered ? Qt.lighter(ThemeBackend.surface0, 1.30) : Qt.lighter(ThemeBackend.surface0, 1.24))
            : (hovered ? Qt.lighter(ThemeBackend.surface0, 1.10) : ThemeBackend.surface0)))
    Behavior on color { ColorAnimation { duration: 150 } }

    scale: ((mouse.pressed && tile.interactive) ? 0.985 : (hovered ? 1.015 : 1.0)) * tile.popScale
    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

    GlassFill {
        id: glass
        anchors.fill: parent
        radius: parent.radius
        tintColor: ThemeBackend.surface0
        tintAmount: tile.selected ? 0.45 : 0.25
        press: (mouse.pressed && tile.interactive) ? 0.8 : (tile.hovered ? 0.25 : 0)
        pulse: Math.min(1, tile.flashOpacity * 2.5)
        Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
    }

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: "#ffffff"
        opacity: tile.flashOpacity
        visible: !glass.active && tile.flashOpacity > 0.001
    }

    NumberAnimation {
        id: flashAnim
        target: tile
        property: "flashOpacity"
        to: 0
        duration: 400
        easing.type: Easing.OutExpo
    }

    SequentialAnimation {
        id: popAnim
        NumberAnimation { target: tile; property: "popScale"; to: 1.02; duration: 100; easing.type: Easing.OutQuad }
        NumberAnimation { target: tile; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
    }

    onHoveredChanged: {
        if (hovered && visible) {
            restAnim.stop();
            loopAnim.restart();
        } else {
            loopAnim.stop();
            restAnim.restart();
        }
    }

    onVisibleChanged: {
        if (!visible) {
            loopAnim.stop();
            restAnim.stop();
        }
    }

    SequentialAnimation {
        id: loopAnim
        loops: Animation.Infinite
        PropertyAction { target: tile; property: "progress"; value: 0.0 }
        PauseAnimation { duration: 350 }
        NumberAnimation {
            target: tile
            property: "progress"
            from: 0.0
            to: 1.0
            duration: tile.duration
            easing.type: Easing.Linear
        }
        PauseAnimation { duration: 700 }
    }

    NumberAnimation {
        id: restAnim
        target: tile
        property: "progress"
        to: tile.restProgress
        duration: 250
        easing.type: Easing.OutCubic
    }

    ColumnLayout {
        id: innerCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: tile.rootObj.s(8)
        spacing: tile.rootObj.s(8)
        opacity: (tile.interactive && !tile.selected) ? (tile.hovered ? 0.7 : 0.4) : 1.0
        Behavior on opacity { NumberAnimation { duration: 150 } }

        Item {
            id: previewBox
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(width * 9 / 16)

            Rectangle {
                id: tileMask
                anchors.fill: parent
                radius: ThemeBackend.borderRadius
                color: "black"
                visible: false
                layer.enabled: true
            }

            Item {
                id: tileContent
                anchors.fill: parent
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: tileMask
                }

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: ThemeBackend.mauve }
                        GradientStop { position: 1.0; color: ThemeBackend.blue }
                    }
                }

                BoundedImage {
                    anchors.fill: parent
                    source: tile.tab.previewBackgroundSource
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    visible: source !== ""
                }

                Rectangle {
                    id: desktopMock
                    anchors.fill: parent
                    color: ThemeBackend.base
                    visible: false
                    layer.enabled: true

                    Rectangle {
                        x: parent.width * 0.06
                        y: parent.height * 0.14
                        width: parent.width * 0.5
                        height: parent.height * 0.72
                        radius: tile.rootObj.s(4)
                        color: ThemeBackend.surface0
                        border.color: ThemeBackend.surface2
                        border.width: 1

                        Rectangle {
                            width: parent.width
                            height: parent.height * 0.12
                            radius: parent.radius
                            color: ThemeBackend.surface1
                        }
                    }

                    Rectangle {
                        x: parent.width * 0.6
                        y: parent.height * 0.14
                        width: parent.width * 0.34
                        height: parent.height * 0.34
                        radius: tile.rootObj.s(4)
                        color: ThemeBackend.mantle
                        border.color: ThemeBackend.surface2
                        border.width: 1
                    }

                    Rectangle {
                        x: parent.width * 0.6
                        y: parent.height * 0.52
                        width: parent.width * 0.34
                        height: parent.height * 0.34
                        radius: tile.rootObj.s(4)
                        color: ThemeBackend.surface0
                        border.color: ThemeBackend.surface2
                        border.width: 1
                    }
                }

                Loader {
                    anchors.fill: parent
                    sourceComponent: {
                        if (tile.introId === "wave") return waveShaderComp;
                        if (tile.introId === "christmas") return christmasShaderComp;
                        if (tile.introId === "shatter") return shatterShaderComp;
                        if (tile.introId === "curl") return curlShaderComp;
                        if (tile.introId === "burn") return burnShaderComp;
                        if (tile.introId === "drop") return dropShaderComp;
                        if (tile.introId === "flip") return flipShaderComp;
                        if (tile.introId === "glitch") return glitchShaderComp;
                        return null;
                    }
                }

                Component {
                    id: waveShaderComp
                    ShaderEffect {
                        anchors.fill: parent
                        property vector2d itemSize: Qt.vector2d(width, height)
                        property real reveal: tile.progress
                        property real s28: height * 28 / 1080
                        property color color0: ThemeBackend.crust
                        property color color1: ThemeBackend.surface1
                        property color color2: ThemeBackend.sapphire
                        property color color3: ThemeBackend.blue
                        property color color4: ThemeBackend.mauve
                        property var source: desktopMock
                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/curtain_wipe.frag.qsb"
                    }
                }

                Component {
                    id: christmasShaderComp
                    ShaderEffect {
                        anchors.fill: parent
                        property vector2d itemSize: Qt.vector2d(width, height)
                        property real reveal: tile.progress
                        property real time: tile.progress * tile.duration / 1000
                        property color snowColor: Festive.snow
                        property color shadeColor: Festive.snowShade
                        property color frostColor: Qt.lighter(Festive.blue, 1.35)
                        property color red: Festive.red
                        property color green: Festive.green
                        property color gold: Festive.gold
                        property var source: desktopMock
                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/lock_blizzard.frag.qsb"
                    }
                }

                Component {
                    id: shatterShaderComp
                    ShaderEffect {
                        anchors.fill: parent
                        property vector2d itemSize: Qt.vector2d(width, height)
                        property real reveal: tile.progress
                        property real seed: 0.41
                        property color rimColor: ThemeBackend.text
                        property color crackColor: ThemeBackend.sapphire
                        property color shadowColor: ThemeBackend.crust
                        property var source: desktopMock
                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/lock_shatter.frag.qsb"
                    }
                }

                Component {
                    id: curlShaderComp
                    ShaderEffect {
                        anchors.fill: parent
                        property vector2d itemSize: Qt.vector2d(width, height)
                        property real reveal: tile.progress
                        property real seed: 0.12
                        property color backColor: ThemeBackend.surface0
                        property color shadowColor: ThemeBackend.crust
                        property color highlightColor: ThemeBackend.text
                        property var source: desktopMock
                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/lock_curl.frag.qsb"
                    }
                }

                Component {
                    id: burnShaderComp
                    ShaderEffect {
                        anchors.fill: parent
                        property vector2d itemSize: Qt.vector2d(width, height)
                        property real reveal: tile.progress
                        property real time: tile.progress * tile.duration / 1000
                        property real seed: 0.53
                        property color peachColor: ThemeBackend.peach
                        property color redColor: ThemeBackend.red
                        property color yellowColor: ThemeBackend.yellow
                        property color crustColor: ThemeBackend.crust
                        property var source: desktopMock
                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/lock_burn.frag.qsb"
                    }
                }

                Component {
                    id: dropShaderComp
                    ShaderEffect {
                        anchors.fill: parent
                        property vector2d itemSize: Qt.vector2d(width, height)
                        property real reveal: tile.progress
                        property real time: tile.progress * tile.duration / 1000
                        property real seed: 0.37
                        property color rimColor: ThemeBackend.text
                        property color tintColor: ThemeBackend.sapphire
                        property color shadowColor: ThemeBackend.crust
                        property var source: desktopMock
                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/lock_drop.frag.qsb"
                    }
                }

                Component {
                    id: flipShaderComp
                    ShaderEffect {
                        anchors.fill: parent
                        property vector2d itemSize: Qt.vector2d(width, height)
                        property real reveal: tile.progress
                        property real seed: 0.24
                        property color rimColor: ThemeBackend.text
                        property color accentColor: ThemeBackend.sapphire
                        property color shadowColor: ThemeBackend.crust
                        property var source: desktopMock
                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/lock_flip.frag.qsb"
                    }
                }

                Component {
                    id: glitchShaderComp
                    ShaderEffect {
                        anchors.fill: parent
                        property vector2d itemSize: Qt.vector2d(width, height)
                        property real reveal: tile.progress
                        property real time: tile.progress * tile.duration / 1000
                        property real seed: 0.62
                        property color mauveColor: ThemeBackend.mauve
                        property color tealColor: ThemeBackend.teal
                        property color textColor: ThemeBackend.text
                        property color crustColor: ThemeBackend.crust
                        property var source: desktopMock
                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/lock_glitch.frag.qsb"
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.leftMargin: tile.rootObj.s(2)
            Layout.rightMargin: tile.rootObj.s(2)
            Layout.bottomMargin: tile.rootObj.s(2)
            text: tile.tab.introName(tile.introId)
            font.family: ThemeBackend.fontFamily
            font.pixelSize: tile.rootObj.s(13)
            font.weight: Font.Bold
            color: ThemeBackend.text
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: tile.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (!tile.interactive) return;
            popAnim.start();
            tile.flashOpacity = 0.15;
            flashAnim.start();
            Sounds.playSfx("reusables/clickbutton/click.wav");
            tile.picked();
        }
    }
}
