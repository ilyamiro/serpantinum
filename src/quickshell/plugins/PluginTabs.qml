import QtQuick
import "../"

Item {
    id: root

    required property string place
    property string current: ""
    property bool shown: visible
    readonly property var tabs: PluginManager.additionsFor(place)
    readonly property int currentIndex: tabs.findIndex(tab => tab.key === current)

    signal currentLost()

    function labels(room) {
        return tabs.map(tab => tabs.length > room || tab.name.length > 14 ? tab.icon : tab.name);
    }

    onTabsChanged: if (current !== "" && !tabs.some(tab => tab.key === current)) currentLost()

    Repeater {
        model: root.tabs

        Item {
            id: page

            required property var modelData
            readonly property bool selected: modelData.key === root.current

            anchors.fill: parent
            visible: opacity > 0.001
            enabled: selected
            opacity: selected ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

            PluginPart {
                id: part
                anchors.fill: parent
                entry: page.modelData
                shown: root.shown && page.selected
                wanted: page.selected
            }

            Text {
                anchors.centerIn: parent
                width: parent.width - Scaler.s(32)
                visible: part.status === Loader.Error
                text: I18n.t("plugins.addition_failed", "{name} could not be loaded").replace("{name}", page.modelData.name)
                textFormat: Text.PlainText
                color: ThemeBackend.red
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Scaler.s(12)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
            }
        }
    }
}
