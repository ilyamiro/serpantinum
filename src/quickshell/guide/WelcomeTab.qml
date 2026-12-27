import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import "../"
import "../reusables"

GuideTab {
    id: welcomeTabRoot

    revealed: true

    function activateTab() {
        revealed = true;
        logoFillLevel = 0.0;
        logoFillAnim.restart();
    }

    onVisibleChanged: {
        if (visible) activateTab();
    }

    Component.onCompleted: {
        if (visible) activateTab();
    }

    property real titleWavePhase: 0.0
    NumberAnimation on titleWavePhase {
        running: welcomeTabRoot.visible
        loops: Animation.Infinite
        from: 0
        to: Math.PI * 2
        duration: 7000
    }

    Connections {
        target: rootObj
        function onActivationCounterChanged() {
            if (welcomeTabRoot.visible) {
                activateTab();
            }
        }
        function onVisibleChanged() {
            if (rootObj && rootObj.visible && welcomeTabRoot.visible) {
                activateTab();
            }
        }
    }

    property real logoFillLevel: 1.15

    NumberAnimation {
        id: logoFillAnim
        target: welcomeTabRoot
        property: "logoFillLevel"
        from: 0.0
        to: 1.15
        duration: 6500
        easing.type: Easing.OutCubic
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: rootObj.s(25)

        Item {
            id: logoContainer
            Layout.alignment: Qt.AlignHCenter
            width: rootObj.s(240)
            height: rootObj.s(240)

            Item {
                id: paddedMaskSource
                anchors.fill: parent
                visible: false
                layer.enabled: welcomeTabRoot.visible
                layer.smooth: true

                Image {
                    anchors.centerIn: parent
                    width: rootObj.s(210)
                    height: rootObj.s(210)
                    source: "file://" + (Caching.serpantinumDir ? Caching.serpantinumDir : (rootObj && rootObj.appPaths ? rootObj.appPaths.serpantinumDir : "")) + "/assets/logo.svg"
                    sourceSize: Qt.size(width, height)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    antialiasing: true
                }
            }

            Item {
                id: logoColorBlock
                anchors.fill: parent
                visible: false
                layer.enabled: welcomeTabRoot.visible
                layer.smooth: true

                Rectangle { anchors.fill: parent; color: ThemeBackend.text }

                ShaderEffect {
                    id: logoWaveCanvas
                    anchors.fill: parent

                    property real wavePhase: 0.0
                    NumberAnimation on wavePhase {
                        running: welcomeTabRoot.visible && welcomeTabRoot.logoFillLevel < 1.14
                        loops: Animation.Infinite
                        from: 0; to: Math.PI * 2; duration: 4500
                    }

                    property vector2d itemSize: Qt.vector2d(width, height)
                    property real fillLevel: welcomeTabRoot.logoFillLevel
                    property color baseColor: ThemeBackend.mauve
                    property vector4d params: Qt.vector4d(rootObj.s(12), 0.0, 0.0, 0.0)

                    fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/fluid/logo_water_wave.frag.qsb"
                }
            }

            MultiEffect {
                source: logoColorBlock
                anchors.fill: parent
                maskEnabled: true
                maskSource: paddedMaskSource
                autoPaddingEnabled: false
                shadowEnabled: true
                shadowColor: ThemeBackend.mauve
                shadowBlur: 1.0
                shadowOpacity: 0.45
                shadowVerticalOffset: 0
            }
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: rootObj.s(4)

            Row {
                Layout.alignment: Qt.AlignHCenter
                spacing: 0

                property string mainTitle: I18n.t("guide.about.title")
                property string verText: " v" + (Updater.localVersion !== "..." ? Updater.localVersion : (rootObj.dotsVersion !== "Loading..." && rootObj.dotsVersion !== I18n.t("guide.about.loading") ? rootObj.dotsVersion : "2.0.0"))
                property string fullText: mainTitle + verText

                Repeater {
                    model: Array.from(parent.fullText)
                    Text {
                        required property string modelData
                        required property int index

                        text: modelData === " " ? "\u00A0" : modelData
                        font.family: ThemeBackend.fontFamily
                        font.weight: index < 11 ? Font.Black : Font.Bold
                        font.pixelSize: index < 11 ? rootObj.s(32) : rootObj.s(14)
                        color: index < 11 ? ThemeBackend.text : ThemeBackend.subtext0

                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: index < 11 ? 0 : rootObj.s(4)

                        transform: Translate {
                            y: Math.sin(welcomeTabRoot.titleWavePhase - index * 0.35) * rootObj.s(2.5)
                        }
                    }
                }
            }

            Text {
                text: I18n.t("guide.welcome.by_author", { author: "ilyamiro" })
                font.family: ThemeBackend.fontFamily
                font.pixelSize: rootObj.s(14)
                color: ThemeBackend.subtext0
                Layout.alignment: Qt.AlignHCenter
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: rootObj.s(16)

            ClickButton {
                id: aboutBtn
                Layout.preferredWidth: rootObj.s(130)
                Layout.preferredHeight: rootObj.s(48)
                horizontalPadding: rootObj.s(12)
                cornerRadius: rootObj.s(12)
                buttonText: I18n.t("guide.welcome.about")
                textFontSize: rootObj.s(14)
                buttonIcon: ""
                iconFontSize: rootObj.s(16)
                accentColor: ThemeBackend.surface0
                textColor: ThemeBackend.text

                onTriggered: rootObj.gotoTab("About")
            }
        }
    }

    Rectangle {
        id: pluginsCard
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: rootObj.s(24)
        width: Math.min(parent.width - rootObj.s(48), pluginsRow.implicitWidth + rootObj.s(32))
        height: pluginsRow.implicitHeight + rootObj.s(24)
        radius: Math.min(ThemeBackend.borderRadius, height / 2)
        color: Qt.alpha(ThemeBackend.mauve, pluginsMouse.containsMouse ? 0.2 : 0.14)
        Behavior on color { ColorAnimation { duration: 160 } }

        MouseArea {
            id: pluginsMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                Sounds.playSfx("reusables/clickbutton/click.wav");
                rootObj.gotoTab("Plugins");
            }
        }

        RowLayout {
            id: pluginsRow
            anchors.fill: parent
            anchors.leftMargin: rootObj.s(16)
            anchors.rightMargin: rootObj.s(16)
            spacing: rootObj.s(12)
            layoutDirection: I18n.layoutDirection

            Item {
                Layout.preferredWidth: rootObj.s(40)
                Layout.preferredHeight: rootObj.s(40)

                LoaderIcon {
                    anchors.centerIn: parent
                    width: parent.width / 0.72
                    height: width
                    accentColor: ThemeBackend.mauve
                    running: welcomeTabRoot.visible
                    morphSpeed: 0.3
                }

                Text {
                    anchors.centerIn: parent
                    text: "󰏗"
                    color: ThemeBackend.crust
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: rootObj.s(18)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: rootObj.s(2)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: rootObj.s(8)
                    layoutDirection: I18n.layoutDirection

                    Rectangle {
                        implicitWidth: pluginsNewLabel.implicitWidth + rootObj.s(14)
                        implicitHeight: pluginsNewLabel.implicitHeight + rootObj.s(4)
                        radius: height / 2
                        color: Qt.alpha(ThemeBackend.mauve, 0.22)

                        Text {
                            id: pluginsNewLabel
                            anchors.centerIn: parent
                            text: I18n.t("guide.theme.community_banner.new", "New")
                            color: ThemeBackend.mauve
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: rootObj.s(10)
                            font.weight: Font.DemiBold
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: I18n.t("guide.welcome.plugins.title", "Try community plugins")
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(15)
                        font.bold: true
                        horizontalAlignment: I18n.textAlignment
                        elide: Text.ElideRight
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: I18n.t("guide.welcome.plugins.desc", "Add bar modules, widgets and more made by other people")
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(12)
                    horizontalAlignment: I18n.textAlignment
                    elide: Text.ElideRight
                }
            }

            Text {
                text: I18n.rtl ? "󰅁" : "󰅂"
                color: ThemeBackend.mauve
                font.family: ThemeBackend.iconFont
                font.pixelSize: rootObj.s(16)
            }
        }
    }
}
