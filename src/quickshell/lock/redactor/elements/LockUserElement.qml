import QtQuick
import "../../../"
import "../../../reusables"
import "../../../widgets/faces/christmas"

Item {
    id: el

    property string variant: "filled"
    property var ctx: null
    property string lockScope: "panel"

    readonly property bool plain: el.variant === "plain"
    readonly property bool christmasRunning: Festive.decorations && el.visible
    readonly property string userName: el.ctx ? el.ctx.currentUser : (SystemInfo.username !== "" ? SystemInfo.username : I18n.t("lock.default_user"))

    Loader {
        active: Festive.decorations && !el.plain
        anchors.fill: parent
        z: -1
        sourceComponent: WidgetControlGlow {
            glowColor: Festive.green
            activeGlow: false
            running: el.christmasRunning
            baseOpacity: 0.34
            spreadX: 12
            spreadY: 10
        }
    }

    WallpaperBlur {
        id: userBlur
        z: -1
        anchors.fill: parent
        radius: ThemeBackend.glassControlRadius(ThemeBackend.borderRadius, height)
        glassVariant: "clear"
        standalone: true
        screenOverride: el.ctx ? el.ctx.surface.screen : null
        useSnapshot: el.ctx !== null
        surfaceEnabled: ThemeBackend.liquidGlass && !el.plain && el.ctx !== null && el.lockScope === "screen" && el.visible
    }

    ClickButton {
        anchors.fill: parent
        cornerRadius: ThemeBackend.borderRadius
        horizontalPadding: Scaler.s(16)
        buttonIcon: "󰀉"
        iconFontSize: Scaler.s(15)
        buttonText: el.userName
        textFontSize: Scaler.s(13)
        glassFlat: ThemeBackend.liquidGlass && el.lockScope === "panel"
        bgOpacity: (ThemeBackend.liquidGlass && (userBlur.active || el.lockScope === "panel")) ? 0.0 : 1.0
        accentColor: el.plain
            ? "transparent"
            : (Festive.decorations
                ? Qt.tint(Qt.lighter(ThemeBackend.surface0, 1.28), Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.18))
                : Qt.lighter(ThemeBackend.surface0, 1.28))
        textColor: ThemeBackend.text
        onClicked: if (el.ctx) el.ctx.restoreFocus()
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: 10
        sourceComponent: LockPillChristmasDecor {
            plain: el.plain
            cornerRadius: ThemeBackend.borderRadius
            cornerAccent: "holly"
            accentOnStart: true
            accentColor: Festive.red
            running: el.christmasRunning
            seed: 831
        }
    }
}
