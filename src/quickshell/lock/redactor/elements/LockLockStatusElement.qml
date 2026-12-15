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
    readonly property bool failed: !!(el.ctx && el.ctx.lockUI.failed)
    readonly property bool christmasRunning: Festive.decorations && el.visible
    readonly property string statusText: el.ctx ? el.ctx.lockUI.statusText : I18n.t("lock.status.locked")

    Loader {
        active: Festive.decorations && !el.plain
        anchors.fill: parent
        z: -1
        sourceComponent: WidgetControlGlow {
            glowColor: el.failed ? Festive.red : Festive.gold
            activeGlow: el.failed
            running: el.christmasRunning
            baseOpacity: 0.34
            spreadX: 12
            spreadY: 10
        }
    }

    WallpaperBlur {
        id: statusBlur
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
        buttonIcon: "󰌾"
        iconFontSize: Scaler.s(15)
        buttonText: el.statusText
        textFontSize: Scaler.s(13)
        glassFlat: ThemeBackend.liquidGlass && el.lockScope === "panel"
        bgOpacity: (ThemeBackend.liquidGlass && (statusBlur.active || el.lockScope === "panel")) ? 0.0 : 1.0
        accentColor: el.plain
            ? "transparent"
            : (Festive.decorations
                ? Qt.tint(Qt.lighter(ThemeBackend.surface0, 1.28), el.failed
                    ? Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.28)
                    : Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.16))
                : Qt.lighter(ThemeBackend.surface0, 1.28))
        textColor: el.failed ? (Festive.decorations ? Festive.red : ThemeBackend.red) : ThemeBackend.text
        onClicked: if (el.ctx) el.ctx.restoreFocus()
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: 10
        sourceComponent: LockPillChristmasDecor {
            plain: el.plain
            cornerRadius: ThemeBackend.borderRadius
            cornerAccent: "star"
            accentOnStart: false
            accentColor: Festive.red
            running: el.christmasRunning
            seed: 839
        }
    }
}
