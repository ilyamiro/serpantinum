import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

Item {
    id: card
    required property var tab
    readonly property var rootObj: tab.rootObj

    Layout.fillWidth: true
    implicitHeight: row.implicitHeight

    function s(v) { return row.s(v); }
    readonly property real cardRadius: Math.max(ThemeBackend.borderRadius, s(16))
    readonly property real contentTopPad: (height - s(row.iconSize)) / 2
    readonly property bool decorActive: visible && tab.visible
    readonly property bool isHovered: hover.hovered
    readonly property bool showIcon: true
    readonly property int urgency: 1
    readonly property real timestamp: 1225

    function loadDecor(loader, file) {
        loader.setSource(Qt.resolvedUrl("../../notifications/styles/" + file), { card: card });
    }

    HoverHandler { id: hover }

    Loader {
        id: under
        anchors.fill: parent
        Component.onCompleted: card.loadDecor(under, "ChristmasUnder.qml")
    }

    SettingsRow {
        id: row
        anchors.left: parent.left
        anchors.right: parent.right
        rootObj: card.rootObj
        settingId: "christmas_decorations"
        icon: ""
        iconTextColor: Festive.red
        cornerRadius: card.cardRadius
        verticalPadding: row.s(20)
        baseColor: Qt.alpha(Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.12)), 0.5)
        title: I18n.t("guide.theme.christmas_decorations.title", "Enable christmas decorations")
        description: I18n.t("guide.theme.christmas_decorations.desc", "Decorate the network popup, dashboard, system panel and other shell windows for the holidays")
        searchKeywords: "christmas xmas new year holiday festive winter snow decorations decor garland lights santa"

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: card.tab.currentChristmasDecorations
            accentColor: Festive.green
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(val) {
                card.tab.updateChristmasDecorationsSetting(val);
            }
        }
    }

    Loader {
        id: over
        anchors.fill: parent
        Component.onCompleted: card.loadDecor(over, "ChristmasOver.qml")
    }
}
