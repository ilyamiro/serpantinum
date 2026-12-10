import QtQuick
import QtQuick.Window
import QtQuick.Effects
import "../"

Item {
    id: backdrop
    required property var screenRoot
    property alias freezeWallpaperView: freezeWallpaperView
    property bool wallpaperSettled: false

    anchors.fill: parent

    readonly property real wallpaperReveal: screenRoot.isPlayingIntro ? 1.0 : screenRoot.panelReveal
    readonly property bool showFrozenDesktop: screenRoot.lockSettings.promptBackdropMode !== "wallpaper"
    readonly property real blurStrength: {
        let v = Number(screenRoot.lockSettings.wallpaperBlur);
        return isNaN(v) ? 0.5 : Math.max(0, Math.min(100, v)) / 100;
    }
    property real blurAmount: (screenRoot.inputActive ? 1.0 : 0.72) * blurStrength * 2
    Behavior on blurAmount {
        enabled: !screenRoot.isPlayingIntro && !screenRoot.isUnlocking
        NumberAnimation { duration: 500; easing.type: Easing.OutCubic }
    }

    Item {
        id: freezeBackdropLayer
        anchors.fill: parent
        z: 0

        Rectangle {
            anchors.fill: parent
            color: ThemeBackend.crust
        }

        Image {
            id: fallbackWallpaperView
            anchors.fill: parent
            source: screenRoot.wallpaperSource
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            sourceSize: Qt.size(Math.ceil(parent.width * (Screen.devicePixelRatio || 1)), Math.ceil(parent.height * (Screen.devicePixelRatio || 1)))
            onStatusChanged: {
                if (status === Image.Error) {
                    let defaultPath = "file://" + Caching.getCacheDir("wallpaper") + "/current_wallpaper.png";
                    if (source.toString() !== defaultPath) {
                        source = defaultPath;
                    }
                }
            }
        }

        Image {
            id: freezeWallpaperView
            anchors.fill: parent
            source: (screenRoot.currentFreezePath !== "" && screenRoot.root.freezeTimestamp !== "") ? ("file://" + screenRoot.currentFreezePath) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: false
            cache: false
            sourceSize: Qt.size(Math.ceil(parent.width * (Screen.devicePixelRatio || 1)), Math.ceil(parent.height * (Screen.devicePixelRatio || 1)))
            opacity: (status === Image.Ready && source.toString() !== "") ? 1.0 : 0.0

            onStatusChanged: {
                if (status === Image.Ready && screenRoot.isPlayingIntro && !screenRoot.introSequence.running) {
                    screenRoot.introStartDelayTimer.stop();
                    screenRoot.introSequence.start();
                } else if (status === Image.Error && screenRoot.root.freezeTimestamp !== "") {
                    let defaultFreeze = "file://" + Caching.getRunDir("screenshot") + "/lock_freeze_default_" + screenRoot.root.freezeTimestamp + ".png";
                    if (source.toString() !== defaultFreeze) {
                        source = defaultFreeze;
                    }
                }
            }
        }
    }

    Item {
        id: wallpaperContainer
        anchors.fill: parent
        visible: false

        Image {
            id: liveWallpaperView
            anchors.fill: parent
            source: screenRoot.wallpaperSource
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            sourceSize: Qt.size(Math.ceil(parent.width * (Screen.devicePixelRatio || 1)), Math.ceil(parent.height * (Screen.devicePixelRatio || 1)))

            Component.onCompleted: if (status === Image.Ready || String(source) === "") backdrop.wallpaperSettled = true

            onStatusChanged: {
                if (status === Image.Ready) {
                    backdrop.wallpaperSettled = true;
                } else if (status === Image.Error && String(source).endsWith("/current_wallpaper.png")) {
                    backdrop.wallpaperSettled = true;
                }
                if (status === Image.Error) {
                    let defaultPath = "file://" + Caching.getCacheDir("wallpaper") + "/current_wallpaper.png";
                    if (source.toString() !== defaultPath) {
                        source = defaultPath;
                    }
                }
            }
        }

        Loader {
            id: videoLockLoader
            anchors.fill: parent
            active: screenRoot.backgroundIsVideo && screenRoot.backgroundPath !== ""
            source: active ? Qt.resolvedUrl("VideoLock.qml") : ""
        }

        Binding {
            target: videoLockLoader.item
            property: "wallpaperPath"
            value: screenRoot.backgroundPath
            when: videoLockLoader.item !== null
        }

        Image {
            id: liveFreezeView
            anchors.fill: parent
            source: (screenRoot.currentFreezePath !== "" && screenRoot.root.freezeTimestamp !== "") ? ("file://" + screenRoot.currentFreezePath) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: false
            cache: false
            sourceSize: Qt.size(Math.ceil(parent.width * (Screen.devicePixelRatio || 1)), Math.ceil(parent.height * (Screen.devicePixelRatio || 1)))
            opacity: (screenRoot.inputActive && backdrop.showFrozenDesktop && status === Image.Ready && source.toString() !== "") ? 1.0 : 0.0

            Behavior on opacity {
                enabled: !screenRoot.isUnlocking
                NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
            }

            onStatusChanged: {
                if (status === Image.Error && screenRoot.root.freezeTimestamp !== "") {
                    let defaultFreeze = "file://" + Caching.getRunDir("screenshot") + "/lock_freeze_default_" + screenRoot.root.freezeTimestamp + ".png";
                    if (source.toString() !== defaultFreeze) {
                        source = defaultFreeze;
                    }
                }
            }
        }
    }

    // lock-video: keep the scene repainting while the background is a video
    Rectangle {
        width: 1
        height: 1
        opacity: 0.01
        z: 100
        visible: screenRoot.backgroundIsVideo
        NumberAnimation on x {
            from: 0
            to: 1
            duration: 1000
            loops: Animation.Infinite
            running: screenRoot.backgroundIsVideo
        }
    }

    MultiEffect {
        id: blurEffect
        source: wallpaperContainer
        anchors.fill: parent
        z: 1
        autoPaddingEnabled: false
        blurEnabled: backdrop.blurStrength > 0
        blurMax: screenRoot.s(64)
        saturation: 0.25
        contrast: 0.06
        brightness: 0.02
        blur: Math.min(1.0, backdrop.blurAmount)
        blurMultiplier: Math.max(0, backdrop.blurAmount - 1.0)
        opacity: backdrop.wallpaperReveal
        visible: opacity > 0.01
    }

    Rectangle {
        id: dimmer
        anchors.fill: parent
        z: 2
        color: ThemeBackend.crust
        opacity: (screenRoot.inputActive ? 0.14 : 0.38) * backdrop.wallpaperReveal
        Behavior on opacity {
            enabled: !screenRoot.isPlayingIntro && !screenRoot.isUnlocking
            NumberAnimation { duration: 600; easing.type: Easing.OutCubic }
        }
    }

    Item {
        id: introCanvases
        parent: screenRoot.introLayer
        anchors.fill: parent
        visible: screenRoot.isPlayingIntro

        ShaderEffect {
            id: wipeCanvas
            anchors.fill: parent
            z: 10

            visible: screenRoot.isPlayingIntro && screenRoot.introAnimation === "wave"

            property vector2d itemSize: Qt.vector2d(width, height)
            property real reveal: screenRoot.panelReveal
            property real s28: screenRoot.s(28)
            property color color0: ThemeBackend.crust
            property color color1: ThemeBackend.surface1
            property color color2: ThemeBackend.sapphire
            property color color3: ThemeBackend.blue
            property color color4: ThemeBackend.mauve
            property var source: ShaderEffectSource {
                sourceItem: freezeBackdropLayer
                hideSource: false
                live: true
            }

            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/curtain_wipe.frag.qsb"
        }

        ShaderEffect {
            id: blizzardCanvas
            anchors.fill: parent
            z: 10

            visible: screenRoot.isPlayingIntro && screenRoot.introAnimation === "christmas"

            property vector2d itemSize: Qt.vector2d(width, height)
            property real reveal: screenRoot.panelReveal
            property real time: screenRoot.panelReveal * screenRoot.introDuration / 1000
            property color snowColor: Festive.snow
            property color shadeColor: Festive.snowShade
            property color frostColor: Qt.lighter(Festive.blue, 1.35)
            property color red: Festive.red
            property color green: Festive.green
            property color gold: Festive.gold
            property var source: ShaderEffectSource {
                sourceItem: freezeBackdropLayer
                hideSource: false
                live: true
            }

            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/lock_blizzard.frag.qsb"
        }

        ShaderEffect {
            id: shatterCanvas
            anchors.fill: parent
            z: 10

            visible: screenRoot.isPlayingIntro && screenRoot.introAnimation === "shatter"
            onVisibleChanged: if (visible) seed = Math.random()

            property vector2d itemSize: Qt.vector2d(width, height)
            property real reveal: screenRoot.panelReveal
            property real seed: Math.random()
            property color rimColor: ThemeBackend.text
            property color crackColor: ThemeBackend.sapphire
            property color shadowColor: ThemeBackend.crust
            property var source: ShaderEffectSource {
                sourceItem: freezeBackdropLayer
                hideSource: false
                live: true
            }

            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/lock_shatter.frag.qsb"
        }

        ShaderEffect {
            id: curlCanvas
            anchors.fill: parent
            z: 10

            visible: screenRoot.isPlayingIntro && screenRoot.introAnimation === "curl"
            onVisibleChanged: if (visible) seed = Math.random()

            property vector2d itemSize: Qt.vector2d(width, height)
            property real reveal: screenRoot.panelReveal
            property real seed: Math.random()
            property color backColor: ThemeBackend.surface0
            property color shadowColor: ThemeBackend.crust
            property color highlightColor: ThemeBackend.text
            property var source: ShaderEffectSource {
                sourceItem: freezeBackdropLayer
                hideSource: false
                live: true
            }

            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/lock_curl.frag.qsb"
        }

        ShaderEffect {
            id: burnCanvas
            anchors.fill: parent
            z: 10

            visible: screenRoot.isPlayingIntro && screenRoot.introAnimation === "burn"
            onVisibleChanged: if (visible) seed = Math.random()

            property vector2d itemSize: Qt.vector2d(width, height)
            property real reveal: screenRoot.panelReveal
            property real time: screenRoot.panelReveal * screenRoot.introDuration / 1000
            property real seed: Math.random()
            property color peachColor: ThemeBackend.peach
            property color redColor: ThemeBackend.red
            property color yellowColor: ThemeBackend.yellow
            property color crustColor: ThemeBackend.crust
            property var source: ShaderEffectSource {
                sourceItem: freezeBackdropLayer
                hideSource: false
                live: true
            }

            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/lock_burn.frag.qsb"
        }

        ShaderEffect {
            id: dropCanvas
            anchors.fill: parent
            z: 10

            visible: screenRoot.isPlayingIntro && screenRoot.introAnimation === "drop"
            onVisibleChanged: if (visible) seed = Math.random()

            property vector2d itemSize: Qt.vector2d(width, height)
            property real reveal: screenRoot.panelReveal
            property real time: screenRoot.panelReveal * screenRoot.introDuration / 1000
            property real seed: Math.random()
            property color rimColor: ThemeBackend.text
            property color tintColor: ThemeBackend.sapphire
            property color shadowColor: ThemeBackend.crust
            property var source: ShaderEffectSource {
                sourceItem: freezeBackdropLayer
                hideSource: false
                live: true
            }

            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/lock_drop.frag.qsb"
        }

        ShaderEffect {
            id: flipCanvas
            anchors.fill: parent
            z: 10

            visible: screenRoot.isPlayingIntro && screenRoot.introAnimation === "flip"
            onVisibleChanged: if (visible) seed = Math.random()

            property vector2d itemSize: Qt.vector2d(width, height)
            property real reveal: screenRoot.panelReveal
            property real seed: Math.random()
            property color rimColor: ThemeBackend.text
            property color accentColor: ThemeBackend.sapphire
            property color shadowColor: ThemeBackend.crust
            property var source: ShaderEffectSource {
                sourceItem: freezeBackdropLayer
                hideSource: false
                live: true
            }

            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/lock_flip.frag.qsb"
        }

        ShaderEffect {
            id: glitchCanvas
            anchors.fill: parent
            z: 10

            visible: screenRoot.isPlayingIntro && screenRoot.introAnimation === "glitch"
            onVisibleChanged: if (visible) seed = Math.random()

            property vector2d itemSize: Qt.vector2d(width, height)
            property real reveal: screenRoot.panelReveal
            property real time: screenRoot.panelReveal * screenRoot.introDuration / 1000
            property real seed: Math.random()
            property color mauveColor: ThemeBackend.mauve
            property color tealColor: ThemeBackend.teal
            property color textColor: ThemeBackend.text
            property color crustColor: ThemeBackend.crust
            property var source: ShaderEffectSource {
                sourceItem: freezeBackdropLayer
                hideSource: false
                live: true
            }

            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/lock_glitch.frag.qsb"
        }
    }
}
