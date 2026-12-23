import QtQuick
import Quickshell
import "../../../reusables"
import "../../../"
import "../christmas"

Item {
    id: root
    anchors.fill: parent

    property bool previewMode: false

    property real minWidth: 90
    property real minHeight: 90
    property real maxWidth: 600
    property real maxHeight: 600
    property real minAspect: 0.5
    property real maxAspect: 2.0
    property bool isRound: false

    property bool sineWave: true
    property real lineThickness: 8

    property bool compactMode: Math.min(root.height, root.width) < Scaler.s(110)

    SubscriptionGate {
        target: ScreenTime
        wanted: root.visible && !root.previewMode
    }

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode

    readonly property int totalSeconds: ScreenTime.totalSeconds
    readonly property int goalSeconds: ScreenTime.dailyLimitSeconds
    readonly property bool hasGoal: ScreenTime.hasDailyLimit
    readonly property real ratio: ScreenTime.progressRatio
    readonly property bool overLimit: hasGoal && ratio >= 1

    property real animTotal: totalSeconds
    Behavior on animTotal { enabled: root.visible && !root.previewMode; NumberAnimation { duration: 800; easing.type: Easing.OutQuint } }

    property real shownRatio: ScreenTime.clampedProgress
    Behavior on shownRatio { enabled: root.visible && !root.previewMode; NumberAnimation { duration: 800; easing.type: Easing.OutQuint } }

    property color tone: {
        if (Festive.decorations) {
            if (hasGoal && ratio >= 1) return Festive.red;
            if (hasGoal && ratio >= 0.85) return Festive.gold;
            return Festive.green;
        }
        if (hasGoal && ratio >= 1) return ThemeBackend.red;
        if (hasGoal && ratio >= 0.85) return ThemeBackend.yellow;
        return ThemeBackend.mauve;
    }
    Behavior on tone { enabled: root.visible && !root.previewMode; ColorAnimation { duration: 300 } }

    readonly property string valueText: {
        let s = Math.max(0, Math.round(root.animTotal));
        let h = Math.floor(s / 3600);
        let m = Math.floor((s % 3600) / 60);
        if (root.compactMode && h > 0) return h + ":" + String(m).padStart(2, "0");
        return ScreenTime.formatTime(s);
    }

    readonly property string subtitleText: {
        if (root.hasGoal) return Math.round(Math.max(0, root.ratio) * 100) + "%";
        return I18n.t("guide.wellbeing.today");
    }

    SystemUsageCircle {
        anchors.fill: parent
        value: root.shownRatio
        accentColor: root.tone
        icon: String.fromCodePoint(0xF0379)
        iconColor: root.tone
        title: root.subtitleText
        valueText: root.valueText
        useSineWave: root.sineWave
        lineThickness: root.lineThickness
        isLive: root.visible
        compact: root.compactMode
        scaleFunc: Scaler.s
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: 10
        sourceComponent: WidgetBaubleAccent {
            anchors.fill: parent
            diameter: Math.min(width, height)
            running: root.christmasRunning
            showCap: true
            showCandyRing: root.overLimit
            ringOpacity: 0.5
            showHolly: true
            showSparkle: true
            mirrored: I18n.rtl
            seed: 461
        }
    }
}
