import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import "../../"
import "../../reusables"
import "../"

Notification {
    id: faceRoot
    styleType: "screenshot"

    fullSummary: model ? (model.summary || I18n.t("notifications.types.screenshot.fallback_summary")) : ""
    fullBody: model && model.body !== "" ? model.body : I18n.t("notifications.types.screenshot.click_to_open")
    accentColor: isChristmas ? (urgency === 2 ? Festive.red : Festive.green) : ThemeBackend.mauve
    iconBoxVisible: !isMaterial && !isChristmas
    decorOverFile: isChristmas ? "ScreenshotChristmasOver.qml" : (isMaterial ? "ScreenshotMaterialOver.qml" : "")
    overrideClick: true

    readonly property string imageSource: {
        let p = getImagePath();
        if (!p || p === "") return "";
        if (p.startsWith("file://") || p.startsWith("http://") || p.startsWith("https://") || p.startsWith("image://")) return p;
        if (p.startsWith("/")) return Caching.fileUrl(p);
        return "image://icon/" + p;
    }

    function getImagePath() {
        var n = (model && model.notif) ? model.notif : (delegateWrapper ? delegateWrapper.realNotif : null);
        var p = "";
        if (n) {
            if (n.image) p = n.image.toString();
            else if (n.imagePath) p = n.imagePath;
            else if (n.appIcon) p = n.appIcon;
        }
        if (!p && model) {
            p = model.imagePath || model.image || model.iconPath || model.icon || "";
            if (typeof p === "object" && p && p.toString) p = p.toString();
        }
        return p ? p.toString() : "";
    }

    onCardClicked: {
        let p = getImagePath();
        var n = delegateWrapper ? delegateWrapper.realNotif : null;
        var folderAction = null;
        if (n && n.actions) {
            for (var a = 0; a < n.actions.length; a++) {
                if (String(n.actions[a].identifier).startsWith("open-folder:")) {
                    folderAction = n.actions[a];
                    break;
                }
            }
        }
        if (folderAction) {
            NotificationManager.invokeAction(n, folderAction.identifier);
        } else if (p !== "" && (p.startsWith("/") || p.startsWith("file://"))) {
            let filePath = p.startsWith("file://") ? p.replace("file://", "") : p;
            let folderPath = filePath.substring(0, filePath.lastIndexOf('/'));
            AppMatcher.execDetached(["xdg-open", folderPath]);
        } else {
            if (n && n.actions) {
                for (var i = 0; i < n.actions.length; i++) {
                    if (n.actions[i].identifier === "default") {
                        n.actions[i].invoke();
                        break;
                    }
                }
            }
        }
        doClose();
    }

    bgContent: [
        Item {
            anchors.fill: parent

            Rectangle {
                id: bgMask
                anchors.fill: parent
                radius: faceRoot.cardRadius
                color: "black"
                visible: false
                layer.enabled: true
            }

            BoundedImage {
                id: rawBgImg
                anchors.fill: parent
                source: faceRoot.imageSource
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
            }

            MultiEffect {
                anchors.fill: parent
                source: rawBgImg
                maskSource: bgMask
                maskEnabled: true
                colorization: faceRoot.isMaterial ? 0.85 : 0.0
                colorizationColor: faceRoot.accentColor
                opacity: faceRoot.isMaterial ? 0.26 : (ThemeBackend.liquidGlass ? 0.3 : 0.22 * ThemeBackend.elementOpacity)
            }

            Rectangle {
                anchors.fill: parent
                radius: faceRoot.cardRadius
                visible: !ThemeBackend.liquidGlass && !faceRoot.isMaterial
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: Qt.alpha(ThemeBackend.surface0, 0.45 * ThemeBackend.elementOpacity) }
                    GradientStop { position: 1.0; color: Qt.alpha(ThemeBackend.surface0, 0.65 * ThemeBackend.elementOpacity) }
                }
            }
        }
    ]

    iconArea: [
        Text {
            anchors.centerIn: parent
            visible: !faceRoot.isChristmas
            text: "󰄀"
            font.family: ThemeBackend.iconFont
            font.pixelSize: s(24)
            color: faceRoot.accentColor
        }
    ]

    headerArea: [
        Text {
            Layout.fillWidth: true
            horizontalAlignment: I18n.textAlignment
            text: model ? (model.displayName || model.appName || I18n.t("notifications.types.screenshot.badge")) : I18n.t("notifications.types.screenshot.badge")
            textFormat: Text.PlainText
            font.family: ThemeBackend.fontFamily
            font.weight: Font.Bold
            font.pixelSize: s(11)
            color: faceRoot.bodyText
            elide: Text.ElideRight
        }
    ]
}
