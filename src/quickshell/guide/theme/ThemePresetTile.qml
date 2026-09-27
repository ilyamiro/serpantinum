import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../"
import "../../reusables"

Rectangle {
    id: delegateContainer
    required property var tab
    required property var modelData
    required property int itemIndex
    readonly property var rootObj: tab.rootObj

    radius: ThemeBackend.borderRadius
    color: delegateContainer.isHovered || delegateContainer.isSelected ? Qt.tint(delegateContainer.mantleC, Qt.alpha(delegateContainer.tab.getCardText(delegateContainer.modelData), 0.07)) : delegateContainer.mantleC
    border.width: delegateContainer.isSelected ? rootObj.s(2) : 0
    border.color: delegateContainer.accentC
    Behavior on color { ColorAnimation { duration: 150 } }

    opacity: 0.0
    scale: (presetMouse.pressed ? 0.96 : (delegateContainer.isHovered ? 1.03 : 1.0)) * popScale

    property bool isSelected: delegateContainer.tab.currentPreset === modelData.name
    property real flashOpacity: 0.0
    property real popScale: 1.0

    readonly property bool onWallpaper: modelData.isMatugen === true && delegateContainer.tab.currentWallpaperPath !== ""

    property color baseC: delegateContainer.onWallpaper ? "#0c0a09" : delegateContainer.tab.getCardBase(modelData)
    property color textC: delegateContainer.onWallpaper ? "#ffffff" : delegateContainer.tab.getCardText(modelData)
    property color surfaceC: delegateContainer.onWallpaper ? Qt.alpha(delegateContainer.tab.getCardSurface(modelData), 0.35) : delegateContainer.tab.getCardSurface(modelData)
    property color mantleC: delegateContainer.tab.getCardColor(modelData, "mantle")
    property color accentC: delegateContainer.tab.getCardColor(modelData, "mauve")
    property color subtextC: delegateContainer.onWallpaper ? Qt.alpha("#ffffff", 0.6) : delegateContainer.tab.getCardColor(modelData, "subtext0")
    readonly property var dots: delegateContainer.tab.getCardDots(delegateContainer.modelData)
    readonly property real previewRadius: Math.max(0, ThemeBackend.borderRadius - rootObj.s(4))

    HoverHandler {
        id: delegateHover
    }

    property bool isHovered: delegateHover.hovered

    Component.onCompleted: opacity = 1.0

    Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

    Rectangle {
        id: preview
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: rootObj.s(5)
        height: parent.height - rootObj.s(26)
        radius: delegateContainer.previewRadius
        color: delegateContainer.baseC

        Loader {
            anchors.fill: parent
            active: delegateContainer.onWallpaper
            sourceComponent: Item {
                anchors.fill: parent

                Rectangle {
                    id: matugenMask
                    anchors.fill: parent
                    radius: delegateContainer.previewRadius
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
                        source: delegateContainer.tab.isWallpaperVideo ? ("file://" + Caching.getCacheDir("wallpaper") + "/current_wallpaper.png?rev=" + delegateContainer.tab.wallpaperRevision) : ("file://" + delegateContainer.tab.currentWallpaperPath + (delegateContainer.tab.wallpaperRevision > 0 ? ("?rev=" + delegateContainer.tab.wallpaperRevision) : ""))
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        mipmap: true
                        cache: true
                        sourceSize: Qt.size(Math.round(rootObj.s(360)), Math.round(rootObj.s(120)))
                        onStatusChanged: {
                            if (status === Image.Error) {
                                let snap = "file://" + Caching.getCacheDir("wallpaper") + "/current_wallpaper.png?rev=" + delegateContainer.tab.wallpaperRevision;
                                if (source.toString() !== snap) {
                                    source = snap;
                                }
                            }
                        }
                    }

                    MultiEffect {
                        anchors.fill: parent
                        source: matugenWall
                        blurEnabled: true
                        blurMax: 12
                        blur: 0.5
                        colorizationColor: delegateContainer.baseC
                        colorization: 0.35
                        opacity: 0.85
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: delegateContainer.previewRadius
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.35; color: "transparent" }
                            GradientStop { position: 1.0; color: Qt.alpha(delegateContainer.baseC, 0.55) }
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

        Rectangle {
            id: miniWindow
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.margins: rootObj.s(5)
            width: Math.round(parent.width * 0.6)
            radius: Math.min(delegateContainer.previewRadius, rootObj.s(5))
            color: delegateContainer.surfaceC

            Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: rootObj.s(7)
                anchors.rightMargin: rootObj.s(7)
                spacing: rootObj.s(5)

                Row {
                    spacing: rootObj.s(4)

                    Rectangle {
                        width: miniWindow.width * 0.22
                        height: rootObj.s(6)
                        radius: height / 2
                        color: delegateContainer.accentC
                    }

                    Rectangle {
                        width: miniWindow.width * 0.46
                        height: rootObj.s(6)
                        radius: height / 2
                        color: delegateContainer.textC
                    }
                }

                Rectangle {
                    width: miniWindow.width * 0.55
                    height: rootObj.s(6)
                    radius: height / 2
                    color: delegateContainer.subtextC
                }
            }
        }

        Grid {
            anchors.right: parent.right
            anchors.rightMargin: rootObj.s(7)
            anchors.verticalCenter: parent.verticalCenter
            columns: 3
            spacing: rootObj.s(4)

            Repeater {
                model: delegateContainer.dots
                Rectangle {
                    width: rootObj.s(12)
                    height: rootObj.s(12)
                    radius: width / 2
                    color: modelData
                    border.width: 1
                    border.color: Qt.alpha(delegateContainer.textC, 0.18)
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: ThemeBackend.borderRadius
        color: "#ffffff"
        opacity: delegateContainer.flashOpacity
        PropertyAnimation on opacity { id: btnFlashAnim; to: 0; duration: 400; easing.type: Easing.OutExpo }
    }

    Rectangle {
        anchors.fill: parent
        radius: ThemeBackend.borderRadius
        color: "transparent"
    }

    SequentialAnimation {
        id: btnPopAnim
        NumberAnimation { target: delegateContainer; property: "popScale"; to: 1.04; duration: 100; easing.type: Easing.OutQuad }
        NumberAnimation { target: delegateContainer; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
    }

    MouseArea {
        id: presetMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            btnPopAnim.start();
            delegateContainer.flashOpacity = 0.15;
            btnFlashAnim.start();
            if (typeof Sounds !== "undefined") {
                Sounds.playSfx("reusables/clickbutton/click.wav");
            }
            delegateContainer.tab.applyPreset(delegateContainer.modelData);
        }
    }

    Text {
        id: nameLabel
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        anchors.bottomMargin: rootObj.s(4)
        horizontalAlignment: Text.AlignHCenter
        text: modelData.name
        font.family: ThemeBackend.fontFamily
        font.pixelSize: rootObj.s(11)
        font.weight: delegateContainer.isSelected ? Font.Bold : Font.Medium
        color: delegateContainer.mantleC.hslLightness < 0.5 ? Qt.tint(delegateContainer.tab.getCardText(delegateContainer.modelData), Qt.alpha("#ffffff", 0.6)) : delegateContainer.tab.getCardText(delegateContainer.modelData)
        elide: Text.ElideRight
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    Loader {
        active: modelData.isCustom === true
        visible: active
        anchors.top: preview.top
        anchors.right: preview.right
        anchors.margins: rootObj.s(4)
        sourceComponent: DeleteButton {
            size: rootObj.s(22)
            cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(6))
            iconFontSize: rootObj.s(11)
            onClicked: {
                delegateContainer.tab.deleteCustomTheme(delegateContainer.modelData.name);
            }
        }
    }
}
