import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../../"
import "../../reusables"
import "../"

Notification {
    id: faceRoot
    styleType: "update"

    fullSummary: model && model.summary ? model.summary : I18n.t("guide.notifications.style.preview_update_summary", "Update available")
    fullBody: model && model.body !== "" ? model.body : I18n.t("guide.notifications.style.preview_update_body", "A new version of Serpantinum is ready")
    accentColor: ThemeBackend.green
    overrideClick: true

    onCardClicked: {
        var n = delegateWrapper ? delegateWrapper.realNotif : null;
        if (n && n.actions) {
            for (var i = 0; i < n.actions.length; i++) {
                if (n.actions[i].identifier === "default") {
                    n.actions[i].invoke();
                    break;
                }
            }
        }
        Quickshell.execDetached(["bash", Caching.serpantinumDir + "/scripts/settings.sh", "open", "about"]);
        doClose();
    }

    iconArea: [
        Item {
            anchors.fill: parent

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Qt.alpha(ThemeBackend.green, 0.15)
            }

            Text {
                anchors.centerIn: parent
                text: "󰚰"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(22)
                color: ThemeBackend.green
            }
        }
    ]

    headerArea: [
        Text {
            Layout.fillWidth: true
            horizontalAlignment: I18n.textAlignment
            text: model ? (model.displayName || model.appName || "Serpantinum Updater") : "Serpantinum Updater"
            textFormat: Text.PlainText
            font.family: ThemeBackend.fontFamily
            font.weight: Font.Bold
            font.pixelSize: s(11)
            color: faceRoot.bodyText
            elide: Text.ElideRight
        }
    ]
}
