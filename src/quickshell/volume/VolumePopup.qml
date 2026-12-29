import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell.Services.Pipewire
import "../"
import "../reusables"
import "../bar/faces/christmas"

HostedPanel {
    id: window

    property bool _destroyed: false
    property int _lastTabIndex: 0

    function gotoTab(tabName) {
        if (!tabName) return;
        window.pluginTab = "";
        let t = tabName.toLowerCase();
        if (t === "output" || t === "outputs" || t === "sink" || t === "sinks") window.activeTab = "outputs";
        else if (t === "input" || t === "inputs" || t === "source" || t === "sources") window.activeTab = "inputs";
        else if (t === "app" || t === "apps" || t === "stream" || t === "streams") window.activeTab = "apps";
    }

    function startExit(onFinished) {
        introAnim.stop();
        exitCallback = onFinished;
        if (!window.visible) {
            window.finishExit();
            return;
        }
        exitAnim.restart();
    }

    function resetAndPlayIntro() {
        exitAnim.stop();
        introMain = 0;
        introHeader = 0;
        introContent = 0;
        introAnim.restart();
    }

    onVisibleChanged: {
        if (visible) {
            window.scheduleFocus();
            resetAndPlayIntro();
        } else {
            window.stopFocusTimer();
            introAnim.stop();
            exitAnim.stop();
            introMain = 0;
            introHeader = 0;
            introContent = 0;
            Qt.callLater(function() {
                if (!window._destroyed && !window.visible) gc();
            });
        }
    }

    Component.onCompleted: {
        if (visible) {
            window.scheduleFocus();
            resetAndPlayIntro();
        }
    }

    Component.onDestruction: {
        window._destroyed = true;
    }

    Shortcut {
        sequence: "Tab"
        enabled: window.visible
        onActivated: window.selectTab((window.activeTabIndex + 1) % (3 + window.pluginTabs.length))
    }

    property string activeTab: "outputs"
    property string pluginTab: ""
    readonly property var pluginTabs: PluginManager.additionsFor("volume.tab")
    readonly property int activeTabIndex: pluginTab === "" ? tabIndexOf(activeTab) : 3 + pluginTabs.findIndex(tab => tab.key === pluginTab)
    readonly property string activeKind: kindOf(activeTab)

    function tabIndexOf(tab) {
        return tab === "outputs" ? 0 : (tab === "inputs" ? 1 : 2);
    }

    function selectTab(index) {
        window.pluginTab = index < 3 ? "" : window.pluginTabs[index - 3].key;
        if (index < 3) window.activeTab = ["outputs", "inputs", "apps"][index];
    }

    function kindOf(tab) {
        return tab === "outputs" ? "output" : (tab === "inputs" ? "input" : "app");
    }

    function nodeInfo(node, kind) {
        return {
            "kind": kind,
            "id": node.id,
            "name": node.name || "",
            "label": kind === "app" ? Audio.getNodeAppName(node) : Audio.getNodeName(node),
            "detail": Audio.getNodeSubDesc(node),
            "volume": node.audio ? Math.round(node.audio.volume * 100) : 0,
            "muted": node.audio ? node.audio.muted : false,
            "isDefault": kind === "output" ? node.name === window.activeOutputName : (kind === "input" && node.name === window.activeInputName)
        };
    }

    onActiveTabIndexChanged: {
        let newIndex = window.activeTabIndex;
        if (bodyLoader.item) {
            bodyLoader.item.syncTabIndex(newIndex);
            bodyLoader.item.pokeGlass();
        }
        if (window._lastTabIndex !== newIndex) {
            window._lastTabIndex = newIndex;
            Sounds.playSfx("reusables/switch/sfx.wav");
        }
    }

    readonly property color tabColor: {
        if (activeTab === "outputs") return ThemeBackend.blue;
        if (activeTab === "inputs") return ThemeBackend.mauve;
        return ThemeBackend.green;
    }

    readonly property color festiveTabColor: {
        if (activeTab === "outputs") return Festive.green;
        if (activeTab === "inputs") return Festive.blue;
        return Festive.gold;
    }

    readonly property color displayTabColor: Festive.decorations ? festiveTabColor : tabColor
    readonly property color festiveTabInk: activeTab === "outputs" ? Festive.cream : Qt.darker(festiveTabColor, 3.8)
    readonly property color displayMuteColor: Festive.decorations ? Festive.red : ThemeBackend.red

    readonly property string activeOutputName: Audio.activeOutputName
    onActiveOutputNameChanged: {
        if (bodyLoader.item) bodyLoader.item.pokeGlass();
    }

    readonly property string activeInputName: {
        const source = Audio.defaultSource;
        return source && source.name ? source.name : "";
    }
    onActiveInputNameChanged: {
        if (bodyLoader.item) bodyLoader.item.pokeGlass();
    }

    readonly property PwNode activeNode: {
        if (window.activeTab === "inputs") {
            return Audio.effectiveSource;
        } else if (window.activeTab === "apps") {
            return Audio.apps.length > 0 ? Audio.apps[0] : null;
        } else {
            return Audio.effectiveSink;
        }
    }

    readonly property string activeName: {
        if (!activeNode) return I18n.t("volumepopup.no_device");
        if (activeTab === "apps") return Audio.getNodeAppName(activeNode);
        return Audio.getNodeName(activeNode);
    }

    readonly property string activeDesc: {
        if (!activeNode) return "";
        if (activeTab === "apps") return I18n.t("volumepopup.master_output_volume");
        return Audio.getNodeSubDesc(activeNode);
    }

    readonly property int activeVol: activeNode && activeNode.audio ? Math.round(activeNode.audio.volume * 100) : 0
    readonly property bool activeMute: activeNode && activeNode.audio ? activeNode.audio.muted : false

    readonly property string activeIcon: {
        if (!activeNode) return "󰓃";
        if (activeTab === "inputs") return "󰍬";
        if (activeTab === "apps") return "󰎆";
        let desc = (Audio.getNodeName(activeNode) || "").toLowerCase();
        if (desc.indexOf("headset") !== -1 || desc.indexOf("headphones") !== -1) return "󰋎";
        return "󰓃";
    }

    property real introMain: 0
    property real introHeader: 0
    property real introContent: 0

    ParallelAnimation {
        id: introAnim
        running: false
        NumberAnimation { target: window; property: "introMain"; from: 0; to: 1.0; duration: 800; easing.type: Easing.OutExpo }
        SequentialAnimation {
            PauseAnimation { duration: 100 }
            NumberAnimation { target: window; property: "introHeader"; from: 0; to: 1.0; duration: 700; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
        }
        SequentialAnimation {
            PauseAnimation { duration: 250 }
            NumberAnimation { target: window; property: "introContent"; from: 0; to: 1.0; duration: 800; easing.type: Easing.OutExpo }
        }
    }

    SequentialAnimation {
        id: exitAnim
        running: false
        ParallelAnimation {
            NumberAnimation { target: window; property: "introContent"; to: 0.0; duration: 150; easing.type: Easing.InCubic }
            SequentialAnimation {
                PauseAnimation { duration: 30 }
                NumberAnimation { target: window; property: "introHeader"; to: 0.0; duration: 160; easing.type: Easing.InBack }
            }
            SequentialAnimation {
                PauseAnimation { duration: 50 }
                NumberAnimation { target: window; property: "introMain"; to: 0.0; duration: 150; easing.type: Easing.InQuart }
            }
        }
        ScriptAction {
            script: window.finishExit()
        }
    }

    Loader {
        id: bodyLoader
        anchors.fill: parent
        active: window.visible
        sourceComponent: bodyComp
    }

    Component {
        id: bodyComp

        Item {
            id: bodyRoot
            anchors.fill: parent
            scale: 0.95 + (0.05 * window.introMain)
            opacity: window.introMain
            transform: Translate { y: window.s(20) * (1 - window.introMain) }

            function syncTabIndex(idx) {
                if (tabSwitch.currentIndex !== idx) {
                    tabSwitch.currentIndex = idx;
                }
            }

            function pokeGlass() {
                if (ThemeBackend.liquidGlass) bgBlur.pokeTrack();
            }

            Rectangle {
                id: panelRect
                readonly property Item glassBackdropItem: bgBlur
                anchors.fill: parent
                radius: ThemeBackend.borderRadius
                color: Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity)
                clip: true

                WallpaperBlur {
                    id: bgBlur
                    z: -1
                    anchors.fill: parent
                    surfaceEnabled: window.visible
                    topLeftRadius: parent.topLeftRadius
                    topRightRadius: parent.topRightRadius
                    bottomLeftRadius: parent.bottomLeftRadius
                    bottomRightRadius: parent.bottomRightRadius
                }

                Loader {
                    z: 0
                    anchors.fill: parent
                    active: Festive.decorations
                    sourceComponent: Component {
                        VolumeChristmasUnder {
                            popup: window
                        }
                    }
                }

                ColumnLayout {
                    z: 1
                    anchors.fill: parent
                    anchors.margins: window.s(18)
                    spacing: window.s(15)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: window.s(18)
                        opacity: window.introHeader
                        transform: Translate { y: window.s(25) * (1.0 - window.introHeader) }

                        Item {
                            id: coreSlot
                            Layout.preferredWidth: window.s(110)
                            Layout.preferredHeight: window.s(110)

                            property real pulseOp: 0.12
                            property real pulseSc: 1.008
                            property real haloSc: 1.0

                            function updatePulse() {
                                let t = Date.now() * 0.001;
                                if (!window.activeMute) {
                                    coreSlot.pulseOp = 0.12 + Math.sin(t * 2.5) * 0.05;
                                    coreSlot.pulseSc = 1.008 + Math.cos(t * 3.0) * 0.005;
                                }
                                if (!coreGlass.active) {
                                    coreSlot.haloSc = 1.0075 - 0.0075 * Math.cos(t * 1.5707963);
                                }
                            }

                            Timer {
                                interval: 60
                                running: window.visible && (!window.activeMute || !coreGlass.active)
                                repeat: true
                                onTriggered: coreSlot.updatePulse()
                            }

                            Component.onCompleted: updatePulse()

                            Loader {
                                z: -1
                                anchors.centerIn: parent
                                active: Festive.decorations
                                sourceComponent: Component {
                                    VolumeControlGlow {
                                        targetWidth: centralCore.width
                                        targetHeight: centralCore.height
                                        padX: window.s(36)
                                        padY: window.s(36)
                                        tintColor: window.activeMute
                                            ? Festive.red
                                            : Qt.tint(window.festiveTabColor, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.2))
                                        active: !window.activeMute && window.activeVol > 0
                                        running: window.visible
                                        peakAlpha: 0.32
                                        midAlpha: 0.14
                                    }
                                }
                            }

                            Rectangle {
                                anchors.centerIn: parent
                                width: parent.width + window.s(6)
                                height: width
                                radius: ThemeBackend.borderRadius
                                color: "transparent"
                                border.color: window.activeMute ? window.displayMuteColor : window.displayTabColor
                                border.width: window.s(1.5)
                                z: -2
                                visible: !window.activeMute
                                opacity: coreSlot.pulseOp
                                scale: coreSlot.pulseSc
                            }

                            Rectangle {
                                anchors.centerIn: parent
                                width: parent.width + window.s(10)
                                height: width
                                radius: ThemeBackend.borderRadius
                                color: window.activeMute ? window.displayMuteColor : window.displayTabColor
                                visible: !coreGlass.active
                                opacity: window.activeMute ? 0.15 : 0.06
                                scale: coreSlot.haloSc
                                z: -1
                                Behavior on color { ColorAnimation { duration: 250 } }
                            }

                            Loader {
                                z: -1
                                anchors.fill: centralCore
                                active: !coreGlass.active
                                sourceComponent: Component {
                                    MultiEffect {
                                        source: centralCore
                                        shadowEnabled: true
                                        shadowColor: "#000000"
                                        shadowOpacity: 0.5
                                        shadowBlur: 1.2
                                        shadowVerticalOffset: window.s(5)
                                    }
                                }
                            }

                            Rectangle {
                                id: centralCore
                                anchors.fill: parent
                                radius: ThemeBackend.borderRadius
                                color: coreGlass.active ? "transparent" : (Festive.decorations ? Qt.tint(ThemeBackend.base, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.10)) : ThemeBackend.base)
                                border.color: window.activeMute ? window.displayMuteColor : Qt.lighter(window.displayTabColor, 1.1)
                                border.width: (coreGlass.active || Festive.decorations) ? 0 : 2
                                clip: !coreGlass.active
                                Behavior on border.color { ColorAnimation { duration: 250 } }

                                property real orbWavePhase: 0.8
                                readonly property real orbFillLevel: Math.max(0.0, Math.min(1.0, window.activeVol / 100.0))
                                readonly property real orbWaveAmp: orbFillLevel < 0.99 ? (window.s(6) * Math.sin(orbFillLevel * Math.PI)) : 0
                                readonly property color orbColor1: window.activeMute ? Qt.lighter(window.displayMuteColor, 1.15) : Qt.lighter(window.displayTabColor, 1.15)
                                readonly property color orbColor2: window.activeMute ? window.displayMuteColor : window.displayTabColor

                                NumberAnimation {
                                    id: orbWaveAnim
                                    target: centralCore
                                    property: "orbWavePhase"
                                    running: window.visible && coreMa.containsMouse && window.activeVol > 0 && window.activeVol < 100
                                    loops: Animation.Infinite
                                    from: 0
                                    to: Math.PI * 2
                                    duration: 1200
                                }

                                GlassFill {
                                    id: coreGlass
                                    anchors.fill: parent
                                    radius: parent.radius
                                    tintColor: ThemeBackend.surface0
                                    tintAmount: 0.3
                                    shadow: 1
                                    press: coreMa.containsMouse ? 0.25 : 0
                                    Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                                }

                                Loader {
                                    anchors.fill: parent
                                    active: window.activeVol > 0 && !coreGlass.active
                                    sourceComponent: Component {
                                        FluidWave {
                                            radius: ThemeBackend.borderRadius
                                            fillLevel: centralCore.orbFillLevel
                                            waveAmp: centralCore.orbWaveAmp
                                            phase: centralCore.orbWavePhase
                                            vertical: 1.0
                                            color1: centralCore.orbColor1
                                            color2: centralCore.orbColor2
                                        }
                                    }
                                }

                                Loader {
                                    anchors.centerIn: parent
                                    width: parent.height
                                    height: parent.width
                                    active: coreGlass.active && window.activeVol > 0
                                    sourceComponent: Component {
                                        LiquidFill {
                                            rotation: -90
                                            radius: centralCore.radius
                                            fillLevel: centralCore.orbFillLevel
                                            waveAmp: centralCore.orbWaveAmp
                                            phase: centralCore.orbWavePhase
                                            color1: centralCore.orbColor1
                                            color2: centralCore.orbColor2
                                            bodyAlpha: 0.4
                                            property real lift: (centralCore.orbFillLevel > 0.001 && centralCore.orbFillLevel < 0.999) ? 1.0 : 0.0
                                            Behavior on lift { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                                            scale: 1.0 + 0.07 * lift
                                        }
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    width: parent.width * 0.85
                                    height: parent.height * 0.4
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    fontSizeMode: Text.Fit
                                    minimumPixelSize: window.s(8)
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Black
                                    font.pixelSize: window.s(26)
                                    color: window.activeMute ? window.displayMuteColor : ThemeBackend.text
                                    text: window.activeMute ? I18n.t("volumepopup.mute") : window.activeVol + "%"
                                    Behavior on color { ColorAnimation { duration: 250 } }
                                }

                                Loader {
                                    anchors.fill: parent
                                    active: window.activeVol > 0 && (!coreGlass.active || window.activeMute)
                                    sourceComponent: Component {
                                        WaveClip {
                                            radius: ThemeBackend.borderRadius
                                            fillLevel: centralCore.orbFillLevel
                                            waveAmp: centralCore.orbWaveAmp
                                            phase: centralCore.orbWavePhase
                                            vertical: true

                                            Text {
                                                width: centralCore.width * 0.85
                                                height: centralCore.height * 0.4
                                                x: (centralCore.width - width) / 2
                                                y: (centralCore.height - height) / 2
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                                fontSizeMode: Text.Fit
                                                minimumPixelSize: window.s(8)
                                                font.family: ThemeBackend.fontFamily
                                                font.weight: Font.Black
                                                font.pixelSize: window.s(26)
                                                color: coreGlass.active ? ThemeBackend.text : (Festive.decorations ? (window.activeMute ? Festive.cream : window.festiveTabInk) : ThemeBackend.crust)
                                                text: window.activeMute ? I18n.t("volumepopup.mute") : window.activeVol + "%"
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: coreMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (window.activeNode) {
                                            Audio.toggleMute(window.activeNode);
                                        }
                                    }
                                    onWheel: (wheel) => {
                                        if (!window.activeNode) return;
                                        let delta = wheel.angleDelta.y > 0 ? 5 : -5;
                                        let newVol = Math.max(0, Math.min(100, window.activeVol + delta));
                                        Audio.setVolumeAndUnmute(window.activeNode, newVol, false);
                                    }
                                }
                            }

                            Loader {
                                z: 5
                                anchors.fill: parent
                                active: Festive.decorations
                                sourceComponent: Component {
                                    VolumeCoreChristmasDecor {
                                        popup: window
                                        muted: window.activeMute
                                        hovered: coreMa.containsMouse
                                        volume: window.activeVol
                                        cornerRadius: centralCore.radius
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: window.s(10)

                            RowLayout {
                                spacing: window.s(6)

                                ColumnLayout {
                                    spacing: window.s(2)
                                    Text {
                                        Layout.fillWidth: true; elide: Text.ElideRight
                                        font.family: ThemeBackend.fontFamily; font.weight: Font.Black; font.pixelSize: window.s(17)
                                        color: ThemeBackend.text
                                        text: window.activeName
                                    }
                                    Text {
                                        Layout.fillWidth: true; elide: Text.ElideRight
                                        font.family: ThemeBackend.fontFamily; font.pixelSize: window.s(12)
                                        color: ThemeBackend.subtext0
                                        text: window.activeDesc
                                    }
                                }

                                Repeater {
                                    model: window.activeNode ? PluginManager.additionsFor("volume.header", window.activeKind).slice(0, 3) : []

                                    IconButton {
                                        required property var modelData

                                        Layout.alignment: Qt.AlignVCenter
                                        size: window.s(32)
                                        cornerRadius: window.s(8)
                                        buttonIcon: modelData.icon
                                        iconFontSize: window.s(15)
                                        accentColor: ThemeBackend.surface1
                                        textColor: ThemeBackend.text
                                        onClicked: PluginManager.runAddition(modelData, window.nodeInfo(window.activeNode, window.activeKind))
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.preferredHeight: window.s(20)
                                spacing: window.s(10)

                                IconButton {
                                    Layout.alignment: Qt.AlignVCenter
                                    size: window.s(26)
                                    cornerRadius: window.s(8)
                                    buttonIcon: window.activeMute || window.activeVol === 0 ? "󰖁" : (window.activeVol > 50 ? "󰕾" : "󰖀")
                                    iconFontSize: window.s(15)
                                    accentColor: ThemeBackend.surface1
                                    textColor: isHoveredOrHighlighted ? ThemeBackend.text : (window.activeMute ? ThemeBackend.overlay0 : ThemeBackend.subtext0)
                                    onClicked: Audio.toggleMute(window.activeNode)
                                }

                                Item {
                                    id: mainSliderSlot
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: window.s(16)
                                    Layout.alignment: Qt.AlignVCenter
                                    implicitWidth: mainVolSlider.implicitWidth
                                    implicitHeight: mainVolSlider.implicitHeight
                                    readonly property real cu: height > 0 ? height / 16 : 1

                                    Loader {
                                        anchors.centerIn: mainVolSlider
                                        active: Festive.decorations
                                        sourceComponent: Component {
                                            VolumeControlGlow {
                                                targetWidth: mainVolSlider.width
                                                targetHeight: mainVolSlider.height
                                                padX: 26 * mainSliderSlot.cu
                                                padY: 22 * mainSliderSlot.cu
                                                tintColor: window.activeMute
                                                    ? Festive.red
                                                    : Qt.tint(Festive.green, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.25))
                                                active: !window.activeMute && window.activeVol > 0
                                                running: window.visible
                                                peakAlpha: 0.36
                                                midAlpha: 0.16
                                            }
                                        }
                                    }

                                    Draggable {
                                        id: mainVolSlider
                                        anchors.fill: parent
                                        from: 0.0
                                        to: 100.0
                                        value: window.activeVol
                                        backgroundColor: Festive.decorations ? Qt.darker(Festive.red, 1.85) : ThemeBackend.surface1
                                        accentColor: window.activeMute
                                            ? (Festive.decorations ? Qt.darker(Festive.red, 1.45) : ThemeBackend.surface2)
                                            : (Festive.decorations ? Festive.green : window.tabColor)
                                        gradColor1: window.activeMute
                                            ? (Festive.decorations ? Qt.darker(Festive.red, 1.45) : ThemeBackend.surface2)
                                            : (Festive.decorations ? Festive.green : window.tabColor)
                                        gradColor2: window.activeMute
                                            ? (Festive.decorations ? Qt.darker(Festive.red, 1.35) : ThemeBackend.surface2)
                                            : (Festive.decorations ? Qt.lighter(Festive.green, 1.08) : Qt.lighter(window.tabColor, 1.05))
                                        gradColor3: window.activeMute
                                            ? (Festive.decorations ? Qt.darker(Festive.red, 1.25) : ThemeBackend.surface2)
                                            : (Festive.decorations ? Qt.lighter(Festive.green, 1.15) : Qt.lighter(window.tabColor, 1.10))
                                        cornerRadius: window.s(5)
                                        handleSize: window.s(18)

                                        handleColor: window.activeMute
                                            ? (Festive.decorations ? Festive.snowShade : ThemeBackend.overlay0)
                                            : (Festive.decorations ? Festive.cream : Qt.lighter(window.tabColor, 1.15))
                                        handleHoverColor: window.activeMute
                                            ? (Festive.decorations ? Festive.snow : ThemeBackend.subtext0)
                                            : (Festive.decorations ? Festive.snow : Qt.lighter(window.tabColor, 1.5))
                                        handleDragColor: window.activeMute
                                            ? (Festive.decorations ? Festive.snow : ThemeBackend.text)
                                            : (Festive.decorations ? Festive.gold : Qt.lighter(window.tabColor, 1.45))
                                        handleBorderColor: Qt.rgba(0, 0, 0, 0.2)

                                        onMoved: (val) => {
                                            let pct = Math.max(0, Math.min(100, Math.round(val)));
                                            Audio.setVolumeAndUnmute(window.activeNode, pct, false);
                                        }
                                    }

                                    Loader {
                                        anchors.fill: mainVolSlider
                                        active: Festive.decorations
                                        sourceComponent: Component {
                                            VolumeSliderChristmasDecor {
                                                popup: window
                                                slider: mainVolSlider
                                                stripeColor: Festive.red
                                                creamColor: Festive.cream
                                                muted: window.activeMute
                                            }
                                        }
                                    }
                                }

                                Text {
                                    Layout.preferredWidth: window.s(32)
                                    Layout.alignment: Qt.AlignVCenter
                                    font.family: ThemeBackend.fontFamily; font.weight: Font.Bold; font.pixelSize: window.s(11)
                                    color: ThemeBackend.subtext0
                                    text: window.activeVol + "%"
                                    horizontalAlignment: Text.AlignRight
                                }
                            }
                        }
                    }

                    Item {
                        id: tabSwitchSlot
                        Layout.fillWidth: true
                        Layout.preferredHeight: window.s(38)
                        implicitWidth: tabSwitch.implicitWidth
                        implicitHeight: tabSwitch.implicitHeight
                        opacity: window.introHeader
                        transform: Translate { y: window.s(15) * (1.0 - window.introHeader) }
                        readonly property real cu: height > 0 ? height / 38 : 1

                        Loader {
                            anchors.centerIn: tabSwitch
                            active: Festive.decorations
                            sourceComponent: Component {
                                VolumeControlGlow {
                                    targetWidth: tabSwitch.width
                                    targetHeight: tabSwitch.height
                                    padX: 34 * tabSwitchSlot.cu
                                    padY: 24 * tabSwitchSlot.cu
                                    tintColor: Qt.tint(window.festiveTabColor, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.2))
                                    active: true
                                    running: window.visible
                                    peakAlpha: 0.30
                                    midAlpha: 0.13
                                }
                            }
                        }

                        Switch {
                            id: tabSwitch
                            anchors.fill: parent
                            options: [I18n.t("volumepopup.tabs.outputs"), I18n.t("volumepopup.tabs.inputs"), I18n.t("volumepopup.tabs.streams")].concat(pluginTabsView.labels(1))
                            currentIndex: window.activeTabIndex
                            cornerRadius: ThemeBackend.borderRadius
                            baseColor: Festive.decorations
                                ? Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.14))
                                : ThemeBackend.surface0
                            accentColor: window.displayTabColor
                            textColor: ThemeBackend.subtext0
                            activeTextColor: Festive.decorations ? window.festiveTabInk : ThemeBackend.crust
                            fontPixelSize: window.s(12)

                            onValueChanged: function(index, value) {
                                window._lastTabIndex = index;
                                window.selectTab(index);
                            }
                        }

                        Loader {
                            anchors.fill: tabSwitch
                            active: Festive.decorations
                            sourceComponent: Component {
                                FestivePillDecor {
                                    radius: tabSwitch.cornerRadius
                                    u: tabSwitchSlot.cu
                                    compact: false
                                    active: true
                                    running: window.visible
                                    mirrored: I18n.rtl
                                    seed: 37
                                    bulbColor: window.festiveTabColor
                                    bulbPeriod: 1250
                                    idleRing: 0.42
                                    activeRing: 0.62
                                    showHolly: true
                                    showGarland: false
                                    showHat: false
                                    showSparkle: false
                                }
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        opacity: window.introContent
                        transform: Translate { y: window.s(15) * (1.0 - window.introContent) }

                        PluginTabs {
                            id: pluginTabsView
                            anchors.fill: parent
                            place: "volume.tab"
                            current: window.pluginTab
                            shown: window.visible
                            onCurrentLost: window.selectTab(window.tabIndexOf(window.activeTab))
                        }

                        ListView {
                            id: contentList
                            enabled: window.pluginTab === ""
                            opacity: enabled ? 1.0 : 0.0
                            visible: opacity > 0.001
                            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                            readonly property string tab: window.activeTab
                            readonly property string outputName: window.activeOutputName
                            readonly property string inputName: window.activeInputName
                            anchors.fill: parent
                            spacing: window.s(10)
                            clip: true
                            cacheBuffer: Math.round(window.s(120))
                            boundsBehavior: Flickable.StopAtBounds

                            onContentYChanged: bodyRoot.pokeGlass()

                            add: Transition {
                                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 400; easing.type: Easing.OutQuint }
                                NumberAnimation { property: "scale"; from: 0.9; to: 1; duration: 400; easing.type: Easing.OutBack }
                            }
                            displaced: Transition {
                                SpringAnimation { property: "y"; spring: 3; damping: 0.2; mass: 0.2 }
                            }

                            model: window.activeTab === "outputs" ? Audio.outputs : (window.activeTab === "inputs" ? Audio.inputs : Audio.apps)

                            Item {
                                width: contentList.width; height: contentList.height
                                visible: contentList.count === 0
                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: window.s(8)
                                    Text { Layout.alignment: Qt.AlignHCenter; font.family: ThemeBackend.iconFont; font.pixelSize: window.s(28); color: ThemeBackend.surface2; text: "󰖁" }
                                    Text { Layout.alignment: Qt.AlignHCenter; font.family: ThemeBackend.fontFamily; font.pixelSize: window.s(13); color: ThemeBackend.overlay0; text: I18n.t("volumepopup.no_active_streams") }
                                }
                            }

                            Component {
                                id: delegateControlsComp

                                RowLayout {
                                    id: controlsRow
                                    readonly property var row: parent ? parent.row : null
                                    spacing: window.s(10)
                                    opacity: (row && row.isLoaded && row.hadActiveOnce) ? 0.0 : 1.0
                                    Behavior on opacity { NumberAnimation { duration: 250 } }

                                    Component.onCompleted: {
                                        if (opacity < 1.0) opacity = 1.0;
                                    }

                                    IconButton {
                                        Layout.alignment: Qt.AlignVCenter
                                        size: window.s(24)
                                        cornerRadius: window.s(8)
                                        buttonIcon: (!controlsRow.row || controlsRow.row.nodeMute || controlsRow.row.nodeVol === 0) ? "󰖁" : (controlsRow.row.nodeVol > 50 ? "󰕾" : "󰖀")
                                        iconFontSize: window.s(14)
                                        accentColor: ThemeBackend.surface1
                                        textColor: isHoveredOrHighlighted ? ThemeBackend.text : ((controlsRow.row && controlsRow.row.nodeMute) ? ThemeBackend.overlay0 : ThemeBackend.subtext0)
                                        onClicked: if (controlsRow.row) Audio.toggleMute(controlsRow.row.node)
                                    }

                                    Draggable {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: window.s(16)
                                        Layout.alignment: Qt.AlignVCenter
                                        from: 0.0
                                        to: 100.0
                                        value: controlsRow.row ? controlsRow.row.nodeVol : 0
                                        backgroundColor: ThemeBackend.surface1
                                        accentColor: (controlsRow.row && controlsRow.row.nodeMute) ? ThemeBackend.surface2 : window.displayTabColor
                                        gradColor1: (controlsRow.row && controlsRow.row.nodeMute) ? ThemeBackend.surface2 : window.displayTabColor
                                        gradColor2: (controlsRow.row && controlsRow.row.nodeMute) ? ThemeBackend.surface2 : Qt.lighter(window.displayTabColor, 1.05)
                                        gradColor3: (controlsRow.row && controlsRow.row.nodeMute) ? ThemeBackend.surface2 : Qt.lighter(window.displayTabColor, 1.10)
                                        cornerRadius: window.s(5)
                                        handleSize: window.s(18)

                                        handleColor: (controlsRow.row && controlsRow.row.nodeMute) ? ThemeBackend.overlay0 : Qt.lighter(window.displayTabColor, 1.15)
                                        handleHoverColor: (controlsRow.row && controlsRow.row.nodeMute) ? ThemeBackend.subtext0 : Qt.lighter(window.displayTabColor, 1.5)
                                        handleDragColor: (controlsRow.row && controlsRow.row.nodeMute) ? ThemeBackend.text : Qt.lighter(window.displayTabColor, 1.45)
                                        handleBorderColor: Qt.rgba(0, 0, 0, 0.2)

                                        onMoved: (val) => {
                                            if (!controlsRow.row) return;
                                            let pct = Math.max(0, Math.min(100, Math.round(val)));
                                            Audio.setVolumeAndUnmute(controlsRow.row.node, pct, false);
                                        }
                                    }

                                    Text {
                                        Layout.preferredWidth: window.s(30)
                                        Layout.alignment: Qt.AlignVCenter
                                        font.family: ThemeBackend.fontFamily; font.weight: Font.Bold; font.pixelSize: window.s(11)
                                        color: ThemeBackend.subtext0
                                        text: (controlsRow.row ? controlsRow.row.nodeVol : 0) + "%"
                                        horizontalAlignment: Text.AlignRight
                                    }
                                }
                            }

                            Component {
                                id: festivePillDecorComp

                                FestivePillDecor {
                                    readonly property var row: parent ? parent.row : null
                                    radius: row ? row.radius : 0
                                    u: window.s(0.95)
                                    compact: true
                                    active: true
                                    running: window.visible
                                    mirrored: I18n.rtl
                                    seed: 53
                                    bulbColor: Festive.gold
                                    bulbPeriod: 1350
                                    idleRing: 0.4
                                    activeRing: 0.55
                                    showHolly: false
                                    showGarland: false
                                    showHat: false
                                    showSparkle: true
                                }
                            }

                            delegate: Rectangle {
                                id: delegateRoot
                                width: contentList.width

                                readonly property PwNode node: modelData
                                readonly property bool isActiveNode: !!ListView.view && (ListView.view.tab === "outputs" ? (!!node && node.name === ListView.view.outputName) : (ListView.view.tab === "inputs" ? (!!node && node.name === ListView.view.inputName) : false))
                                readonly property int nodeVol: node && node.audio ? Math.round(node.audio.volume * 100) : 0
                                readonly property bool nodeMute: node && node.audio ? node.audio.muted : false
                                readonly property string nodeDesc: !!ListView.view && ListView.view.tab === "apps" ? Audio.getNodeAppName(node) : Audio.getNodeName(node)
                                readonly property string nodeNameStr: Audio.getNodeSubDesc(node)

                                property bool isLoaded: false
                                property bool hadActiveOnce: isActiveNode
                                onIsActiveNodeChanged: if (isActiveNode) hadActiveOnce = true

                                Timer {
                                    id: delegateEntranceTimer
                                    running: true
                                    interval: 40 + (index * 40)
                                    onTriggered: delegateRoot.isLoaded = true
                                }

                                height: isActiveNode ? window.s(52) : window.s(88)
                                Behavior on height { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }

                                opacity: isLoaded ? 1.0 : 0.0
                                transform: Translate { y: isLoaded ? 0 : window.s(12) }
                                Behavior on opacity { NumberAnimation { duration: 500; easing.type: Easing.OutQuint } }

                                radius: Math.min(ThemeBackend.borderRadius, window.s(24))

                                property bool isHovered: cardMa.containsMouse && !isActiveNode

                                color: delegateGlass.active
                                    ? "transparent"
                                    : (isActiveNode
                                        ? window.displayTabColor
                                        : (Festive.decorations
                                            ? Qt.tint(isHovered ? ThemeBackend.surface1 : ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, isHovered ? 0.12 : 0.08))
                                            : (isHovered ? ThemeBackend.surface1 : ThemeBackend.surface0)))
                                Behavior on color { ColorAnimation { duration: 250 } }

                                GlassFill {
                                    id: delegateGlass
                                    anchors.fill: parent
                                    radius: parent.radius
                                    tintColor: delegateRoot.isActiveNode ? window.displayTabColor : ThemeBackend.surface0
                                    tintAmount: delegateRoot.isActiveNode ? 0.55 : 0.3
                                    press: delegateRoot.isHovered ? 0.25 : 0
                                    Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                                    Behavior on tintAmount { NumberAnimation { duration: 250 } }
                                }

                                MouseArea {
                                    id: cardMa
                                    anchors.fill: parent
                                    hoverEnabled: window.activeTab !== "apps"
                                    cursorShape: window.activeTab !== "apps" ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: {
                                        if (window.activeTab !== "apps" && !delegateRoot.isActiveNode) {
                                            if (window.activeTab === "outputs") Audio.setDefaultOutput(delegateRoot.node);
                                            else if (window.activeTab === "inputs") Audio.setDefaultInput(delegateRoot.node);
                                        }
                                    }
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: window.s(12)
                                    anchors.rightMargin: window.s(12)
                                    anchors.topMargin: window.s(10)
                                    anchors.bottomMargin: isActiveNode ? window.s(10) : window.s(12)
                                    spacing: window.s(10)

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: window.s(10)

                                        Text {
                                            font.family: ThemeBackend.iconFont; font.pixelSize: window.s(18)
                                            color: isActiveNode && !delegateGlass.active ? (Festive.decorations ? window.festiveTabInk : ThemeBackend.crust) : ThemeBackend.text
                                            Behavior on color { ColorAnimation { duration: 250 } }
                                            text: {
                                                if (window.activeTab === "inputs") return "󰍬";
                                                if (window.activeTab === "apps") return "󰎆";
                                                let d = delegateRoot.nodeDesc.toLowerCase();
                                                if (d.indexOf("headset") !== -1 || d.indexOf("headphones") !== -1) return "󰋎";
                                                return "󰓃";
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: window.s(2)
                                            Text {
                                                Layout.fillWidth: true; elide: Text.ElideRight
                                                font.family: ThemeBackend.fontFamily; font.weight: Font.Bold; font.pixelSize: window.s(13)
                                                color: isActiveNode && !delegateGlass.active ? (Festive.decorations ? window.festiveTabInk : ThemeBackend.crust) : ThemeBackend.text
                                                text: delegateRoot.nodeDesc
                                            }
                                            Text {
                                                Layout.fillWidth: true; elide: Text.ElideRight
                                                font.family: ThemeBackend.fontFamily; font.pixelSize: window.s(10.5)
                                                color: isActiveNode && !delegateGlass.active ? (Festive.decorations ? Qt.alpha(window.festiveTabInk, 0.82) : Qt.darker(ThemeBackend.crust, 1.5)) : ThemeBackend.subtext0
                                                text: isActiveNode ? I18n.t("volumepopup.active_default") : delegateRoot.nodeNameStr
                                            }
                                        }

                                        Repeater {
                                            model: PluginManager.additionsFor("volume.item", window.activeKind).slice(0, 3)

                                            IconButton {
                                                required property var modelData

                                                Layout.alignment: Qt.AlignVCenter
                                                size: window.s(28)
                                                cornerRadius: window.s(8)
                                                buttonIcon: modelData.icon
                                                iconFontSize: window.s(14)
                                                accentColor: delegateRoot.isActiveNode ? Qt.alpha(ThemeBackend.crust, 0.15) : ThemeBackend.surface1
                                                textColor: delegateRoot.isActiveNode && !delegateGlass.active ? (Festive.decorations ? window.festiveTabInk : ThemeBackend.crust) : ThemeBackend.text
                                                onClicked: PluginManager.runAddition(modelData, window.nodeInfo(delegateRoot.node, window.activeKind))
                                            }
                                        }
                                    }

                                    Loader {
                                        readonly property var row: delegateRoot
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: window.s(20)
                                        Layout.minimumHeight: item ? item.implicitHeight : 0
                                        visible: !delegateRoot.isActiveNode
                                        active: !delegateRoot.isActiveNode
                                        sourceComponent: delegateControlsComp
                                    }
                                }

                                Loader {
                                    z: 5
                                    anchors.fill: parent
                                    readonly property var row: delegateRoot
                                    active: Festive.decorations && delegateRoot.isActiveNode
                                    sourceComponent: festivePillDecorComp
                                }
                            }
                        }
                    }
                }

                Loader {
                    z: 20
                    anchors.fill: parent
                    active: Festive.decorations
                    sourceComponent: Component {
                        VolumeChristmasOver {
                            popup: window
                        }
                    }
                }
            }
        }
    }
}
