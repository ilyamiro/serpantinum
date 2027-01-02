import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../reusables"
import "../../../"

Item {
    id: root
    anchors.fill: parent

    property bool previewMode: false
    property bool previewDemo: false

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode

    property real minWidth: 50
    property real minHeight: 50
    property real maxWidth: 99999
    property real maxHeight: 99999
    property real minAspect: 0
    property real maxAspect: 99999

    property bool isVisVisible: visible && !previewMode

    SubscriptionGate {
        id: spectrumGate
        target: Spectrum
        acquire: "registerConsumer"
        release: "unregisterConsumer"
        wanted: root.isVisVisible
    }

    property real barSpacing: Scaler.s(4)
    property real minBarWidth: Scaler.s(6)
    property int activeBars: Math.max(4, Math.min(128, Math.floor((width + barSpacing) / (minBarWidth + barSpacing))))

    Visualizer {
        id: vis
        anchors.fill: parent
        active: spectrumGate.active || root.previewDemo
        previewDemo: root.previewDemo
        count: root.activeBars
        spacing: root.barSpacing
        maxLength: height * 0.96
        minLength: Scaler.s(3)
        radiusRatio: 0.35
        opacityBase: 0.3
        opacityRange: 0.7
        edgeFade: true
        color: Festive.decorations ? Festive.red : ThemeBackend.mauve
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: 5
        sourceComponent: VisualizerChristmasDecor {
            currentLevels: vis.currentLevels
            levelCount: vis.levelCount
            spacing: vis.spacing
            maxLength: vis.maxLength
            minLength: vis.minLength
            radiusRatio: vis.radiusRatio
            edgeFade: vis.edgeFade
            continuous: false
            running: root.christmasRunning
        }
    }
}
