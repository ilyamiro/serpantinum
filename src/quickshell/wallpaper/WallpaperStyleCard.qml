pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtMultimedia
import "../"
import "../reusables"

Item {
    id: card
    required property var host
    property int itemIndex: -1
    property string fileName: ""
    property string fileUrl: ""
    property string posterUrl: ""
    property bool isVideo: false
    property string bucket: ""
    property bool selected: false
    property bool decorSelected: false
    property bool pooled: false
    property bool showSelectionRing: true
    property bool controlsAlwaysVisible: false
    property real cornerRadius: ThemeBackend.borderRadius
    property real decodeWidth: width
    property real decodeHeight: height
    property real restDim: 0.0
    property bool animateDim: false
    property Item sharedMask: null

    readonly property bool hovered: cardBodyLoader.item ? cardBodyLoader.item.hovered : false
    readonly property bool imageReady: cardBodyLoader.item ? cardBodyLoader.item.imageReady : false
    readonly property bool isRemoving: host.removingFavoriteKey !== "" && host.getCleanBaseName(fileName) === host.removingFavoriteKey
    readonly property bool previewActive: isPlayingVideo && host.previewPlaying
    property bool isFailed: false
    property bool isPlayingVideo: false

    function poolReset() {
        card.pooled = true;
        card.stopPreview();
    }

    function reuseReset() {
        card.pooled = false;
        card.isPlayingVideo = false;
        card.isFailed = false;
    }

    function stopPreview() {
        let vo = cardBodyLoader.item ? cardBodyLoader.item.previewOutput : null;
        if (card.isPlayingVideo || (host.globalPreviewPlayer && vo && host.globalPreviewPlayer.videoOutput === vo)) {
            host.resetPreviewPlayer();
        }
        card.isPlayingVideo = false;
    }

    function toggleVideoPlay() {
        if (card.isPlayingVideo) {
            card.stopPreview();
            return;
        }
        host.resetPreviewPlayer();
        let player = host.ensurePreviewPlayer();
        card.isPlayingVideo = true;
        player.videoOutput = cardBodyLoader.item ? cardBodyLoader.item.previewOutput : null;
        player.source = card.fileUrl !== "" ? card.fileUrl : Caching.fileUrl(host.srcDir + "/" + host.getOriginalFileName(card.fileName));
        player.play();
    }

    onSelectedChanged: if (!selected) card.stopPreview()
    Component.onDestruction: card.stopPreview()

    visible: !isFailed
    opacity: isRemoving ? 0.0 : 1.0
    scale: isRemoving ? 0.85 : 1.0
    Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.InOutQuad } }
    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.InOutQuad } }

    Loader {
        id: cardBodyLoader
        anchors.fill: parent
        active: !card.pooled
        sourceComponent: Component {
            Item {
                id: bodyRoot
                anchors.fill: parent
                readonly property bool hovered: cardMouse.containsMouse
                readonly property bool imageReady: cardImage.status === Image.Ready && cardImage.source.toString() !== ""
                readonly property var previewOutput: previewLoader.item
                readonly property bool contentLayerActive: card.visible && width > 0 && height > 0 && (cardImage.opacity > 0.001 || card.isPlayingVideo)
                readonly property Item activeMask: card.sharedMask ? card.sharedMask : localMaskLoader.item

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: Math.max(0, card.cornerRadius - 1)
                    color: ThemeBackend.surface0
                }

                Loader {
                    id: localMaskLoader
                    anchors.fill: parent
                    active: card.sharedMask === null && bodyRoot.contentLayerActive
                    sourceComponent: Component {
                        Item {
                            anchors.fill: parent
                            Rectangle { anchors.fill: parent; anchors.margins: 1; radius: card.cornerRadius }
                            visible: false
                            layer.enabled: true
                            layer.smooth: true
                        }
                    }
                }

                Item {
                    anchors.fill: parent
                    layer.enabled: bodyRoot.contentLayerActive && bodyRoot.activeMask !== null
                    layer.smooth: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1.0
                        maskSource: bodyRoot.activeMask
                    }

                    Image {
                        id: cardImage
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        source: card.isVideo ? card.posterUrl : card.fileUrl
                        asynchronous: true
                        cache: false
                        sourceSize.width: Math.max(1, Math.round(card.decodeWidth))
                        sourceSize.height: Math.max(1, Math.round(card.decodeHeight))
                        opacity: bodyRoot.imageReady ? 1.0 : 0.0
                        Behavior on opacity { enabled: !card.pooled; NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                        property int retryCount: 0
                        onStatusChanged: {
                            if (status === Image.Error) {
                                if (retryCount < 2) {
                                    retryCount++;
                                    retryTimer.restart();
                                } else if (!card.isFailed) {
                                    card.isFailed = true;
                                    card.host.removeFailedWallpaper(card.fileName);
                                }
                            } else if (status === Image.Ready) {
                                retryCount = 0;
                            }
                        }

                        Timer {
                            id: retryTimer
                            interval: 300
                            onTriggered: {
                                if (cardImage.status === Image.Error) {
                                    let src = cardImage.source;
                                    cardImage.source = "";
                                    cardImage.source = src;
                                }
                            }
                        }
                    }

                    Loader {
                        id: previewLoader
                        anchors.fill: parent
                        active: card.isPlayingVideo
                        visible: card.previewActive
                        sourceComponent: Component {
                            VideoOutput {
                                fillMode: VideoOutput.PreserveAspectCrop
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: card.cornerRadius
                    color: "#000000"
                    opacity: (card.selected || bodyRoot.hovered) ? 0.0 : card.restDim
                    visible: opacity > 0.001
                    Behavior on opacity { enabled: card.animateDim; NumberAnimation { duration: 200 } }
                }

                Loader {
                    anchors.fill: parent
                    active: card.showSelectionRing
                    sourceComponent: Component {
                        Rectangle {
                            anchors.fill: parent
                            radius: card.cornerRadius
                            color: "transparent"
                            border.width: card.host.s(3)
                            border.color: Qt.alpha(ThemeBackend.text, 0.9)
                            opacity: card.selected && !christmasLoader.active ? 1.0 : 0.0
                            visible: opacity > 0.001
                            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        }
                    }
                }

                MouseArea {
                    id: cardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    enabled: !card.host.isScrollingBlocked && !card.host.isApplying && !card.isFailed
                    onClicked: card.host.selectAndApply(card.itemIndex, card.fileName, card.isVideo)
                }

                Loader {
                    id: christmasLoader
                    anchors.fill: parent
                    active: Festive.decorations && card.decorSelected
                    opacity: status === Loader.Ready ? 1.0 : 0.0
                    Behavior on opacity { enabled: !card.pooled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    sourceComponent: Component {
                        WallpaperCardChristmasDecor {
                            host: card.host
                            cardRadius: card.cornerRadius
                            skewFactor: 0
                            restWidth: card.width
                            restHeight: card.height
                            running: card.host.christmasRunning && card.decorSelected
                        }
                    }
                }

                Loader {
                    id: videoControlsLoader
                    anchors.fill: parent
                    active: card.isVideo && (card.selected || bodyRoot.hovered || card.controlsAlwaysVisible)
                    sourceComponent: Component {
                        Item {
                            anchors.fill: parent

                            Loader {
                                id: videoGlowLoader
                                active: Festive.decorations
                                visible: videoButton.visible
                                opacity: videoButton.opacity
                                readonly property real cu: Math.max(0.5, videoButton.height / 44)
                                anchors.centerIn: videoButton
                                width: videoButton.width + 42 * cu
                                height: videoButton.height + 42 * cu
                                sourceComponent: Component {
                                    WallpaperControlGlow {
                                        anchors.fill: parent
                                        targetWidth: videoButton.width
                                        targetHeight: videoButton.height
                                        padX: 42 * videoGlowLoader.cu
                                        padY: 42 * videoGlowLoader.cu
                                        tintColor: card.previewActive ? Festive.gold : Festive.red
                                        active: card.previewActive
                                        running: card.host.christmasRunning && card.selected
                                        peakAlpha: 0.42
                                        midAlpha: 0.18
                                    }
                                }
                            }

                            IconButton {
                                id: videoButton
                                glassShadow: 0
                                anchors.centerIn: parent
                                size: Math.round(Math.max(card.host.s(34), Math.min(card.host.s(50), card.height * 0.22)))
                                cornerRadius: card.host.s(16)
                                iconFontSize: Math.round(size * 0.4)
                                buttonIcon: card.previewActive ? "󰏤" : "󰐊"
                                accentColor: Festive.decorations
                                    ? (card.previewActive
                                        ? Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.72)
                                        : Qt.rgba(Qt.darker(Festive.red, 1.45).r, Qt.darker(Festive.red, 1.45).g, Qt.darker(Festive.red, 1.45).b, 0.76))
                                    : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65)
                                textColor: Festive.decorations ? Festive.cream : ThemeBackend.text
                                opacity: card.previewActive ? (isHoveredOrHighlighted ? 0.9 : 0.18) : 0.88
                                Behavior on opacity { NumberAnimation { duration: 250 } }
                                enabled: !card.host.isApplying
                                onClicked: card.toggleVideoPlay()
                            }

                            Loader {
                                active: Festive.decorations
                                visible: videoButton.visible
                                opacity: videoButton.opacity
                                anchors.fill: videoButton
                                sourceComponent: Component {
                                    WallpaperButtonChristmasDecor {
                                        anchors.fill: parent
                                        cornerRadius: videoButton.cornerRadius
                                    }
                                }
                            }
                        }
                    }
                }

                Loader {
                    id: favoriteButtonLoader
                    active: card.host.currentFilter !== "Search" && card.selected
                    x: card.host.s(10)
                    y: card.host.s(10)
                    width: card.host.s(30)
                    height: card.host.s(30)
                    sourceComponent: Component {
                        Item {
                            id: favoriteButton
                            readonly property bool isFavorite: card.host.favoriteKeys[card.host.getCleanBaseName(card.fileName)] === true
                            anchors.fill: parent
                            scale: favoriteMouse.pressed ? 0.9 : (favoriteMouse.containsMouse ? 1.15 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }

                            Loader {
                                active: Festive.decorations && favoriteButton.isFavorite
                                anchors.centerIn: parent
                                width: favoriteButton.width + 18 * Math.max(0.5, favoriteButton.height / 30)
                                height: width
                                sourceComponent: Component {
                                    WallpaperControlGlow {
                                        anchors.fill: parent
                                        targetWidth: favoriteButton.width
                                        targetHeight: favoriteButton.height
                                        padX: 18 * Math.max(0.5, favoriteButton.height / 30)
                                        padY: 18 * Math.max(0.5, favoriteButton.height / 30)
                                        tintColor: Festive.gold
                                        active: true
                                        running: card.host.christmasRunning && favoriteButton.visible
                                        peakAlpha: 0.45
                                        midAlpha: 0.18
                                    }
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: favoriteButton.isFavorite ? "󰓎" : "󰓒"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: card.host.s(20)
                                color: favoriteButton.isFavorite ? (Festive.decorations ? Festive.gold : ThemeBackend.primary) : ThemeBackend.text
                                style: Text.Outline
                                styleColor: Qt.rgba(0, 0, 0, 0.45)
                            }

                            MouseArea {
                                id: favoriteMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !card.host.isApplying
                                cursorShape: Qt.PointingHandCursor
                                onClicked: card.host.toggleFavorite(card.fileName)
                            }
                        }
                    }
                }

                Loader {
                    active: favoriteButtonLoader.active
                    x: card.host.s(44)
                    y: card.host.s(10)
                    sourceComponent: Component {
                        WallpaperItemButtons {
                            host: card.host
                            fileName: card.fileName
                            isVideo: card.isVideo
                        }
                    }
                }

                Loader {
                    id: resolutionBadgeLoader
                    active: card.selected && card.host.currentFilter === "Search" && card.host.hasSearched && card.bucket === "Search"
                    x: card.host.s(10)
                    y: card.host.s(10)
                    sourceComponent: Component {
                        Rectangle {
                            id: resolutionBadge
                            readonly property var itemMeta: {
                                let _v = card.host.searchMetaVersion;
                                return card.host.searchMetaLookup[card.fileName] || null;
                            }
                            readonly property string resolutionText: (itemMeta && itemMeta.width > 0 && itemMeta.height > 0) ? (itemMeta.width + "×" + itemMeta.height) : ""
                            visible: resolutionText !== ""
                            width: resolutionText.length > 0 ? badgeText.implicitWidth + card.host.s(14) : 0
                            height: card.host.s(24)
                            radius: card.host.s(8)
                            color: Qt.rgba(ThemeBackend.base.r, ThemeBackend.base.g, ThemeBackend.base.b, 0.72)

                            Text {
                                id: badgeText
                                anchors.centerIn: parent
                                text: resolutionBadge.resolutionText
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: card.host.s(10)
                                font.bold: true
                                color: ThemeBackend.text
                            }
                        }
                    }
                }
            }
        }
    }
}
