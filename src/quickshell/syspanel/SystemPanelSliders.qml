import QtQuick
import QtQuick.Layouts
import Quickshell
import "../"
import "../reusables"

Rectangle {
    id: slidersBox
    required property var panel
    property alias volumeSlider: volSlider
    property alias brightnessSlider: briSlider

    Timer {
        id: volSyncDelay
        interval: 800
        repeat: false
        onTriggered: panel.isDraggingVol = false
    }

    Timer {
        id: briSyncDelay
        interval: 800
        repeat: false
        onTriggered: panel.isDraggingBri = false
    }

    Layout.fillWidth: true
    Layout.preferredHeight: slidersCol.implicitHeight + panel.s(20)
    Layout.maximumHeight: slidersCol.implicitHeight + panel.s(20)
    radius: panel.boxRadius
    color: slidersGlass.active ? "transparent" : ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.04))
    opacity: panel.introSliders
    transform: Translate { x: (panel.isLeftAnchored ? -panel.rowSlideDistance : panel.rowSlideDistance) * (1.0 - panel.introSliders) }

    GlassFill {
        id: slidersGlass
        anchors.fill: parent
        radius: parent.radius
        tintColor: ThemeBackend.surface0
        tintAmount: 0.3
    }

    ColumnLayout {
        id: slidersCol
        anchors.fill: parent
        anchors.margins: panel.s(12)
        spacing: panel.s(6)

        RowLayout {
            Layout.fillWidth: true
            spacing: panel.s(10)

            IconButton {
                Layout.alignment: Qt.AlignVCenter
                size: panel.s(26)
                cornerRadius: panel.s(8)
                buttonIcon: panel.sysMuted || panel.sysVolume === 0 ? "󰖁" : (panel.sysVolume > 50 ? "󰕾" : "󰖀")
                iconFontSize: panel.s(15)
                accentColor: ThemeBackend.surface1
                textColor: isHoveredOrHighlighted ? ThemeBackend.text : (panel.sysMuted ? ThemeBackend.overlay0 : panel.volColor)
                onClicked: {
                    if (Audio.effectiveSink) {
                        Audio.toggleMute(Audio.effectiveSink);
                    }
                }
            }

            Item {
                id: volSliderSlot
                Layout.fillWidth: true
                implicitWidth: volSlider.implicitWidth
                implicitHeight: volSlider.implicitHeight

                Loader {
                    anchors.fill: parent
                    active: Festive.decorations && slidersBox.panel.visible
                    sourceComponent: Component {
                        SystemPanelControlGlow {
                            panel: slidersBox.panel
                            tint: slidersBox.panel.sysMuted ? Festive.red : Qt.tint(Festive.green, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.25))
                            active: !slidersBox.panel.sysMuted && slidersBox.panel.sysVolume > 0
                            u: volSlider.height > 0 ? volSlider.height / 18 : 1
                            spreadX: 28
                            spreadY: 18
                        }
                    }
                }

                Draggable {
                    id: volSlider
                    anchors.fill: parent
                    implicitHeight: panel.s(18)
                    from: 0.0
                    to: 100.0
                    stepSize: 1.0
                    showValueBubble: true
                    valueFormatter: function(v) { return Math.round(v) }
                    value: panel.sysVolume
                    backgroundColor: Festive.decorations ? Qt.darker(Festive.red, 1.75) : ThemeBackend.surface1
                    accentColor: Festive.decorations ? (panel.sysMuted ? Qt.darker(Festive.red, 1.45) : Festive.green) : (panel.sysMuted ? ThemeBackend.surface2 : panel.volColor)
                    gradColor1: Festive.decorations ? (panel.sysMuted ? Qt.darker(Festive.red, 1.45) : Festive.green) : (panel.sysMuted ? ThemeBackend.surface2 : panel.volColor)
                    gradColor2: Festive.decorations ? (panel.sysMuted ? Qt.darker(Festive.red, 1.45) : Qt.lighter(Festive.green, 1.05)) : (panel.sysMuted ? ThemeBackend.surface2 : Qt.lighter(panel.volColor, 1.05))
                    gradColor3: Festive.decorations ? (panel.sysMuted ? Qt.darker(Festive.red, 1.45) : Qt.lighter(Festive.green, 1.10)) : (panel.sysMuted ? ThemeBackend.surface2 : Qt.lighter(panel.volColor, 1.10))
                    cornerRadius: panel.s(6)
                    handleSize: panel.s(22)

                    handleColor: Festive.decorations ? Festive.cream : (panel.sysMuted ? ThemeBackend.overlay0 : Qt.lighter(panel.volColor, 1.15))
                    handleHoverColor: Festive.decorations ? Festive.cream : (panel.sysMuted ? ThemeBackend.subtext0 : Qt.lighter(panel.volColor, 1.5))
                    handleDragColor: Festive.decorations ? Festive.cream : (panel.sysMuted ? ThemeBackend.text : Qt.lighter(panel.volColor, 1.45))
                    handleBorderColor: Qt.rgba(0, 0, 0, 0.2)

                    onDragStarted: {
                        volSyncDelay.stop();
                        panel.isDraggingVol = true;
                    }
                    onDragFinished: {
                        Audio.flushVolume();
                        volSyncDelay.restart();
                    }
                    onMoved: (val) => {
                        let pct = Math.max(0, Math.min(100, Math.round(val)));
                        volSlider.value = pct;
                        if (Audio.effectiveSink) {
                            Audio.setVolumeAndUnmute(Audio.effectiveSink, pct, true);
                        }
                    }
                }

                Loader {
                    anchors.fill: parent
                    active: Festive.decorations && slidersBox.panel.visible
                    sourceComponent: Component {
                        SystemPanelSliderChristmasDecor {
                            panel: slidersBox.panel
                            slider: volSlider
                            stripeColor: Festive.red
                            creamColor: Festive.cream
                            muted: slidersBox.panel.sysMuted
                            showHolly: true
                            seed: 71
                        }
                    }
                }
            }
        }

        RowLayout {
            visible: Brightness.available
            Layout.fillWidth: true
            spacing: panel.s(10)

            IconButton {
                Layout.alignment: Qt.AlignVCenter
                size: panel.s(26)
                cornerRadius: panel.s(8)
                buttonIcon: panel.sysBrightness > 66 ? "󰃠" : (panel.sysBrightness > 33 ? "󰃟" : "󰃞")
                iconFontSize: panel.s(15)
                accentColor: ThemeBackend.surface1
                textColor: isHoveredOrHighlighted ? ThemeBackend.text : panel.briColor
                onClicked: {
                    Brightness.toggle();
                }
            }

            Item {
                id: briSliderSlot
                Layout.fillWidth: true
                implicitWidth: briSlider.implicitWidth
                implicitHeight: briSlider.implicitHeight

                Loader {
                    anchors.fill: parent
                    active: Festive.decorations && slidersBox.panel.visible
                    sourceComponent: Component {
                        SystemPanelControlGlow {
                            panel: slidersBox.panel
                            tint: Festive.gold
                            active: slidersBox.panel.sysBrightness > 0
                            u: briSlider.height > 0 ? briSlider.height / 18 : 1
                            spreadX: 28
                            spreadY: 18
                        }
                    }
                }

                Draggable {
                    id: briSlider
                    anchors.fill: parent
                    implicitHeight: panel.s(18)
                    from: 0.0
                    to: 100.0
                    stepSize: 1.0
                    showValueBubble: true
                    valueFormatter: function(v) { return Math.round(v) }
                    value: panel.sysBrightness
                    backgroundColor: Festive.decorations ? Qt.darker(Festive.red, 1.75) : ThemeBackend.surface1
                    accentColor: Festive.decorations ? Festive.gold : panel.briColor
                    gradColor1: Festive.decorations ? Festive.gold : panel.briColor
                    gradColor2: Festive.decorations ? Qt.lighter(Festive.gold, 1.05) : Qt.lighter(panel.briColor, 1.05)
                    gradColor3: Festive.decorations ? Qt.lighter(Festive.gold, 1.10) : Qt.lighter(panel.briColor, 1.10)
                    cornerRadius: panel.s(6)
                    handleSize: panel.s(22)

                    handleColor: Festive.decorations ? Festive.cream : Qt.lighter(panel.briColor, 1.15)
                    handleHoverColor: Festive.decorations ? Festive.cream : Qt.lighter(panel.briColor, 1.3)
                    handleDragColor: Festive.decorations ? Festive.cream : Qt.lighter(panel.briColor, 1.45)
                    handleBorderColor: Qt.rgba(0, 0, 0, 0.2)

                    onDragStarted: {
                        briSyncDelay.stop();
                        panel.isDraggingBri = true;
                    }
                    onDragFinished: {
                        Brightness.flush();
                        briSyncDelay.restart();
                    }
                    onMoved: (val) => {
                        let pct = Math.max(0, Math.min(100, Math.round(val)));
                        briSlider.value = pct;
                        Brightness.set(pct);
                    }
                }

                Loader {
                    anchors.fill: parent
                    active: Festive.decorations && slidersBox.panel.visible
                    sourceComponent: Component {
                        SystemPanelSliderChristmasDecor {
                            panel: slidersBox.panel
                            slider: briSlider
                            stripeColor: Festive.gold
                            creamColor: Festive.cream
                            showHolly: false
                            seed: 79
                        }
                    }
                }
            }
        }

        Repeater {
            model: pluginSliders.ready

            SystemPanelPluginSlider {
                required property var modelData
                required property int index

                panel: slidersBox.panel
                entry: modelData.entry
                source: modelData.item
                seed: index
            }
        }
    }

    PluginParts {
        id: pluginSliders
        place: "system.slider"
        shown: slidersBox.panel.visible
    }
}
