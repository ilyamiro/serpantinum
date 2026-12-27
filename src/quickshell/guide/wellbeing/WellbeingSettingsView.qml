import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"
import "../../reusables/buttons"
import "../../reusables/inputs"

GuideScrollView {
    id: sv
    required property var tab
    rootObj: tab.rootObj

    readonly property var limitedClasses: Object.keys(tab.appLimits)

    edgeMargin: 0
    bottomEdgeMargin: 0
    spacing: rootObj.s(8)
    bottomPadding: rootObj.s(4)
    interactive: contentHeight > height

    opacity: tab.settingsViewFocus
    visible: opacity > 0
    transform: Translate { y: rootObj.s(16) * (1 - sv.tab.settingsViewFocus) }

    component AppLabel: RowLayout {
        required property var view
        id: appLabel
        property string appClass: ""
        property string detail: ""
        readonly property var info: view.tab.appInfo(appClass)
        spacing: view.rootObj.s(10)

        Rectangle {
            Layout.preferredWidth: view.rootObj.s(32)
            Layout.preferredHeight: view.rootObj.s(32)
            radius: Math.round(view.rootObj.s(32) * 0.28)
            color: ThemeBackend.surface1

            Image {
                id: settingsAppIcon
                anchors.fill: parent
                anchors.margins: view.rootObj.s(4)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                mipmap: true
                sourceSize: {
                    let s = Math.max(1, Math.ceil(view.rootObj.s(32) * (Screen.devicePixelRatio || 1)));
                    return Qt.size(s, s);
                }
                visible: status === Image.Ready && !AppMatcher.iconMissing(source)
                source: view.tab.iconSource(appLabel.info.icon)
            }

            Text {
                anchors.centerIn: parent
                visible: !settingsAppIcon.visible && settingsAppIcon.status !== Image.Loading
                text: appLabel.info.name ? appLabel.info.name.charAt(0).toUpperCase() : "?"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: view.rootObj.s(13)
                font.bold: true
                color: view.tab.textMain
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: view.rootObj.s(1)

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.family: ThemeBackend.fontFamily
                font.weight: Font.Medium
                font.pixelSize: view.rootObj.s(13)
                color: ThemeBackend.text
                text: appLabel.info.name
            }

            Text {
                Layout.fillWidth: true
                visible: appLabel.detail !== ""
                elide: Text.ElideRight
                font.family: ThemeBackend.fontFamily
                font.pixelSize: view.rootObj.s(11)
                font.features: ({ "tnum": 1 })
                color: ThemeBackend.subtext0
                text: appLabel.detail
            }
        }
    }

    component LimitStepper: NumberSelector {
        required property var view
        implicitWidth: view.rootObj.s(150)
        implicitHeight: view.rootObj.s(32)
        stepSize: 15
        decimals: 0
        suffix: I18n.t("guide.wellbeing.unit_min", " min")
        baseColor: ThemeBackend.surface1
        accentColor: ThemeBackend.mauve
        buttonColor: ThemeBackend.surface2
        buttonTextColor: ThemeBackend.text
        textColor: ThemeBackend.text
        subTextColor: ThemeBackend.subtext0
        cornerRadius: ThemeBackend.borderRadius
        fontPixelSize: view.rootObj.s(11)
    }

    component AddButton: IconButton {
        required property var view
        size: view.rootObj.s(32)
        cornerRadius: ThemeBackend.borderRadius
        buttonIcon: "󰐕"
        iconFontSize: view.rootObj.s(15)
        accentColor: ThemeBackend.mauve
        textColor: ThemeBackend.crust
        action_highlight: activeFocus
    }

    component RemoveButton: DeleteButton {
        required property var view
        Layout.preferredWidth: view.rootObj.s(32)
        Layout.preferredHeight: view.rootObj.s(32)
        Layout.leftMargin: view.rootObj.s(4)
        size: view.rootObj.s(32)
        cornerRadius: ThemeBackend.borderRadius
        iconFontSize: view.rootObj.s(15)
        accentColor: ThemeBackend.surface1
        action_highlight: activeFocus
    }

    component EmptyHint: Item {
        required property var view
        property alias text: hintText.text
        Layout.fillWidth: true
        Layout.preferredHeight: view.rootObj.s(40)
        Layout.margins: view.rootObj.s(12)

        Text {
            id: hintText
            anchors.centerIn: parent
            font.family: ThemeBackend.fontFamily
            font.pixelSize: view.rootObj.s(12)
            color: ThemeBackend.subtext0
        }
    }

    Rectangle {
        Layout.fillWidth: true
        visible: sv.tab.lastRemovedEntry !== null
        implicitHeight: undoRow.implicitHeight + sv.rootObj.s(18)
        radius: ThemeBackend.borderRadius
        color: undoGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

        GlassFill {
            id: undoGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
            tintAmount: 0.25
        }

        RowLayout {
            id: undoRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: sv.rootObj.s(14)
            anchors.rightMargin: sv.rootObj.s(10)
            spacing: sv.rootObj.s(8)

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.family: ThemeBackend.fontFamily
                font.pixelSize: sv.rootObj.s(12)
                color: ThemeBackend.text
                text: {
                    let e = sv.tab.lastRemovedEntry;
                    if (!e) return "";
                    return e.type === "limit"
                        ? I18n.t("guide.wellbeing.settings.removed_limit", { "app": e.name })
                        : I18n.t("guide.wellbeing.settings.removed_excluded", { "app": e.name });
                }
            }

            ClickButton {
                height: sv.rootObj.s(28)
                horizontalPadding: sv.rootObj.s(10)
                cornerRadius: Math.min(ThemeBackend.borderRadius, sv.rootObj.s(6))
                textFontSize: sv.rootObj.s(12)
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.crust
                action_highlight: activeFocus
                buttonText: I18n.t("guide.wellbeing.settings.undo", "Undo")
                onClicked: sv.tab.undoLastRemoval()
            }

            CloseButton {
                size: sv.rootObj.s(26)
                cornerRadius: Math.min(ThemeBackend.borderRadius, sv.rootObj.s(6))
                iconFontSize: sv.rootObj.s(11)
                onClicked: sv.tab.lastRemovedEntry = null
            }
        }
    }

    SettingsBlob {
        SettingsRow {
            rootObj: sv.rootObj
            settingId: "wellbeing_overall_limit"
            searchKeywords: "wellbeing screen time daily overall limit budget minutes usage"
            icon: "󰔛"
            title: I18n.t("guide.wellbeing.settings.overall_limit")
            description: sv.tab.overallLimitSeconds >= 3600
                ? (I18n.t("guide.wellbeing.settings.overall_limit_desc") + " (" + sv.tab.formatTimeLarge(sv.tab.overallLimitSeconds) + ")")
                : I18n.t("guide.wellbeing.settings.overall_limit_desc")

            LimitStepper {
                view: sv
                from: 0
                to: 1440
                stepSize: 15
                specialZeroText: I18n.t("guide.wellbeing.settings.off")
                value: Math.round(sv.tab.overallLimitSeconds / 60)
                onValueChanged: sv.tab.setOverallLimit(Math.round(value) * 60)
            }
        }
    }

    SettingsBlob {
        SettingsRow {
            rootObj: sv.rootObj
            settingId: "wellbeing_app_limits"
            searchKeywords: "wellbeing screen time app limits timer block usage"
            icon: "󰀻"
            title: I18n.t("guide.wellbeing.settings.app_limits")
            description: I18n.t("guide.wellbeing.settings.app_limits_desc")

            AddButton { view: sv; onClicked: sv.tab.openAppPicker("limit") }
        }

        EmptyHint {
            view: sv
            visible: sv.limitedClasses.length === 0
            text: I18n.t("guide.wellbeing.settings.no_limits")
        }

        Repeater {
            model: sv.limitedClasses

            delegate: SettingsRow {
                id: limitRow
                rootObj: sv.rootObj
                searchable: false
                required property string modelData
                readonly property int currentSecs: Number(sv.tab.appLimits[limitRow.modelData]) || 0
                customLeftContent: Component {
                    AppLabel {
                        view: sv
                        appClass: limitRow.modelData
                        detail: limitRow.currentSecs >= 3600 ? sv.tab.formatTimeLarge(limitRow.currentSecs) : ""
                    }
                }

                LimitStepper {
                    view: sv
                    from: 5
                    to: 1440
                    stepSize: 5
                    value: Math.round(limitRow.currentSecs / 60)
                    onValueChanged: {
                        let secs = Math.round(value) * 60;
                        if (secs >= 300 && secs !== Number(sv.tab.appLimits[limitRow.modelData])) sv.tab.setAppLimit(limitRow.modelData, secs);
                    }
                }

                RemoveButton { view: sv; onClicked: sv.tab.removeAppLimit(limitRow.modelData) }
            }
        }
    }

    SettingsBlob {
        SettingsRow {
            rootObj: sv.rootObj
            settingId: "wellbeing_excluded_apps"
            searchKeywords: "wellbeing screen time excluded ignore apps tracking"
            icon: "󰈉"
            title: I18n.t("guide.wellbeing.settings.excluded_apps")
            description: I18n.t("guide.wellbeing.settings.excluded_apps_desc")

            AddButton { view: sv; onClicked: sv.tab.openAppPicker("exclude") }
        }

        EmptyHint {
            view: sv
            visible: sv.tab.excludedApps.length === 0
            text: I18n.t("guide.wellbeing.settings.no_excluded")
        }

        Repeater {
            model: sv.tab.excludedApps

            delegate: SettingsRow {
                id: excludedRow
                rootObj: sv.rootObj
                searchable: false
                required property string modelData
                customLeftContent: Component { AppLabel { view: sv; appClass: excludedRow.modelData } }

                RemoveButton { view: sv; onClicked: sv.tab.removeExcludedApp(excludedRow.modelData) }
            }
        }
    }
}
