import QtQuick
import "../../../"
import "../../../reusables"
import "../../../widgets/faces/christmas"

Item {
    id: el

    property string variant: "filled"
    property var ctx: null
    property string lockScope: "panel"
    property alias input: field

    readonly property var sr: el.ctx
    readonly property bool glass: el.variant === "glass"
    readonly property bool christmasRunning: Festive.decorations && el.visible
    readonly property color baseSurface: Festive.decorations
        ? Qt.tint(Qt.lighter(ThemeBackend.surface0, 1.28), Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.16))
        : Qt.lighter(ThemeBackend.surface0, 1.28)
    readonly property color fieldColor: el.glass
        ? Qt.alpha(el.baseSurface, 0.45)
        : el.baseSurface

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: -1
        sourceComponent: WidgetControlGlow {
            glowColor: field.showError ? Festive.red : (field.isBusy ? Festive.gold : Festive.green)
            activeGlow: field.hasFocus || field.showError || field.isBusy
            running: el.christmasRunning
            baseOpacity: 0.36
            spreadX: 16
            spreadY: 14
        }
    }

    WallpaperBlur {
        id: passwordBlur
        z: -1
        anchors.fill: parent
        radius: ThemeBackend.glassControlRadius(ThemeBackend.borderRadius, height)
        glassVariant: "clear"
        standalone: true
        screenOverride: el.ctx ? el.ctx.surface.screen : null
        useSnapshot: el.ctx !== null
        surfaceEnabled: ThemeBackend.liquidGlass && el.ctx !== null && el.lockScope === "screen" && el.visible
    }

    PasswordInput {
        id: field
        anchors.fill: parent
        lockBoxColor: Festive.decorations
            ? Qt.tint(Qt.lighter(ThemeBackend.surface0, 1.55), Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.2))
            : Qt.lighter(ThemeBackend.surface0, 1.55)
        baseColor: el.fieldColor
        hoverColor: el.fieldColor
        focusColor: el.fieldColor
        activeColor: el.fieldColor
        accentColor: Festive.decorations ? Festive.red : ThemeBackend.mauve
        textColor: ThemeBackend.text
        subTextColor: ThemeBackend.subtext0
        errorColor: Festive.decorations ? Festive.red : ThemeBackend.red
        busyColor: Festive.decorations ? Festive.gold : ThemeBackend.peach
        cornerRadius: ThemeBackend.borderRadius
        horizontalPadding: Scaler.s(12)
        fontFamily: ThemeBackend.fontFamily
        fontPixelSize: Scaler.s(14)
        horizontalAlignment: TextInput.AlignHCenter
        placeholderText: I18n.t("lock.status.enter_pin")
        showCaret: el.sr !== null
        enabled: el.sr ? (!el.sr.isPlayingIntro && !el.sr.isUnlocking) : true
        hasError: el.sr ? el.sr.lockUI.failed : false
        isBusy: el.sr ? el.sr.lockUI.authenticating : false
        isWidgetVisible: el.sr ? (el.sr.rootLock.locked && el.sr.inputActive) : true

        onActiveFocusChanged: {
            if (el.sr && !activeFocus && el.sr.rootLock.locked && !el.sr.isUnlocking && el.sr.inputActive) {
                Qt.callLater(el.sr.restoreFocus);
            }
        }

        onAccepted: (finalText) => {
            if (!el.sr) return;
            el.sr.lockUI.submitPassword(finalText);
        }

        Component.onCompleted: {
            if (el.sr) field.text = el.sr.lockUI.passwordText;
        }

        Connections {
            target: el.sr ? el.sr.lockUI : null
            function onPasswordTextChanged() {
                if (field.text !== el.sr.lockUI.passwordText) field.text = el.sr.lockUI.passwordText;
            }
        }

        onCleared: {
            if (el.sr) el.sr.lockUI.passwordText = "";
        }

        onTextEdited: (newText) => {
            if (!el.sr) return;
            el.sr.lockUI.passwordText = newText;
            if (el.sr.lockUI.authenticating || el.sr.isUnlocking || el.sr.lockUI.lockedOut) return;
            if (newText.length > 0 && !el.sr.inputActive) {
                el.sr.inputActive = true;
            }
            el.sr.idleTimer.restart();
            if (newText.length > 0) {
                el.sr.lockUI.failed = false;
                el.sr.lockUI.statusText = I18n.t("lock.status.enter_pin");
            } else {
                if (!el.sr.lockUI.failed) el.sr.lockUI.statusText = I18n.t("lock.status.locked");
            }
        }

        Keys.onPressed: (event) => {
            if (!el.sr) return;
            if (event.key === Qt.Key_Escape) {
                if (el.sr.powerMenuOpen) {
                    el.sr.powerMenuOpen = false;
                } else {
                    el.sr.inputActive = false;
                }
                field.clear();
                el.sr.restoreFocus();
                event.accepted = true;
            } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                event.accepted = true;
                el.sr.restoreFocus();
            }
        }
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: 10
        sourceComponent: LockPasswordChristmasDecor {
            cornerRadius: ThemeBackend.borderRadius
            focused: field.hasFocus
            hasText: field.text.length > 0
            hasError: field.showError
            isBusy: field.isBusy
            glass: el.glass
            running: el.christmasRunning
        }
    }
}
