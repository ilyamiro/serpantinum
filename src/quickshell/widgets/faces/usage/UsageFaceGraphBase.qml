import QtQuick
import "../../../reusables"
import "../../../"

Item {
    id: root
    anchors.fill: parent

    property bool previewMode: false
    property real surfaceOpacity: 1.0
    property string type: ""
    property string metric: type !== "" ? type : "cpu"

    property real minWidth: 100
    property real minHeight: 70
    property real maxWidth: 600
    property real maxHeight: 400
    property real minAspect: 0.6
    property real maxAspect: 3.0
    property bool isRound: false

    property bool compactMode: root.height < Scaler.s(100) || root.width < Scaler.s(140)
    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode
    readonly property real cardRadius: root.compactMode ? Scaler.s(Math.max(0, ThemeBackend.clampedBorderRadius - 2)) : Scaler.s(ThemeBackend.clampedBorderRadius)
    readonly property int decorSeed: root.metric === "ram" ? 227 : (root.metric === "temp" ? 257 : 211)

    property real updatesPerMinute: 30
    readonly property int sampleInterval: Math.max(1, Math.min(10, Math.round(60 / Math.max(1, root.updatesPerMinute))))
    readonly property var track: historyGate.active ? SysData.historyFor(root.sampleInterval) : null

    SubscriptionGate {
        id: historyGate
        target: SysData
        acquire: "acquireHistory"
        release: "releaseHistory"
        acquireArg: root.sampleInterval
        wanted: root.visible && !root.previewMode
    }

    function lastOf(list) {
        return list && list.length > 0 ? list[list.length - 1] : 0;
    }

    readonly property var samples: {
        if (!root.track) return [];
        if (root.metric === "gpu") return root.track.gpu || [];
        if (root.metric === "ram") return root.track.ramPercent || [];
        if (root.metric === "temp") return root.track.temp || [];
        return root.track.cpu || [];
    }

    readonly property var statsSamples: {
        if (!root.track) return [];
        if (root.metric === "ram") return root.track.ramGb || [];
        return root.samples;
    }

    readonly property real rawDisplay: root.lastOf(root.statsSamples)
    property real animDisplay: 0

    function formatDisplay(v) {
        if (root.metric === "ram") return v.toFixed(1) + "G";
        if (root.metric === "temp") return Math.round(v) + "°";
        return Math.round(v) + "%";
    }

    NumberAnimation {
        id: displayAnim
        target: root
        property: "animDisplay"
        duration: 800
        easing.type: Easing.OutQuint
    }

    onRawDisplayChanged: {
        displayAnim.stop();
        if (!root.visible || root.formatDisplay(root.animDisplay) === root.formatDisplay(root.rawDisplay)) {
            root.animDisplay = root.rawDisplay;
            return;
        }
        displayAnim.from = root.animDisplay;
        displayAnim.to = root.rawDisplay;
        displayAnim.start();
    }

    onAnimDisplayChanged: {
        if (displayAnim.running && root.formatDisplay(root.animDisplay) === root.formatDisplay(root.rawDisplay))
            displayAnim.complete();
    }

    Component.onCompleted: root.animDisplay = root.rawDisplay

    readonly property color metricColor: {
        if (Festive.decorations) {
            if (root.metric === "ram") return Festive.blue;
            if (root.metric === "temp") return Festive.red;
            return Festive.green;
        }
        if (root.metric === "ram") return Qt.lighter(ThemeBackend.mauve, 1.15);
        if (root.metric === "temp") return ThemeBackend.mauve;
        return Qt.lighter(ThemeBackend.mauve, 1.35);
    }

    readonly property string metricTitle: {
        if (root.metric === "gpu") return I18n.t("quickactions.systemusage.gpu", "GPU");
        if (root.metric === "ram") return I18n.t("quickactions.systemusage.ram");
        if (root.metric === "temp") return I18n.t("quickactions.systemusage.temp");
        return I18n.t("quickactions.systemusage.cpu");
    }

    readonly property string metricValueText: root.formatDisplay(root.animDisplay)

    SystemUsageGraph {
        anchors.fill: parent
        blurred: true
        bgOpacity: ThemeBackend.elementOpacity
        surfaceOpacity: root.surfaceOpacity
        history: root.samples.map(v => v / 100)
        statsSource: root.statsSamples
        formatValue: root.metric === "ram"
            ? (v => v.toFixed(1) + "G")
            : (root.metric === "temp" ? (v => Math.round(v) + "°") : (v => Math.round(v) + "%"))
        lineColor: root.metricColor
        title: root.metricTitle
        valueText: root.metricValueText
        sampleInterval: root.sampleInterval * 1000
        isLive: root.visible && !root.previewMode
        compact: root.compactMode
        scaleFunc: Scaler.s
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: 10
        sourceComponent: UsageCardChristmasDecor {
            running: root.christmasRunning
            cardRadius: root.cardRadius
            compact: root.compactMode
            mode: "graph"
            seed: root.decorSeed
        }
    }
}
