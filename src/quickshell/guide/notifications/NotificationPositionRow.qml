import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../"
import "../../reusables"
import "../../reusables/guide"

SettingsRow {
    id: row
    required property var tab
    readonly property var screenSelector: selectorBoxLoader.item ? selectorBoxLoader.item.screenSelector : null
    property alias posDropdown: posDropdown

    rootObj: row.tab.rootObj
    settingId: "notifications_position"
    searchKeywords: "notifications popup position corner edge top bottom left right placement"
    icon: "󰍹"
    title: I18n.t("guide.notifications.position.title", "Screen position")
    titleBold: true
    description: I18n.t("guide.notifications.position.desc", "Select a preset position or drag on screen")
    innerSpacing: (row.tab.selectorOpen || selectorWrapper.implicitHeight > 0) ? rootObj.s(12) : 0
    bottomSpacing: 0

    ClickButton {
        implicitHeight: rootObj.s(32)
        horizontalPadding: rootObj.s(12)
        buttonText: row.tab.selectorOpen ? I18n.t("guide.notifications.position.close_selector", "Close the selector") : I18n.t("guide.notifications.position.select_on_screen", "Select on screen...")
        buttonIcon: row.tab.selectorOpen ? "󰅖" : "󰍹"
        iconFontSize: rootObj.s(13)
        textFontSize: rootObj.s(11)
        accentColor: row.tab.selectorOpen ? ThemeBackend.mauve : ThemeBackend.surface0
        textColor: row.tab.selectorOpen ? ThemeBackend.crust : ThemeBackend.text
        cornerRadius: ThemeBackend.borderRadius
        onClicked: {
            row.tab.selectorOpen = !row.tab.selectorOpen;
        }
    }

    Rectangle {
        id: notifCustomPosBox
        Layout.alignment: Qt.AlignVCenter
        implicitHeight: rootObj.s(32)
        implicitWidth: row.tab.isCustomPos ? (notifCustomPosText.implicitWidth + rootObj.s(20)) : 0
        radius: ThemeBackend.borderRadius
        color: gf1.active ? "transparent" : ThemeBackend.surface0

        GlassFill {
            id: gf1
            anchors.fill: parent
            radius: parent.radius
            tintColor: ThemeBackend.surface0
            tintAmount: 0.25
        }
        clip: true
        opacity: row.tab.isCustomPos ? 1.0 : 0.0
        visible: opacity > 0.001

        Behavior on implicitWidth { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

        Text {
            id: notifCustomPosText
            anchors.centerIn: parent
            text: I18n.t("guide.position.custom", "Custom") + " (" + row.tab.horizontalPosition + "%, " + row.tab.verticalPosition + "%)"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: rootObj.s(11)
            font.bold: true
            color: "#ffffff"
        }
    }

    Dropdown {
        id: posDropdown
        Layout.alignment: Qt.AlignVCenter
        Layout.preferredWidth: rootObj.s(180)
        Layout.preferredHeight: rootObj.s(32)
        options: [
            I18n.t("guide.notifications.position.top_right", "Top right"),
            I18n.t("guide.notifications.position.top_center", "Top center"),
            I18n.t("guide.notifications.position.top_left", "Top left"),
            I18n.t("guide.notifications.position.bottom_right", "Bottom right"),
            I18n.t("guide.notifications.position.bottom_center", "Bottom center"),
            I18n.t("guide.notifications.position.bottom_left", "Bottom left")
        ]
        currentIndex: {
            if (row.tab.isCustomPos) return -1;
            if (row.tab.position === "top right") return 0;
            if (row.tab.position === "top center") return 1;
            if (row.tab.position === "top left") return 2;
            if (row.tab.position === "bottom right") return 3;
            if (row.tab.position === "bottom center") return 4;
            if (row.tab.position === "bottom left") return 5;
            return row.tab.getPresetIndex(row.tab.horizontalPosition, row.tab.verticalPosition);
        }
        accentColor: ThemeBackend.mauve
        baseColor: ThemeBackend.surface0
        hoverColor: ThemeBackend.surface1
        dropdownColor: ThemeBackend.surface0
        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
        textColor: ThemeBackend.text
        activeTextColor: ThemeBackend.crust
        cornerRadius: ThemeBackend.borderRadius
        fontPixelSize: rootObj.s(11)
        onValueChanged: function(index, value) {
            row.tab.setPosFromIndex(index);
        }
        onSelected: function(index, value) {
            row.tab.setPosFromIndex(index);
        }
    }

    Binding {
        target: posDropdown
        property: "currentIndex"
        value: {
            if (row.tab.isCustomPos) return -1;
            if (row.tab.position === "top right") return 0;
            if (row.tab.position === "top center") return 1;
            if (row.tab.position === "top left") return 2;
            if (row.tab.position === "bottom right") return 3;
            if (row.tab.position === "bottom center") return 4;
            if (row.tab.position === "bottom left") return 5;
            return row.tab.getPresetIndex(row.tab.horizontalPosition, row.tab.verticalPosition);
        }
    }

    bottomContent: [
        Item {
            id: selectorWrapper
            Layout.fillWidth: true
            property bool isOpen: row.tab.selectorOpen
            clip: true
            visible: implicitHeight > 0
            opacity: isOpen ? 1.0 : 0.0
            property real openProgress: isOpen ? 1 : 0
            implicitHeight: (selectorBoxLoader.item ? selectorBoxLoader.item.implicitHeight : 0) * openProgress

            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
            Behavior on openProgress { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

            Loader {
                id: selectorBoxLoader
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                active: selectorWrapper.isOpen || selectorWrapper.openProgress > 0.001
                sourceComponent: Rectangle {
                    id: selectorBox
                    property alias screenSelector: screenSelector
                    height: implicitHeight
                    implicitHeight: selectorInnerCol.implicitHeight + rootObj.s(24)
                    radius: Math.min(ThemeBackend.borderRadius, rootObj.s(24))
                    color: gf2.active ? "transparent" : Qt.alpha(ThemeBackend.surface1, 0.35)

                    GlassFill {
                        id: gf2
                        anchors.fill: parent
                        radius: parent.radius
                        tintColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                        tintAmount: 0.25
                    }

                    ColumnLayout {
                        id: selectorInnerCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: rootObj.s(12)
                        spacing: rootObj.s(10)

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: rootObj.s(6)

                            ClickButton {
                                enabled: false
                                Layout.preferredWidth: rootObj.s(140)
                                implicitHeight: rootObj.s(26)
                                cornerRadius: rootObj.s(6)
                                horizontalPadding: rootObj.s(6)
                                textFontSize: rootObj.s(11)
                                accentColor: ThemeBackend.surface1
                                textColor: "#ffffff"
                                buttonText: "X: " + row.tab.horizontalPosition + "%  Y: " + row.tab.verticalPosition + "%"
                            }

                            IconButton {
                                size: rootObj.s(26)
                                cornerRadius: rootObj.s(6)
                                buttonIcon: "󰕰"
                                iconFontSize: rootObj.s(13)
                                accentColor: row.tab.gridEnabled ? ThemeBackend.mauve : ThemeBackend.surface1
                                textColor: row.tab.gridEnabled ? ThemeBackend.crust : ThemeBackend.text
                                onClicked: {
                                    row.tab.gridEnabled = !row.tab.gridEnabled;
                                }
                            }

                            IconButton {
                                size: rootObj.s(26)
                                cornerRadius: rootObj.s(6)
                                buttonIcon: "󰑐"
                                iconFontSize: rootObj.s(13)
                                accentColor: ThemeBackend.surface1
                                textColor: ThemeBackend.text
                                onClicked: {
                                    row.tab.applyPosition(row.tab.presetRightH, row.tab.presetTopV, "top right");
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            RowLayout {
                                spacing: rootObj.s(8)
                                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter

                                Text {
                                    text: I18n.t("guide.common.show_bar", "Show bar")
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: rootObj.s(11)
                                    color: ThemeBackend.subtext0
                                }

                                Toggle {
                                    checked: row.tab.showBarBox
                                    accentColor: ThemeBackend.mauve
                                    baseColor: ThemeBackend.surface1
                                    handleColor: ThemeBackend.crust
                                    handleOffColor: ThemeBackend.text
                                    onToggled: function(c) {
                                        row.tab.showBarBox = c;
                                    }
                                }
                            }
                        }

                        ScreenPositionSelector {
                            id: screenSelector
                            Layout.fillWidth: true
                            horizontalPosition: row.tab.horizontalPosition
                            verticalPosition: row.tab.verticalPosition
                            gridEnabled: row.tab.gridEnabled
                            showBar: row.tab.showBarBox
                            marginV: rootObj.s(12)
                            marginH: rootObj.s(16)
                            dragWidth: rootObj.s(170)
                            dragHeight: rootObj.s(48)

                            onPositionChanged: (hPos, vPos) => {
                                let h = Math.round(hPos);
                                let v = Math.round(vPos);
                                let idx = row.tab.getPresetIndex(h, v);
                                let posStr = idx !== -1 ? row.tab.getPosStringFromIndex(idx) : "custom";
                                row.tab.applyPosition(h, v, posStr);
                            }

                            onDragFinished: {
                                let h = row.tab.horizontalPosition;
                                let v = row.tab.verticalPosition;
                                let idx = row.tab.getPresetIndex(h, v);
                                let posStr = idx !== -1 ? row.tab.getPosStringFromIndex(idx) : "custom";
                                row.tab.commitPosition(h, v, posStr);
                            }

                            Item {
                                id: miniCard
                                anchors.fill: parent

                                readonly property string style: row.tab.defaultStyle
                                readonly property bool isChristmas: style === "christmas"
                                readonly property bool isMaterial: style === "material"
                                readonly property real k: Math.max(0.1, (height - rootObj.s(12)) / 40)
                                function s(v) { return v * k; }

                                readonly property real cardRadius: isChristmas ? Math.max(rootObj.s(8), s(16)) : (isMaterial ? Math.max(rootObj.s(8), s(20)) : rootObj.s(8))
                                readonly property real contentTopPad: (height - s(40)) / 2
                                readonly property color accentColor: isChristmas ? Festive.green : (isMaterial ? ThemeBackend.mauve : ThemeBackend.blue)
                                readonly property bool decorActive: visible && row.tab.visible
                                readonly property bool isHovered: false
                                readonly property bool showIcon: true
                                readonly property int urgency: 1
                                readonly property real timestamp: 1

                                function loadDecor(loader, file) {
                                    if (file === "") loader.source = "";
                                    else loader.setSource(Qt.resolvedUrl("../../notifications/styles/" + file), { card: miniCard });
                                }

                                Rectangle {
                                    id: miniMask
                                    anchors.fill: parent
                                    radius: miniCard.cardRadius
                                    visible: false
                                    layer.enabled: miniCard.style !== "classic"
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: miniCard.cardRadius
                                    color: notifPreviewGlass.active ? "transparent" : (miniCard.isChristmas ? Qt.tint(ThemeBackend.base, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.08)) : (miniCard.isMaterial ? Qt.tint(ThemeBackend.base, Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.07)) : ThemeBackend.base))
                                    clip: true
                                    layer.enabled: miniCard.style !== "classic"
                                    layer.effect: MultiEffect {
                                        maskEnabled: true
                                        maskSource: miniMask
                                        maskThresholdMin: 0.5
                                        maskSpreadAtMin: 1.0
                                    }

                                    GlassFill {
                                        id: notifPreviewGlass
                                        anchors.fill: parent
                                        radius: parent.radius
                                        tintColor: ThemeBackend.base
                                        tintAmount: 0.35
                                        shadow: 1
                                    }

                                    Loader {
                                        id: miniUnder
                                        anchors.fill: parent
                                        readonly property string file: miniCard.isChristmas ? "ChristmasUnder.qml" : (miniCard.isMaterial ? "MaterialDecor.qml" : "")
                                        onFileChanged: miniCard.loadDecor(miniUnder, file)
                                        Component.onCompleted: miniCard.loadDecor(miniUnder, file)
                                    }

                                    Rectangle {
                                        id: miniIcon
                                        x: I18n.rtl ? parent.width - width - miniCard.s(10) : miniCard.s(10)
                                        y: miniCard.contentTopPad
                                        width: miniCard.s(40)
                                        height: width
                                        radius: rootObj.s(6)
                                        color: notifIconGlass.active || miniCard.isMaterial ? "transparent" : ThemeBackend.surface1

                                        GlassFill {
                                            id: notifIconGlass
                                            anchors.fill: parent
                                            visible: !miniCard.isMaterial
                                            radius: parent.radius
                                            tintColor: ThemeBackend.surface1
                                            tintAmount: 0.3
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            text: miniCard.isChristmas ? "\uf06b" : "󰂚"
                                            font.family: ThemeBackend.iconFont
                                            font.pixelSize: rootObj.s(16)
                                            color: miniCard.isChristmas ? Festive.red : ThemeBackend.mauve
                                        }
                                    }

                                    ColumnLayout {
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: I18n.rtl ? miniIcon.x - width - miniCard.s(10) : miniIcon.x + miniIcon.width + miniCard.s(10)
                                        width: Math.max(0, parent.width - miniIcon.width - miniCard.s(30))
                                        spacing: rootObj.s(4)

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.maximumWidth: rootObj.s(80)
                                            Layout.alignment: I18n.rtl ? Qt.AlignRight : Qt.AlignLeft
                                            height: rootObj.s(6)
                                            radius: rootObj.s(3)
                                            color: ThemeBackend.text
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.maximumWidth: rootObj.s(110)
                                            Layout.alignment: I18n.rtl ? Qt.AlignRight : Qt.AlignLeft
                                            height: rootObj.s(5)
                                            radius: rootObj.s(2.5)
                                            color: ThemeBackend.subtext0
                                        }
                                    }

                                    Loader {
                                        id: miniOver
                                        anchors.fill: parent
                                        readonly property string file: miniCard.isChristmas ? "ChristmasOver.qml" : ""
                                        onFileChanged: miniCard.loadDecor(miniOver, file)
                                        Component.onCompleted: miniCard.loadDecor(miniOver, file)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    ]
}
