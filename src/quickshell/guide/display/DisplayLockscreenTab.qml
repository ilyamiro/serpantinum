import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../"
import "../../reusables"
import "../../reusables/guide"
import "../plugins"

DisplayLockscreenState {
    id: displayLockscreenRoot

    GuideScrollView {
        rootObj: displayLockscreenRoot.rootObj

            LockBackgroundPreview {
                tab: displayLockscreenRoot
            }

            SettingsRow {
                rootObj: displayLockscreenRoot.rootObj
                settingId: "lockscreen_edit"
                icon: "󰌾"
                title: I18n.t("guide.display.lockscreen.edit.title", "Lock screen")
                description: I18n.t("guide.display.lockscreen.edit.desc", "Customize the layout of your lock screen")
                searchKeywords: "lockscreen lock screen redactor edit layout"

                ClickButton {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    maxWidth: rootObj.s(160)
                    implicitHeight: rootObj.s(32)
                    cornerRadius: ThemeBackend.borderRadius
                    buttonText: I18n.t("guide.display.lockscreen.edit.button", "Edit lock screen")
                    buttonIcon: "󰏫"
                    iconFontSize: rootObj.s(14)
                    textFontSize: rootObj.s(12)
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.crust
                    onClicked: displayLockscreenRoot.openRedactor()
                }
            }

            SettingsRow {
                visible: displayLockscreenRoot.fingerprintSupported
                rootObj: displayLockscreenRoot.rootObj
                settingId: "lockscreen_fingerprint"
                icon: "󰈷"
                title: I18n.t("guide.display.lockscreen.fingerprint.title", "Enable fingerprint login")
                description: I18n.t("guide.display.lockscreen.fingerprint.desc", "Allow unlocking the lock screen with a fingerprint")
                searchKeywords: "lockscreen lock screen fingerprint fprintd biometric login"

                Toggle {
                    id: fingerprintToggle
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    checked: displayLockscreenRoot.currentFingerprintEnabled
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface1
                    handleColor: ThemeBackend.crust
                    handleOffColor: ThemeBackend.text
                    onToggled: function(c) {
                        displayLockscreenRoot.updateLockscreenSetting("fingerprintEnabled", c);
                    }
                }
            }

            SettingsRow {
                rootObj: displayLockscreenRoot.rootObj
                settingId: "lockscreen_prompt_backdrop"
                icon: "󰍹"
                title: I18n.t("guide.display.lockscreen.prompt_backdrop.title", "Prompt background")
                description: I18n.t("guide.display.lockscreen.prompt_backdrop.desc", "Show the desktop or wallpaper behind the password prompt")
                searchKeywords: "lockscreen lock screen blur desktop wallpaper screenshot windows privacy backdrop"

                Switch {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    implicitWidth: rootObj.s(200)
                    implicitHeight: rootObj.s(32)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    options: [
                        I18n.t("guide.display.lockscreen.prompt_backdrop.desktop", "Desktop"),
                        I18n.t("guide.display.lockscreen.prompt_backdrop.wallpaper", "Wallpaper")
                    ]
                    currentIndex: displayLockscreenRoot.currentPromptBackdropMode === "wallpaper" ? 1 : 0
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface1
                    textColor: ThemeBackend.text
                    activeTextColor: ThemeBackend.crust
                    onValueChanged: function(index, value) {
                        displayLockscreenRoot.setPromptBackdropMode(index === 0 ? "desktop" : "wallpaper");
                    }
                }
            }

            SettingsRow {
                rootObj: displayLockscreenRoot.rootObj
                settingId: "lockscreen_wallpaper_blur"
                icon: "󰂵"
                title: I18n.t("guide.display.lockscreen.wallpaper_blur.title", "Background blur")
                description: I18n.t("guide.display.lockscreen.wallpaper_blur.desc", "How strongly the lock screen background is blurred")
                searchKeywords: "lockscreen lock screen wallpaper background blur strength amount visible"

                SliderValue { slider: wallpaperBlurSlider }

                Draggable {
                    id: wallpaperBlurSlider
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    Layout.rightMargin: rootObj.s(8)
                    implicitWidth: rootObj.s(220)
                    implicitHeight: rootObj.s(18)
                    from: 0
                    to: 100
                    stepSize: 1
                    defaultValue: 50
                    showValueBubble: true
                    valueFormatter: function(v) { return Math.round(v) + "%" }
                    value: displayLockscreenRoot.currentWallpaperBlur
                    backgroundColor: ThemeBackend.surface0
                    accentColor: ThemeBackend.mauve
                    handleColor: ThemeBackend.text
                    handleBorderColor: ThemeBackend.mantle
                    onMoved: function(val) {
                        let rounded = Math.round(val);
                        if (displayLockscreenRoot.currentWallpaperBlur !== rounded) {
                            displayLockscreenRoot.updateLockscreenSettingDebounced("wallpaperBlur", rounded);
                        }
                    }
                    onDragFinished: {
                        displayLockscreenRoot.flushLockscreenSettings();
                    }
                }
            }

            SettingsRow {
                id: introRow
                rootObj: displayLockscreenRoot.rootObj
                settingId: "lockscreen_intro"
                icon: "󰒝"
                title: I18n.t("guide.display.lockscreen.intro.mode.title", "Lock animation")
                description: I18n.t("guide.display.lockscreen.intro.mode.desc_" + displayLockscreenRoot.intro.mode)
                searchKeywords: "lockscreen lock screen animation intro transition effect random custom wave christmas snow blizzard shatter glass curl page burn ember drop liquid ripple water flip tile card glitch melt"

                Switch {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    implicitWidth: rootObj.s(200)
                    implicitHeight: rootObj.s(32)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    options: displayLockscreenRoot.introModes.map(m => I18n.t("guide.display.lockscreen.intro.mode." + m))
                    currentIndex: Math.max(0, displayLockscreenRoot.introModes.indexOf(displayLockscreenRoot.intro.mode))
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface1
                    textColor: ThemeBackend.text
                    activeTextColor: ThemeBackend.crust
                    onValueChanged: function(index, value) {
                        displayLockscreenRoot.setIntroMode(displayLockscreenRoot.introModes[index]);
                    }
                }

                bottomContent: GridLayout {
                    id: introGrid
                    Layout.fillWidth: true
                    columns: Math.max(1, Math.min(3, Math.floor(width / introRow.rootObj.s(160))))
                    columnSpacing: introRow.rootObj.s(10)
                    rowSpacing: introRow.rootObj.s(10)

                    Repeater {
                        model: displayLockscreenRoot.introIds

                        delegate: LockIntroTile {
                            required property string modelData
                            tab: displayLockscreenRoot
                            introId: modelData
                            selected: displayLockscreenRoot.intro.mode !== "random" && displayLockscreenRoot.isIntroInRotation(modelData)
                            interactive: displayLockscreenRoot.intro.mode !== "random"
                            onPicked: displayLockscreenRoot.pickIntro(modelData)
                        }
                    }

                    Repeater {
                        model: (introGrid.columns - displayLockscreenRoot.introIds.length % introGrid.columns) % introGrid.columns

                        delegate: Item {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                        }
                    }
                }
            }

            SettingsGroup {
                rootObj: displayLockscreenRoot.rootObj
                settingId: "lockscreen_attempt_limits"
                searchKeywords: "lockscreen lock screen attempt limits lockout security brute force password fingerprint"
                icon: "󰦝"
                title: I18n.t("guide.display.lockscreen.limits.title", "Attempt limits")
                description: I18n.t("guide.display.lockscreen.limits.desc", "Temporarily block password entry and disable the fingerprint reader after too many failed attempts")
                expanded: displayLockscreenRoot.currentAttemptLimitEnabled

                Toggle {
                    id: attemptLimitToggle
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    checked: displayLockscreenRoot.currentAttemptLimitEnabled
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface1
                    handleColor: ThemeBackend.crust
                    handleOffColor: ThemeBackend.text
                    onToggled: function(c) {
                        displayLockscreenRoot.updateLockscreenSetting("attemptLimitEnabled", c);
                    }
                }

                subSettings: [
                    SettingsRow {
                        rootObj: displayLockscreenRoot.rootObj
                        settingId: "lockscreen_password_attempts"
                        searchKeywords: "lockscreen lock screen password max attempts retries lockout cooldown"
                        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                        icon: "󰌆"
                        title: I18n.t("guide.display.lockscreen.password_attempts.title", "Password attempts")
                        description: I18n.t("guide.display.lockscreen.password_attempts.desc", "Failed attempts before password entry is blocked for 30 seconds")

                        NumberSelector {
                            id: passwordAttemptsSelector
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            implicitWidth: rootObj.s(120)
                            implicitHeight: rootObj.s(32)
                            from: 1
                            to: 20
                            stepSize: 1
                            decimals: 0
                            value: displayLockscreenRoot.currentPasswordMaxAttempts
                            baseColor: ThemeBackend.surface0
                            accentColor: ThemeBackend.mauve
                            buttonColor: ThemeBackend.surface1
                            buttonTextColor: ThemeBackend.text
                            textColor: ThemeBackend.text
                            subTextColor: ThemeBackend.subtext0
                            borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            cornerRadius: ThemeBackend.borderRadius
                            fontFamily: ThemeBackend.fontFamily
                            fontPixelSize: rootObj.s(11)
                            onValueChanged: {
                                let v = Math.round(passwordAttemptsSelector.value);
                                if (!isNaN(v) && v > 0 && displayLockscreenRoot.currentPasswordMaxAttempts !== v) {
                                    displayLockscreenRoot.updateLockscreenSetting("passwordMaxAttempts", v);
                                }
                            }
                        }
                    },

                    SettingsRow {
                        visible: displayLockscreenRoot.fingerprintSupported
                        rootObj: displayLockscreenRoot.rootObj
                        settingId: "lockscreen_fingerprint_attempts"
                        searchKeywords: "lockscreen lock screen fingerprint biometric max attempts retries"
                        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                        icon: "󰈷"
                        title: I18n.t("guide.display.lockscreen.fingerprint_attempts.title", "Fingerprint attempts")
                        description: I18n.t("guide.display.lockscreen.fingerprint_attempts.desc", "Failed scans before the fingerprint reader is disabled until the next unlock")

                        NumberSelector {
                            id: fingerprintAttemptsSelector
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            implicitWidth: rootObj.s(120)
                            implicitHeight: rootObj.s(32)
                            from: 1
                            to: 20
                            stepSize: 1
                            decimals: 0
                            value: displayLockscreenRoot.currentFingerprintMaxAttempts
                            baseColor: ThemeBackend.surface0
                            accentColor: ThemeBackend.mauve
                            buttonColor: ThemeBackend.surface1
                            buttonTextColor: ThemeBackend.text
                            textColor: ThemeBackend.text
                            subTextColor: ThemeBackend.subtext0
                            borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            cornerRadius: ThemeBackend.borderRadius
                            fontFamily: ThemeBackend.fontFamily
                            fontPixelSize: rootObj.s(11)
                            onValueChanged: {
                                let v = Math.round(fingerprintAttemptsSelector.value);
                                if (!isNaN(v) && v > 0 && displayLockscreenRoot.currentFingerprintMaxAttempts !== v) {
                                    displayLockscreenRoot.updateLockscreenSetting("fingerprintMaxAttempts", v);
                                }
                            }
                        }
                    }
                ]
            }

            PluginCards { page: "lockscreen"; tab: displayLockscreenRoot }
        }
    }
