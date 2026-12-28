import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/buttons"
import "../../reusables/inputs"

RowLayout {
    id: header
    required property var tab
    readonly property var rootObj: tab.rootObj
    readonly property bool inApp: header.tab.selectedAppClass !== "" && !header.tab.isSettingsView
    readonly property bool showNav: !header.tab.isSettingsView
    readonly property bool compact: width < rootObj.s(640)

    Layout.fillWidth: true
    Layout.preferredHeight: rootObj.s(36)
    spacing: rootObj.s(8)

    IconButton {
        visible: header.tab.isSettingsView || header.inApp
        Layout.preferredWidth: rootObj.s(32)
        Layout.preferredHeight: rootObj.s(32)
        size: rootObj.s(32)
        cornerRadius: ThemeBackend.borderRadius
        buttonIcon: "󰁍"
        iconFontSize: rootObj.s(16)
        accentColor: ThemeBackend.surface0
        action_highlight: activeFocus
        textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.subtext0
        onClicked: {
            if (header.tab.isSettingsView) header.tab.isSettingsView = false;
            else header.tab.clearSelectedApp();
        }
    }

    TextMetrics {
        id: dayMetrics
        font.family: ThemeBackend.fontFamily
        font.pixelSize: rootObj.s(12)
        text: I18n.t("guide.wellbeing.day")
    }

    TextMetrics {
        id: weekMetrics
        font.family: ThemeBackend.fontFamily
        font.pixelSize: rootObj.s(12)
        text: I18n.t("guide.wellbeing.week")
    }

    Switch {
        id: modeSwitch
        visible: !header.tab.isSettingsView && !header.inApp
        implicitWidth: Math.max(rootObj.s(150), Math.ceil(Math.max(dayMetrics.width, weekMetrics.width)) * 2 + rootObj.s(44))
        Layout.preferredWidth: implicitWidth
        Layout.preferredHeight: rootObj.s(32)
        activeFocusOnTab: visible
        options: [I18n.t("guide.wellbeing.day"), I18n.t("guide.wellbeing.week")]
        accentColor: ThemeBackend.mauve
        textColor: ThemeBackend.subtext0
        cornerRadius: ThemeBackend.borderRadius
        baseColor: activeFocus ? ThemeBackend.surface1 : ThemeBackend.surface0
        fontPixelSize: rootObj.s(12)
        onToggled: function(i) { header.tab.isWeekView = i === 1; }

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Left || event.key === Qt.Key_Right || event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                header.tab.isWeekView = !header.tab.isWeekView;
                event.accepted = true;
            }
        }

        Binding {
            target: modeSwitch
            property: "currentIndex"
            value: header.tab.isWeekView ? 1 : 0
        }
    }

    Image {
        id: appIcon
        visible: header.inApp && header.tab.selectedAppIcon !== "" && status === Image.Ready && !AppMatcher.iconMissing(appIcon)
        source: AppMatcher.iconSource(header.tab.selectedAppIcon)
        sourceSize: Qt.size(rootObj.s(22), rootObj.s(22))
        Layout.preferredWidth: rootObj.s(22)
        Layout.preferredHeight: rootObj.s(22)
        Layout.alignment: Qt.AlignVCenter
        fillMode: Image.PreserveAspectFit
    }

    Text {
        visible: header.inApp || header.tab.isSettingsView
        Layout.alignment: Qt.AlignVCenter
        Layout.maximumWidth: header.width * 0.4
        elide: Text.ElideRight
        font.family: ThemeBackend.fontFamily
        font.weight: Font.DemiBold
        font.pixelSize: rootObj.s(16)
        color: header.tab.textMain
        text: header.tab.isSettingsView ? I18n.t("guide.wellbeing.settings.title") : header.tab.selectedAppName
    }

    Item { Layout.fillWidth: true; visible: !header.showNav }

    IconButton {
        visible: header.showNav
        Layout.preferredWidth: rootObj.s(30)
        Layout.preferredHeight: rootObj.s(30)
        size: rootObj.s(30)
        cornerRadius: ThemeBackend.borderRadius
        buttonIcon: "󰅁"
        iconFontSize: rootObj.s(15)
        accentColor: ThemeBackend.surface0
        action_highlight: activeFocus
        textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.subtext0
        onClicked: header.tab.changeDay(header.tab.isWeekView && !header.inApp ? -7 : -1)
    }

    Item {
        visible: header.showNav
        Layout.fillWidth: true
        Layout.preferredHeight: rootObj.s(30)
        Layout.maximumHeight: rootObj.s(30)

        readonly property real sideReserved: todayButton.shown
            ? (todayButton.width + rootObj.s(8))
            : (todayCompactBtn.shown ? (todayCompactBtn.width + rootObj.s(8)) : 0)

        Text {
            anchors.centerIn: parent
            width: Math.max(0, parent.width - 2 * parent.sideReserved)
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.family: ThemeBackend.fontFamily
            font.weight: Font.DemiBold
            font.pixelSize: rootObj.s(15)
            color: header.tab.textMain
            text: (header.tab.isWeekView && !header.inApp)
                ? (header.tab.weekRangeStr !== "" ? header.tab.weekRangeStr : I18n.t("guide.wellbeing.week_overview"))
                : header.tab.getFancyDate(header.tab.activeDate)
        }

        ClickButton {
            id: todayButton
            readonly property bool shown: !header.compact && !header.tab.isTodaySelected
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            opacity: shown ? 1.0 : 0.0
            visible: opacity > 0
            enabled: shown
            action_highlight: activeFocus
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            height: rootObj.s(30)
            horizontalPadding: rootObj.s(12)
            cornerRadius: ThemeBackend.borderRadius
            textFontSize: rootObj.s(12)
            accentColor: ThemeBackend.surface0
            textColor: ThemeBackend.text
            buttonText: I18n.t("guide.wellbeing.today")
            onClicked: header.tab.goToToday()
        }

        IconButton {
            id: todayCompactBtn
            readonly property bool shown: header.compact && !header.tab.isTodaySelected
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            opacity: shown ? 1.0 : 0.0
            visible: opacity > 0
            enabled: shown
            action_highlight: activeFocus
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            size: rootObj.s(30)
            cornerRadius: ThemeBackend.borderRadius
            buttonIcon: "󰃶"
            iconFontSize: rootObj.s(15)
            accentColor: ThemeBackend.surface0
            textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.subtext0
            onClicked: header.tab.goToToday()
        }
    }

    IconButton {
        visible: header.showNav
        enabled: header.tab.canStepForward
        Layout.preferredWidth: rootObj.s(30)
        Layout.preferredHeight: rootObj.s(30)
        size: rootObj.s(30)
        cornerRadius: ThemeBackend.borderRadius
        buttonIcon: "󰅂"
        iconFontSize: rootObj.s(15)
        accentColor: ThemeBackend.surface0
        action_highlight: activeFocus
        textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.subtext0
        onClicked: header.tab.changeDay(header.tab.isWeekView && !header.inApp ? 7 : 1)
    }

    IconButton {
        visible: !header.tab.isSettingsView
        Layout.preferredWidth: rootObj.s(32)
        Layout.preferredHeight: rootObj.s(32)
        size: rootObj.s(32)
        cornerRadius: ThemeBackend.borderRadius
        buttonIcon: "󰒓"
        iconFontSize: rootObj.s(16)
        accentColor: ThemeBackend.surface0
        action_highlight: activeFocus
        textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.subtext0
        onClicked: header.tab.isSettingsView = true
    }
}
