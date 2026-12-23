import QtQuick
import "../../../"
import "../../../reusables"

Item {
    id: el

    property string variant: "card"
    property var ctx: null

    readonly property bool plain: el.variant === "plain"
    readonly property bool christmasRunning: Festive.decorations && el.visible
    readonly property real cardCorner: Scaler.s(16)

    NotificationBox {
        anchors.fill: parent
        hasShadow: !el.plain
        shadowColor: Qt.rgba(0, 0, 0, 0.14)
        baseColor: el.plain
            ? "transparent"
            : ThemeBackend.faded(Festive.decorations
                ? Qt.tint(Qt.lighter(ThemeBackend.surface0, 1.28), Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.14))
                : Qt.lighter(ThemeBackend.surface0, 1.28))
        standaloneBlur: el.ctx !== null && !el.plain
        blurScreen: el.ctx ? el.ctx.surface.screen : null
        borderWidth: el.plain ? 0 : 1
        borderColor: Festive.decorations
            ? Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.14)
            : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.06)
        cornerRadius: el.cardCorner
        cardRadius: Scaler.s(14)
        emptyGraphicSize: Math.min(Scaler.s(110), el.height * 0.4)
        rootContext: el.ctx
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: 10
        sourceComponent: LockNotificationsChristmasDecor {
            plain: el.plain
            cornerRadius: el.cardCorner
            running: el.christmasRunning
        }
    }
}
