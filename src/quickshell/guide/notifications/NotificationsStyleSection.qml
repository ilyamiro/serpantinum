import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

SettingsRow {
    id: section
    required property var tab
    required property string typeId
    property string faceFile: "Default.qml"
    property var sampleModel: ({})

    readonly property var styles: [
        { id: "classic", name: I18n.t("guide.notifications.style.classic", "Classic") },
        { id: "material", name: I18n.t("guide.notifications.style.material", "Material") },
        { id: "christmas", name: I18n.t("guide.notifications.style.christmas", "Christmas") }
    ]

    rootObj: tab.rootObj
    settingId: "notifications_" + typeId + "_style"

    bottomContent: GridLayout {
        id: stylesGrid
        Layout.fillWidth: true
        columns: Math.max(1, Math.min(3, Math.floor((parent ? parent.width : 0) / section.rootObj.s(260))))
        rowSpacing: section.rootObj.s(10)
        columnSpacing: section.rootObj.s(10)

        readonly property real maxCardHeight: {
            let m = 0;
            for (let i = 0; i < styleRepeater.count; i++) {
                let it = styleRepeater.itemAt(i);
                if (it) m = Math.max(m, it.implicitHeight);
            }
            return m;
        }

        Repeater {
            id: styleRepeater
            model: section.styles
            delegate: NotificationStyleCard {
                required property var modelData
                tab: section.tab
                variant: modelData
                faceFile: section.faceFile
                sampleModel: section.sampleModel
                Layout.preferredHeight: stylesGrid.maxCardHeight > 0 ? stylesGrid.maxCardHeight : implicitHeight
                selected: section.tab.styleOf(section.typeId) === modelData.id
                onPicked: id => section.tab.setStyle(section.typeId, id)
            }
        }
    }
}
