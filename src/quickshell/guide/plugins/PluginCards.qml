import QtQuick
import QtQuick.Layouts
import "../../"

ColumnLayout {
    id: root

    required property string page
    required property var tab
    property string barModule: ""

    Layout.fillWidth: true
    spacing: tab.rootObj.s(6)
    visible: cards.count > 0

    Repeater {
        id: cards
        model: PluginManager.settingsCards.filter(card => card.page === root.page && card.barModule === root.barModule && card.url !== "")

        Loader {
            required property var modelData

            Layout.fillWidth: true
            visible: status === Loader.Ready
            Component.onCompleted: setSource(modelData.url, {
                "plugin": modelData.context,
                "cardId": modelData.id,
                "rootObj": root.tab.rootObj,
                "active": Qt.binding(() => root.tab.visible)
            })
        }
    }
}
