import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Effects
import "../"
import "../reusables"

MusicEqualizerState {
    id: popupRoot
    visible: false
    focus: true

    property alias maskRectOuter: borderLayer.maskRectOuter
    property alias chargeAnim: borderLayer.chargeAnim
    property alias bottomSectionSwitch: bottomHeader.bottomSectionSwitch
    readonly property var balanceSlider: audioViewLoader.item ? audioViewLoader.item.balanceSlider : null
    property real liveBalance: Number(eqData && eqData.balance !== undefined ? eqData.balance : 0)
    property bool _destroyed: false
    property alias toAudioAnim: toAudioAnim
    property alias toEqAnim: toEqAnim
    property alias toLyricsAnim: toLyricsAnim
    property alias lyricsPickerPopup: lyricsPickerPopup

    onEqDataChanged: {
        if (!balanceSlider || !balanceSlider.pressed) {
            let b = Number(eqData && eqData.balance !== undefined ? eqData.balance : 0);
            if (!isNaN(b)) liveBalance = b;
        }
    }

    function startExit(onFinished) {
        introAnim.stop();
        chargeAnim.stop();
        exitCallback = onFinished;
        exitAnim.restart();
    }

    function resetAndPlayIntro() {
        exitAnim.stop();
        introMain = 0;
        introCover = 0;
        introText = 0;
        introControls = 0;
        introSeparator = 0;
        introEqHeader = 0;
        introEqSliders = 0;
        introPresets = 0;
        maskRectOuter.drawProgress = 0;
        introAnim.restart();
        chargeAnim.restart();
        if (bottomSectionSwitch.currentIndex === 1) playAudioIntro();
    }

    property string pluginTab: ""
    readonly property var pluginTabs: PluginManager.additionsFor("music.tab")

    onPluginTabsChanged: {
        if (pluginTab === "") return;
        let index = pluginTabs.findIndex(tab => tab.key === pluginTab);
        bottomSectionSwitch.currentIndex = index < 0 ? 0 : 3 + index;
    }

    readonly property bool lyricsWanted: popupRoot.active && (bottomSectionSwitch.currentIndex === 2)

    SubscriptionGate {
        target: Lyrics
        wanted: popupRoot.lyricsWanted
    }

    function updateLyricsSubscription() {
        Lyrics.customPlayer = popupRoot.lyricsWanted ? popupRoot.targetPlayer : null;
    }

    onLyricsWantedChanged: updateLyricsSubscription()

    Shortcut {
        sequence: "Tab"
        enabled: popupRoot.active
        onActivated: {
            bottomSectionSwitch.currentIndex = (bottomSectionSwitch.currentIndex + 1) % bottomSectionSwitch.options.length;
        }
    }

    Shortcut {
        sequence: "Backtab"
        enabled: popupRoot.active
        onActivated: {
            bottomSectionSwitch.currentIndex = (bottomSectionSwitch.currentIndex + bottomSectionSwitch.options.length - 1) % bottomSectionSwitch.options.length;
        }
    }

    onActiveChanged: {
        updateLyricsSubscription();
        if (active) {
            forceActiveFocus();
            resetAndPlayIntro();
            triggerLocalArtFetch();
        } else {
            exitAnim.stop();
            if (lyricsPickerPopup.visible || lyricsPickerPopup.opened) {
                lyricsPickerPopup.closePicker();
            }
            if (popupRoot.eqData && popupRoot.eqData.pending) {
                popupRoot.restoreLastSavedEqualizer();
            }
            Qt.callLater(function() {
                if (!popupRoot._destroyed && !popupRoot.active) gc();
            });
        }
    }

    Component.onCompleted: {
        if (popupRoot.eqData) {
            popupRoot.savedEqData = Object.assign({}, popupRoot.eqData);
        }
        if (active) {
            forceActiveFocus();
            resetAndPlayIntro();
            triggerLocalArtFetch();
            updateLyricsSubscription();
        }
    }

    Component.onDestruction: {
        _destroyed = true;
        Lyrics.customPlayer = null;
    }

    Text {
        id: eqMeasureText
        visible: false
        text: popupRoot.eqData && popupRoot.eqData.pending ? (I18n.t("music.eq.apply")) : (I18n.t("music.eq.saved"))
        font.family: ThemeBackend.fontFamily
        font.pixelSize: popupRoot.s(11.5)
        font.bold: true
    }

    Text {
        id: lyricsMeasureText
        visible: false
        text: I18n.t("music.select_local_file", "Select file")
        font.family: ThemeBackend.fontFamily
        font.pixelSize: popupRoot.s(11.5)
        font.bold: true
    }

    Text {
        id: resetMeasureText
        visible: false
        text: I18n.t("music.audio.reset", "Reset")
        font.family: ThemeBackend.fontFamily
        font.pixelSize: popupRoot.s(11.5)
        font.bold: true
    }

    Text {
        id: testMeasureText
        visible: false
        text: popupRoot.audioTestRunning
            ? (I18n.t("music.audio.stop_test", "Stop"))
            : (I18n.t("music.audio.test", "Test"))
        font.family: ThemeBackend.fontFamily
        font.pixelSize: popupRoot.s(11.5)
        font.bold: true
    }

    Text {
        id: dynamicMeasureText
        visible: false
        text: I18n.t("music.eq.dynamic", "Dynamic")
        font.family: ThemeBackend.fontFamily
        font.pixelSize: popupRoot.s(11.5)
        font.bold: true
    }

    property real actionBtnMorph: 0.0
    property real audioHeaderProgress: 0.0
    property real presetSlideProgress: 0.0

    readonly property real eqActionBtnWidth: Math.max(popupRoot.s(68), eqMeasureText.implicitWidth + popupRoot.s(26))
    readonly property real audioActionBtnWidth: Math.max(popupRoot.s(84), resetMeasureText.implicitWidth + popupRoot.s(46))
    readonly property real audioTestBtnWidth: Math.max(popupRoot.s(64), Math.min(popupRoot.s(82), testMeasureText.implicitWidth + popupRoot.s(34)))
    readonly property real dynamicEqBtnWidth: Math.max(popupRoot.s(96), dynamicMeasureText.implicitWidth + popupRoot.s(56))
    readonly property real lyricsActionBtnWidth: Math.max(popupRoot.s(116), lyricsMeasureText.implicitWidth + popupRoot.s(44))
    readonly property real actionBtnCurrentWidth: actionBtnMorph <= 1.0
        ? eqActionBtnWidth + (audioActionBtnWidth - eqActionBtnWidth) * actionBtnMorph
        : audioActionBtnWidth + (lyricsActionBtnWidth - audioActionBtnWidth) * (actionBtnMorph - 1.0)

    ParallelAnimation {
        id: toLyricsAnim
        running: false
        NumberAnimation {
            target: popupRoot
            property: "actionBtnMorph"
            to: 2.0
            duration: 400
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: popupRoot
            property: "presetSlideProgress"
            to: 1.0
            duration: 400
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: popupRoot
            property: "audioHeaderProgress"
            to: 0.0
            duration: 250
            easing.type: Easing.OutCubic
        }
    }

    ParallelAnimation {
        id: toAudioAnim
        running: false
        NumberAnimation {
            target: popupRoot
            property: "actionBtnMorph"
            to: 1.0
            duration: 400
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: popupRoot
            property: "presetSlideProgress"
            to: 1.0
            duration: 400
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: popupRoot
            property: "audioHeaderProgress"
            to: 1.0
            duration: 250
            easing.type: Easing.OutCubic
        }
    }

    ParallelAnimation {
        id: toEqAnim
        running: false
        NumberAnimation {
            target: popupRoot
            property: "actionBtnMorph"
            to: 0.0
            duration: 400
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: popupRoot
            property: "presetSlideProgress"
            to: 0.0
            duration: 400
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: popupRoot
            property: "audioHeaderProgress"
            to: 0.0
            duration: 250
            easing.type: Easing.OutCubic
        }
    }

    onTargetPlayerChanged: {
        if (targetPlayer) currentLivePosition = targetPlayer.position;
        triggerLocalArtFetch();
        updateLyricsSubscription();
    }

    property real introMain: 0
    property real introCover: 0
    property real introText: 0
    property real introControls: 0
    property real introSeparator: 0
    property real introEqHeader: 0
    property real introEqSliders: 0
    property real introPresets: 0
    property real audioIntroBalance: 0
    property real audioIntroFlags: 0
    property real audioIntroDynamics: 0

    ParallelAnimation {
        id: audioIntroAnim
        running: false

        NumberAnimation { target: popupRoot; property: "audioIntroBalance"; from: 0; to: 1.0; duration: 560; easing.type: Easing.OutQuart }

        SequentialAnimation {
            PauseAnimation { duration: 70 }
            NumberAnimation { target: popupRoot; property: "audioIntroFlags"; from: 0; to: 1.0; duration: 560; easing.type: Easing.OutQuart }
        }

        SequentialAnimation {
            PauseAnimation { duration: 150 }
            NumberAnimation { target: popupRoot; property: "audioIntroDynamics"; from: 0; to: 1.0; duration: 560; easing.type: Easing.OutQuart }
        }
    }

    function playAudioIntro() {
        audioIntroBalance = 0;
        audioIntroFlags = 0;
        audioIntroDynamics = 0;
        audioIntroAnim.restart();
    }

    ParallelAnimation {
        id: introAnim
        running: false

        NumberAnimation { target: popupRoot; property: "introMain"; from: 0; to: 1.0; duration: 760; easing.type: Easing.OutQuart }

        SequentialAnimation {
            PauseAnimation { duration: 70 }
            NumberAnimation { target: popupRoot; property: "introCover"; from: 0; to: 1.0; duration: 810; easing.type: Easing.OutBack; easing.overshoot: 1.0 }
        }

        SequentialAnimation {
            PauseAnimation { duration: 150 }
            NumberAnimation { target: popupRoot; property: "introText"; from: 0; to: 1.0; duration: 760; easing.type: Easing.OutQuart }
        }

        SequentialAnimation {
            PauseAnimation { duration: 230 }
            NumberAnimation { target: popupRoot; property: "introControls"; from: 0; to: 1.0; duration: 760; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
        }

        SequentialAnimation {
            PauseAnimation { duration: 310 }
            NumberAnimation { target: popupRoot; property: "introSeparator"; from: 0; to: 1.0; duration: 660; easing.type: Easing.OutQuart }
        }

        SequentialAnimation {
            PauseAnimation { duration: 370 }
            NumberAnimation { target: popupRoot; property: "introEqHeader"; from: 0; to: 1.0; duration: 710; easing.type: Easing.OutQuart }
        }

        SequentialAnimation {
            PauseAnimation { duration: 430 }
            NumberAnimation { target: popupRoot; property: "introEqSliders"; from: 0; to: 1.0; duration: 860; easing.type: Easing.OutExpo }
        }

        SequentialAnimation {
            PauseAnimation { duration: 550 }
            NumberAnimation { target: popupRoot; property: "introPresets"; from: 0; to: 1.0; duration: 810; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
        }
    }

    SequentialAnimation {
        id: exitAnim
        running: false
        ParallelAnimation {
            NumberAnimation { target: popupRoot; property: "introPresets"; to: 0.0; duration: 130; easing.type: Easing.InBack }
            NumberAnimation { target: popupRoot; property: "introEqSliders"; to: 0.0; duration: 150; easing.type: Easing.InExpo }
            SequentialAnimation {
                PauseAnimation { duration: 30 }
                NumberAnimation { target: popupRoot; property: "introEqHeader"; to: 0.0; duration: 130; easing.type: Easing.InCubic }
                NumberAnimation { target: popupRoot; property: "introSeparator"; to: 0.0; duration: 130; easing.type: Easing.InCubic }
            }
            SequentialAnimation {
                PauseAnimation { duration: 50 }
                NumberAnimation { target: popupRoot; property: "introControls"; to: 0.0; duration: 150; easing.type: Easing.InBack }
                NumberAnimation { target: popupRoot; property: "introText"; to: 0.0; duration: 150; easing.type: Easing.InCubic }
                NumberAnimation { target: popupRoot; property: "introCover"; to: 0.0; duration: 150; easing.type: Easing.InBack }
            }
            SequentialAnimation {
                PauseAnimation { duration: 70 }
                NumberAnimation { target: popupRoot; property: "introMain"; to: 0.0; duration: 170; easing.type: Easing.InQuart }
            }
        }
        ScriptAction {
            script: popupRoot.finishExit()
        }
    }

    LyricsPicker {
        id: lyricsPickerPopup
        targetScreen: (popupRoot.Window && popupRoot.Window.window) ? popupRoot.Window.window.screen : null
        onLyricsSelected: function(filePath, fileName) {
            Lyrics.loadLocalLyricsFile(filePath);
        }
    }

    Item {
        id: mainWrapper
        anchors.fill: parent
        
        scale: 0.92 + (0.08 * popupRoot.introMain)
        opacity: popupRoot.introMain
        transform: Translate { y: popupRoot.s(12) * (1 - popupRoot.introMain) }
        onScaleChanged: if (ThemeBackend.liquidGlass && popupRoot.active) bgBlur.pokeTrack()

        MusicBorder {
            id: borderLayer
            root: popupRoot
        }

        Rectangle {
            id: innerBg
            anchors.fill: parent
            anchors.margins: ThemeBackend.liquidGlass ? 0 : popupRoot.s(3)
            color: Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity)
            radius: ThemeBackend.borderRadius
            readonly property Item glassBackdropItem: bgBlur

            WallpaperBlur {
                id: bgBlur
                z: -1
                anchors.fill: parent
                radius: parent.radius
                surfaceEnabled: popupRoot.active
            }

            Loader {
                id: bgEffectsLoader
                anchors.fill: parent
                active: popupRoot.active && ThemeBackend.elementOpacity >= 0.999
                sourceComponent: Component {
                    Item {
                        anchors.fill: parent

                        Rectangle {
                            id: innerBgMask
                            anchors.fill: parent
                            radius: ThemeBackend.borderRadius
                            visible: false
                            layer.enabled: true
                        }

                        Item {
                            id: bgEffectsLayer
                            anchors.fill: parent

                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: innerBgMask
                            }

                            MusicBlurCrossfader {
                                root: popupRoot
                            }
                        }
                    }
                }
            }

            Loader {
                z: 0
                anchors.fill: parent
                active: Festive.decorations && popupRoot.active
                sourceComponent: Component {
                    MusicChristmasUnder {
                        root: popupRoot
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: popupRoot.s(18)
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: popupRoot.s(224)
                    spacing: popupRoot.s(16)

                    MusicCover {
                        root: popupRoot
                    }

                    MusicTrackControls {
                        root: popupRoot
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: popupRoot.s(2)
                    Layout.topMargin: popupRoot.s(16)
                    Layout.bottomMargin: popupRoot.s(16)
                    color: Festive.decorations ? "transparent" : "#1AFFFFFF"
                    radius: popupRoot.s(1)

                    opacity: popupRoot.introSeparator
                    transform: Translate { y: popupRoot.s(12) * (1 - popupRoot.introSeparator) }

                    Loader {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: Math.max(2, popupRoot.s(2.4))
                        active: Festive.decorations && popupRoot.active
                        sourceComponent: Component {
                            FestiveCandyFrame {
                                enabled: false
                                opacity: 0.55
                                radius: height / 2
                                step: Math.max(6, height * 3.5)
                                stripeColor: Festive.red
                                creamColor: Festive.cream
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: popupRoot.s(12)

                    MusicBottomHeader {
                        id: bottomHeader
                        root: popupRoot
                    }

                    Item {
                        id: bottomViewsContainer
                        Layout.fillWidth: true
                        Layout.preferredHeight: popupRoot.s(235)

                        Item {
                            id: eqViewSlot
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width
                            x: popupRoot.bottomSectionSwitch.currentIndex === 0 ? 0 : -parent.width - popupRoot.s(24)
                            opacity: popupRoot.bottomSectionSwitch.currentIndex === 0 ? 1.0 : 0.0
                            visible: opacity > 0.0
                            onXChanged: if (ThemeBackend.liquidGlass && popupRoot.active) bgBlur.pokeTrack()

                            Behavior on x { NumberAnimation { duration: 400; easing.type: Easing.OutQuart } }
                            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                            Loader {
                                id: eqViewLoader
                                anchors.fill: parent
                                active: popupRoot.active && (popupRoot.bottomSectionSwitch.currentIndex === 0 || eqViewSlot.opacity > 0.001)
                                sourceComponent: Component {
                                    MusicEqView {
                                        root: popupRoot
                                    }
                                }
                            }
                        }

                        Item {
                            id: audioViewSlot
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width
                            x: {
                                if (popupRoot.bottomSectionSwitch.currentIndex === 1) return 0;
                                return popupRoot.bottomSectionSwitch.currentIndex < 1 ? parent.width + popupRoot.s(24) : -parent.width - popupRoot.s(24);
                            }
                            opacity: popupRoot.bottomSectionSwitch.currentIndex === 1 ? 1.0 : 0.0
                            visible: opacity > 0.0
                            clip: true
                            onXChanged: if (ThemeBackend.liquidGlass && popupRoot.active) bgBlur.pokeTrack()

                            Behavior on x { NumberAnimation { duration: 400; easing.type: Easing.OutQuart } }
                            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                            Loader {
                                id: audioViewLoader
                                anchors.fill: parent
                                active: popupRoot.active && (popupRoot.bottomSectionSwitch.currentIndex === 1 || audioViewSlot.opacity > 0.001)
                                sourceComponent: Component {
                                    MusicAudioView {
                                        root: popupRoot
                                    }
                                }
                            }
                        }

                        Item {
                            id: lyricsViewSlot
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width
                            x: {
                                if (popupRoot.bottomSectionSwitch.currentIndex === 2) return 0;
                                return popupRoot.bottomSectionSwitch.currentIndex < 2 ? parent.width + popupRoot.s(24) : -parent.width - popupRoot.s(24);
                            }
                            opacity: popupRoot.bottomSectionSwitch.currentIndex === 2 ? 1.0 : 0.0
                            visible: opacity > 0.0
                            clip: true
                            onXChanged: if (ThemeBackend.liquidGlass && popupRoot.active) bgBlur.pokeTrack()

                            Behavior on x { NumberAnimation { duration: 400; easing.type: Easing.OutQuart } }
                            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                            Loader {
                                id: lyricsViewLoader
                                anchors.fill: parent
                                active: popupRoot.active && (popupRoot.bottomSectionSwitch.currentIndex === 2 || lyricsViewSlot.opacity > 0.001)
                                sourceComponent: Component {
                                    MusicLyricsView {
                                        root: popupRoot
                                    }
                                }
                            }
                        }

                        PluginTabs {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width
                            x: popupRoot.pluginTab !== "" ? 0 : parent.width + popupRoot.s(24)
                            place: "music.tab"
                            current: popupRoot.pluginTab
                            shown: popupRoot.active
                            clip: true
                            onXChanged: if (ThemeBackend.liquidGlass && popupRoot.active) bgBlur.pokeTrack()

                            Behavior on x { NumberAnimation { duration: 400; easing.type: Easing.OutQuart } }
                        }
                    }
                }
            }
        }

        Loader {
            z: 200
            anchors.fill: parent
            active: Festive.decorations && popupRoot.active
            sourceComponent: Component {
                MusicChristmasOver {
                    root: popupRoot
                }
            }
        }
    }
}
