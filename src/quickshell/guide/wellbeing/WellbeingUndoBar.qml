import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/buttons"

Rectangle {
    id: undoBar
    required property var tab
    readonly property var rootObj: tab.rootObj

    Layout.fillWidth: true
    visible: undoBar.tab.lastRemovedEntry !== null
    implicitHeight: undoRow.implicitHeight + undoBar.rootObj.s(18)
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
        anchors.leftMargin: undoBar.rootObj.s(14)
        anchors.rightMargin: undoBar.rootObj.s(10)
        spacing: undoBar.rootObj.s(8)

        Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            font.family: ThemeBackend.fontFamily
            font.pixelSize: undoBar.rootObj.s(12)
            color: ThemeBackend.text
            text: {
                let e = undoBar.tab.lastRemovedEntry;
                if (!e) return "";
                return e.type === "limit"
                    ? I18n.t("guide.wellbeing.settings.removed_limit", { "app": e.name })
                    : I18n.t("guide.wellbeing.settings.removed_excluded", { "app": e.name });
            }
        }

        ClickButton {
            height: undoBar.rootObj.s(28)
            horizontalPadding: undoBar.rootObj.s(10)
            cornerRadius: Math.min(ThemeBackend.borderRadius, undoBar.rootObj.s(6))
            textFontSize: undoBar.rootObj.s(12)
            accentColor: ThemeBackend.mauve
            textColor: ThemeBackend.crust
            action_highlight: activeFocus
            buttonText: I18n.t("guide.wellbeing.settings.undo", "Undo")
            onClicked: undoBar.tab.undoLastRemoval()
        }

        CloseButton {
            size: undoBar.rootObj.s(26)
            cornerRadius: Math.min(ThemeBackend.borderRadius, undoBar.rootObj.s(6))
            iconFontSize: undoBar.rootObj.s(11)
            onClicked: undoBar.tab.lastRemovedEntry = null
        }
    }
}
