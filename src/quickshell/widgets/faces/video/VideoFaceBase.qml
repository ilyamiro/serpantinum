import QtQuick
import QtQuick.Window
import QtQuick.Effects
import QtMultimedia
import "../../../reusables"
import "../../../"
import "../image"

Item {
    id: root
    anchors.fill: parent
    clip: root.shape === "rect"

    property bool previewMode: false
    property string shape: "rect"
    property string imagePath: ""
    property bool muted: true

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

    readonly property string videoSource: root.imagePath !== "" ? (root.imagePath.startsWith("file://") ? root.imagePath : "file://" + root.imagePath) : ""
    readonly property real cornerRadius: root.roundShape ? (width / 2) : (root.roundedShape ? (ThemeBackend.borderRadius !== undefined ? ThemeBackend.borderRadius : 12) : 0)
    readonly property bool effectiveMuted: root.muted || root.previewMode
    readonly property bool hasContentRect: videoOut.contentRect.width > 0 && videoOut.contentRect.height > 0
    readonly property real paintedX: root.hasContentRect ? Math.round(videoOut.contentRect.x) : 0
    readonly property real paintedY: root.hasContentRect ? Math.round(videoOut.contentRect.y) : 0
    readonly property real paintedW: root.hasContentRect ? Math.round(videoOut.contentRect.width) : root.width
    readonly property real paintedH: root.hasContentRect ? Math.round(videoOut.contentRect.height) : root.height

    property bool videoReady: false
    property bool _destroyed: false
    readonly property bool windowVisible: !root.Window.window || root.Window.window.visible

    function syncPlayback() {
        if (root._destroyed) return;
        if (root.visible && root.windowVisible && root.videoSource !== "") {
            if (root.previewMode && root.videoReady) {
                player.pause();
            } else {
                player.play();
            }
        } else {
            player.pause();
        }
    }

    Component.onDestruction: {
        _destroyed = true;
        player.stop();
        player.source = "";
    }

    onVisibleChanged: root.syncPlayback()
    onWindowVisibleChanged: root.syncPlayback()
    onVideoSourceChanged: {
        root.videoReady = false;
        if (root.videoSource === "") {
            player.stop();
        } else {
            root.syncPlayback();
        }
    }

    AudioOutput {
        id: audioOut
        muted: root.effectiveMuted
    }

    MediaPlayer {
        id: player
        source: root.videoSource
        videoOutput: videoOut
        audioOutput: root.effectiveMuted ? null : audioOut
        loops: root.previewMode ? 1 : MediaPlayer.Infinite

        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia) {
                root.syncPlayback();
            } else if (mediaStatus === MediaPlayer.InvalidMedia || mediaStatus === MediaPlayer.NoMedia) {
                root.videoReady = false;
            }
        }

        onPlaybackStateChanged: {
            if (playbackState === MediaPlayer.PlayingState) {
                root.videoReady = true;
                if (root.previewMode) {
                    Qt.callLater(() => {
                        if (!root._destroyed && root.previewMode) player.pause();
                    });
                }
            }
        }

        Component.onCompleted: root.syncPlayback()
    }

    Rectangle {
        anchors.fill: parent
        color: (root.imagePath === "" || !root.videoReady) ? ThemeBackend.surface0 : "transparent"
        radius: root.cornerRadius
        clip: root.shape === "rect"
        antialiasing: root.shape !== "rect"

        Item {
            id: maskContainer
            anchors.fill: parent
            visible: false
            layer.enabled: root.shape !== "rect" && root.visible && root.videoReady && root.imagePath !== "" && width > 0 && height > 0
            layer.smooth: true
            layer.mipmap: root.roundShape
            layer.samples: root.roundShape ? 4 : 0
            layer.textureSize: root.roundShape ? Qt.size(
                Math.max(1, Math.ceil(width * (Screen.devicePixelRatio ? Screen.devicePixelRatio : 1) * 2)),
                Math.max(1, Math.ceil(height * (Screen.devicePixelRatio ? Screen.devicePixelRatio : 1) * 2))
            ) : Qt.size(0, 0)

            Rectangle {
                x: root.roundedShape ? root.paintedX : 0
                y: root.roundedShape ? root.paintedY : 0
                width: root.roundedShape ? root.paintedW : parent.width
                height: root.roundedShape ? root.paintedH : parent.height
                radius: root.cornerRadius
                color: "white"
                antialiasing: true
            }
        }

        Item {
            id: videoStage
            anchors.fill: parent
            visible: root.imagePath !== "" && root.videoReady
            layer.enabled: maskContainer.layer.enabled
            layer.smooth: true
            layer.effect: MultiEffect {
                autoPaddingEnabled: false
                maskEnabled: true
                maskSource: maskContainer
            }

            VideoOutput {
                id: videoOut
                anchors.fill: parent
                fillMode: root.roundShape ? VideoOutput.PreserveAspectCrop : VideoOutput.PreserveAspectFit
            }
        }

        Item {
            anchors.fill: parent
            visible: root.imagePath === "" || !root.videoReady

            Text {
                anchors.centerIn: parent
                text: "󰕧"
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
            readonly property bool hasVid: root.imagePath !== "" && root.videoReady && root.hasContentRect
            readonly property bool usePainted: !root.roundShape && hasVid
            shape: root.shape
            cornerRadius: root.cornerRadius
            frameX: usePainted ? root.paintedX : 0
            frameY: usePainted ? root.paintedY : 0
            frameW: usePainted ? root.paintedW : root.width
            frameH: usePainted ? root.paintedH : root.height
            running: root.christmasRunning
        }
    }
}
