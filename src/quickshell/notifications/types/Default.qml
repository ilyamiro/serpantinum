import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../../"
import "../../reusables"
import "../"

Notification {
    id: faceRoot

    fullSummary: model ? (model.summary || I18n.t("notifications.types.default.fallback_summary")) : ""
    fullBody: model ? (model.body || "") : ""

    iconArea: [
        Item {
            anchors.fill: parent

            Image {
                id: notifIcon
                anchors.fill: parent
                source: {
                    let ic = model ? (model.icon || model.iconPath || "") : "";
                    return AppMatcher.iconSource(ic);
                }
                sourceSize: Qt.size(48, 48)
                fillMode: Image.PreserveAspectFit
                visible: status === Image.Ready && source !== "" && !AppMatcher.iconMissing(source)
            }

            Text {
                id: fallbackGlyph
		anchors.centerIn: parent
		anchors.horizontalCenterOffset: faceRoot.isMaterial ? width / 2 - (fallbackMetrics.tightBoundingRect.x + fallbackMetrics.tightBoundingRect.width / 2) : 1
		anchors.verticalCenterOffset: faceRoot.isMaterial ? height / 2 - (baselineOffset + fallbackMetrics.tightBoundingRect.y + fallbackMetrics.tightBoundingRect.height / 2) : -1
                visible: !notifIcon.visible && !faceRoot.isChristmas
                text: "󰋽"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(22)
                color: faceRoot.isMaterial ? faceRoot.accentColor : faceRoot.bodyText

                TextMetrics {
                    id: fallbackMetrics
                    font: fallbackGlyph.font
                    text: fallbackGlyph.text
                }
            }

            Text {
                anchors.centerIn: parent
                visible: !notifIcon.visible && faceRoot.isChristmas
                text: "\uf06b"
                font.family: ThemeBackend.iconFont
                font.pixelSize: s(20)
                color: Festive.red

                Text {
                    anchors.centerIn: parent
                    text: "\uf06b"
                    font: parent.font
                    color: Festive.gold
                    opacity: 0.35
                    scale: 1.12
                    z: -1
                }
            }
        }
    ]

    headerArea: [
        Text {
            visible: faceRoot.isChristmas
            text: "\uf2dc"
            font.family: ThemeBackend.iconFont
            font.pixelSize: s(11)
            color: Festive.gold
            RotationAnimation on rotation {
                running: faceRoot.isChristmas && faceRoot.decorActive && faceRoot.expandProgress > 0
                from: 0
                to: 360
                duration: 6000
                loops: Animation.Infinite
            }
        },
        Text {
            Layout.fillWidth: true
            horizontalAlignment: I18n.textAlignment
            text: model ? (model.displayName || model.appName || "System") : "System"
            font.family: ThemeBackend.fontFamily
            font.weight: Font.Bold
            font.pixelSize: s(11)
            color: faceRoot.bodyText
            elide: Text.ElideRight
        }
    ]
}
