import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../"
import "../../reusables"

Rectangle {
    id: matugenCard
    required property var tab
    readonly property var rootObj: tab.rootObj
    readonly property var modelData: tab.matugenPreset

    readonly property bool isSelected: tab.useMatugen || tab.currentPreset === "Matugen"
    readonly property bool onWallpaper: tab.currentWallpaperPath !== ""

    property color baseC: onWallpaper ? "#0c0a09" : tab.getCardBase(modelData)
    property color textC: onWallpaper ? "#ffffff" : tab.getCardText(modelData)
    property color surfaceC: onWallpaper ? Qt.alpha(tab.getCardSurface(modelData), 0.38) : tab.getCardSurface(modelData)
    property color mantleC: tab.getCardColor(modelData, "mantle")
    property color accentC: tab.getCardColor(modelData, "mauve")
    property color subtextC: onWallpaper ? Qt.alpha("#ffffff", 0.72) : tab.getCardColor(modelData, "subtext0")
    readonly property var dots: tab.getCardDots(modelData)
    readonly property real previewRadius: Math.max(0, ThemeBackend.borderRadius - rootObj.s(4))

    property real flashOpacity: 0.0
    property real popScale: 1.0
    readonly property bool isHovered: cardHover.hovered

    Layout.fillWidth: true
    implicitHeight: rootObj.s(76)
    radius: ThemeBackend.borderRadius
    color: (isHovered || isSelected)
        ? Qt.tint(mantleC, Qt.alpha(tab.getCardText(modelData), 0.08))
        : mantleC
    border.width: isSelected ? rootObj.s(2) : 1
    border.color: isSelected ? accentC : Qt.alpha(ThemeBackend.surface2, 0.35)
    scale: (cardMouse.pressed ? 0.985 : (isHovered ? 1.01 : 1.0)) * popScale

    Behavior on color { ColorAnimation { duration: 150 } }
    Behavior on border.color { ColorAnimation { duration: 150 } }
    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

    HoverHandler {
        id: cardHover
    }

    Rectangle {
        id: preview
        anchors.fill: parent
        anchors.margins: rootObj.s(5)
        radius: matugenCard.previewRadius
        color: matugenCard.baseC
        clip: true

        Loader {
            anchors.fill: parent
            active: matugenCard.onWallpaper
            sourceComponent: Item {
                anchors.fill: parent

                Rectangle {
                    id: matugenMask
                    anchors.fill: parent
                    radius: matugenCard.previewRadius
                    color: "black"
                    visible: false
                    layer.enabled: true
                }

                Item {
                    id: matugenContent
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true

                    Image {
                        id: matugenWall
                        anchors.fill: parent
                        source: matugenCard.tab.isWallpaperVideo
                            ? ("file://" + Caching.getCacheDir("wallpaper") + "/current_wallpaper.png?rev=" + matugenCard.tab.wallpaperRevision)
                            : ("file://" + matugenCard.tab.currentWallpaperPath + (matugenCard.tab.wallpaperRevision > 0 ? ("?rev=" + matugenCard.tab.wallpaperRevision) : ""))
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        mipmap: true
                        cache: true
                        sourceSize: Qt.size(Math.round(rootObj.s(640)), Math.round(rootObj.s(140)))
                    }

                    MultiEffect {
                        anchors.fill: parent
                        source: matugenWall
                        blurEnabled: true
                        blurMax: 14
                        blur: 0.55
                        colorizationColor: matugenCard.baseC
                        colorization: 0.38
                        opacity: 0.88
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: matugenCard.previewRadius
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Qt.alpha(matugenCard.baseC, 0.55) }
                            GradientStop { position: 0.55; color: Qt.alpha(matugenCard.baseC, 0.25) }
                            GradientStop { position: 1.0; color: Qt.alpha(matugenCard.baseC, 0.55) }
                        }
                    }
                }

                MultiEffect {
                    anchors.fill: parent
                    source: matugenContent
                    maskEnabled: true
                    maskSource: matugenMask
                }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: rootObj.s(8)
            spacing: rootObj.s(12)
            layoutDirection: I18n.layoutDirection

            Rectangle {
                id: miniWindow
                Layout.preferredWidth: rootObj.s(88)
                Layout.fillHeight: true
                radius: Math.min(matugenCard.previewRadius, rootObj.s(6))
                color: matugenCard.surfaceC
                border.width: 1
                border.color: Qt.alpha(matugenCard.textC, 0.12)

                Column {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: rootObj.s(8)
                    anchors.rightMargin: rootObj.s(8)
                    spacing: rootObj.s(5)

                    Row {
                        spacing: rootObj.s(4)

                        Rectangle {
                            width: miniWindow.width * 0.22
                            height: rootObj.s(6)
                            radius: height / 2
                            color: matugenCard.accentC
                        }

                        Rectangle {
                            width: miniWindow.width * 0.44
                            height: rootObj.s(6)
                            radius: height / 2
                            color: matugenCard.textC
                        }
                    }

                    Rectangle {
                        width: miniWindow.width * 0.58
                        height: rootObj.s(6)
                        radius: height / 2
                        color: matugenCard.subtextC
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: rootObj.s(3)

                RowLayout {
                    spacing: rootObj.s(8)
                    layoutDirection: I18n.layoutDirection

                    Text {
                        text: "Matugen"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(14)
                        font.bold: true
                        color: matugenCard.textC
                    }

                    Rectangle {
                        implicitWidth: badgeText.implicitWidth + rootObj.s(12)
                        implicitHeight: badgeText.implicitHeight + rootObj.s(4)
                        radius: height / 2
                        color: matugenCard.isSelected
                            ? matugenCard.accentC
                            : Qt.alpha(matugenCard.textC, 0.14)
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Text {
                            id: badgeText
                            anchors.centerIn: parent
                            text: matugenCard.isSelected
                                ? (I18n.t("guide.theme.matugen.active", "Active") + " · " + (matugenCard.tab.currentMode === "light" ? I18n.t("guide.theme.mode.light", "Light") : I18n.t("guide.theme.mode.dark", "Dark")))
                                : I18n.t("guide.theme.matugen.dynamic", "Wallpaper")
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: rootObj.s(10)
                            font.weight: Font.DemiBold
                            color: matugenCard.isSelected ? ThemeBackend.crust : matugenCard.textC
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: I18n.t("guide.theme.matugen.desc", "Adaptive palette generated from your current wallpaper")
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(11)
                    color: matugenCard.subtextC
                    elide: Text.ElideRight
                    horizontalAlignment: I18n.textAlignment
                }
            }

            Row {
                Layout.alignment: Qt.AlignVCenter
                Layout.rightMargin: rootObj.s(4)
                spacing: rootObj.s(5)

                Repeater {
                    model: matugenCard.dots
                    Rectangle {
                        width: rootObj.s(14)
                        height: rootObj.s(14)
                        radius: width / 2
                        color: modelData
                        border.width: 1
                        border.color: Qt.alpha(matugenCard.textC, 0.25)
                    }
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: ThemeBackend.borderRadius
        color: "#ffffff"
        opacity: matugenCard.flashOpacity
        PropertyAnimation on opacity { id: flashAnim; to: 0; duration: 400; easing.type: Easing.OutExpo }
    }

    SequentialAnimation {
        id: popAnim
        NumberAnimation { target: matugenCard; property: "popScale"; to: 1.015; duration: 100; easing.type: Easing.OutQuad }
        NumberAnimation { target: matugenCard; property: "popScale"; to: 1.0; duration: 380; easing.type: Easing.OutQuint }
    }

    MouseArea {
        id: cardMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            popAnim.start();
            matugenCard.flashOpacity = 0.14;
            flashAnim.start();
            if (typeof Sounds !== "undefined") {
                Sounds.playSfx("reusables/clickbutton/click.wav");
            }
            matugenCard.tab.applyPreset(matugenCard.modelData);
        }
    }
}
