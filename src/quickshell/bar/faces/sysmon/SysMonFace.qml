import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import "../../../reusables"
import "../../../"
import "../../"

BarFaceBase {
    id: root

    property string circleStyle: String(readSetting("sysmonStyle", "sysmon.style", "wave"))
    readonly property bool isText: circleStyle === "text"
    readonly property bool isChristmas: circleStyle === "christmas"
    readonly property bool useSineWave: circleStyle !== "circle"
    property real lineThickness: Number(readSetting("sysmonLineThickness", "sysmon.lineThickness", 2))
    readonly property bool christmasRunning: !isText && isChristmas && isSysVisible && root.visible && barShown && (!barWindow || (barWindow.visible !== false && barWindow.isStartupReady !== false))

    property var activeStats: {
        if (widget && widget !== root && widget.sysmonStats !== undefined) return widget.sysmonStats;
        if (module && module.sysmonStats !== undefined) return module.sysmonStats;
        let dummy = configRevision;
        if (Config.rawSettings && Config.rawSettings.bar) {
            let bs = Config.rawSettings.bar;
            if (Array.isArray(bs.sysmonStats)) return bs.sysmonStats;
            if (bs.sysmon && Array.isArray(bs.sysmon.stats)) return bs.sysmon.stats;
            if (bs.sysmonShowCpu !== undefined || bs.sysmonShowGpu !== undefined || bs.sysmonShowRam !== undefined || bs.sysmonShowTemp !== undefined || bs.sysmonShowDisk !== undefined) {
                let stats = [];
                if (bs.sysmonShowCpu !== false) stats.push("cpu");
                if (bs.sysmonShowGpu === true) stats.push("gpu");
                if (bs.sysmonShowRam !== false) stats.push("ram");
                if (bs.sysmonShowTemp !== false) stats.push("temp");
                if (bs.sysmonShowDisk === true) stats.push("disk");
                return stats;
            }
        }
        return ["cpu", "gpu", "ram", "temp"];
    }

    property bool showLayout: (!barWindow || isPreview) ? true : false
    property int circleSize: {
        let base = s(isCompact ? 22 : 28);
        if (!isChristmas || isVertical || height <= 0) return base;
        return Math.min(base, Math.floor((height - s(2)) / 1.2));
    }

    property bool isSysVisible: moduleActive && showLayout
    property color basePrimary: themeAccent("sysmon")

    SubscriptionGate {
        target: SysData
        wanted: root.isSysVisible
    }

    readonly property real layoutLength: isText
        ? (isVertical ? textVertLayout.implicitHeight : textHorizLayout.implicitWidth)
        : (isVertical ? sysLayout.implicitHeight : sysLayout.implicitWidth)
    property real targetLength: (moduleActive && layoutLength > 0) ? (layoutLength + s(isCompact ? (isText ? 10 : 8) : (isText ? 14 : 10))) : 0
    property bool isFaceVisible: showLayout && targetLength > 0

    function syncImplicitSize() {
        let cross = module ? module.thickness : (parent ? (isVertical ? parent.width : parent.height) : 0);
        implicitWidth = isVertical ? cross : targetLength;
        implicitHeight = isVertical ? targetLength : cross;
    }

    onTargetLengthChanged: syncImplicitSize()
    onIsVerticalChanged: syncImplicitSize()
    onModuleChanged: syncImplicitSize()
    onParentChanged: syncImplicitSize()

    Component.onCompleted: Qt.callLater(root.syncImplicitSize)

    Timer {
        running: root.moduleActive && barWindow && barWindow.isStartupReady && barWindow.isDataReady && !root.showLayout
        interval: 100
        onTriggered: root.showLayout = true
    }

    transform: Translate {
        x: (root.isVertical || root.showLayout) ? 0 : root.s(60)
        y: (!root.isVertical || root.showLayout) ? 0 : root.s(60)
        Behavior on x { NumberAnimation { duration: 800; easing.type: Easing.OutQuint } }
        Behavior on y { NumberAnimation { duration: 800; easing.type: Easing.OutQuint } }
    }

    component SysMonCircle: Rectangle {
        id: circleRoot
        property real value: 0
        property string textVal: ""
        property string icon: ""
        property color accentColor: root.basePrimary
        property bool showText: textVal !== ""
        property bool useSineWave: root.useSineWave
        property int sparkleIndex: 0
        property bool initAnimTrigger: (!barWindow || root.isPreview)

        readonly property real targetValue: initAnimTrigger ? value : 0
        property real animValue: 0

        function isSettled() {
            return Math.abs(targetValue - animValue) * Math.PI * root.circleSize < 0.05;
        }

        NumberAnimation {
            id: valueAnim
            target: circleRoot
            property: "animValue"
            duration: 600
            easing.type: Easing.OutQuint
        }

        onTargetValueChanged: {
            valueAnim.stop();
            if (isSettled()) {
                animValue = targetValue;
                return;
            }
            valueAnim.to = targetValue;
            valueAnim.start();
        }

        onAnimValueChanged: {
            if (valueAnim.running && isSettled()) valueAnim.complete();
        }

        Component.onCompleted: {
            valueAnim.stop();
            animValue = targetValue;
        }

        property real fillRatio: Math.max(0.0, Math.min(1.0, isNaN(animValue) ? 0.0 : animValue))

        implicitWidth: root.circleSize
        implicitHeight: root.circleSize
        width: implicitWidth
        height: implicitHeight
        radius: width / 2
        color: "transparent"

        Timer {
            running: root.moduleActive && root.showLayout && !initAnimTrigger
            interval: 150
            onTriggered: initAnimTrigger = true
        }

        opacity: initAnimTrigger ? 1.0 : 0.0
        transform: [
            Rotation {
                origin.x: circleRoot.width / 2
                origin.y: baubleLoader.item ? baubleLoader.item.pivotY : 0
                angle: baubleLoader.item ? baubleLoader.item.swing : 0
            },
            Translate {
                x: (!root.isVertical || initAnimTrigger) ? 0 : root.s(15)
                y: (root.isVertical || initAnimTrigger) ? 0 : root.s(15)
                Behavior on x { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } }
                Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } }
            }
        ]
        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

        Loader {
            id: baubleLoader
            active: root.isChristmas
            anchors.fill: parent
            sourceComponent: Component {
                SysMonBauble {
                    value: circleRoot.fillRatio
                    u: root.s(root.isCompact ? 0.8 : 1)
                    running: root.christmasRunning
                    sparkleOffset: (circleRoot.sparkleIndex * 1300) % 3900
                    sparkleDelay: 3800
                }
            }
        }

        ShaderEffect {
            id: circleGauge
            visible: !root.isChristmas
            anchors.fill: parent

            property vector2d itemSize: Qt.vector2d(width, height)
            property real fillRatio: circleRoot.fillRatio
            property real strokeWidth: root.lineThickness * root.s(100) / 100
            property real useSineWave: circleRoot.useSineWave ? 1.0 : 0.0
            property color accentColor: circleRoot.accentColor
            property vector4d params: Qt.vector4d(root.s(0.9), 0.0, 0.0, 0.0)

            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/gauges/circular_wave_gauge.frag.qsb"
        }

        Text {
            anchors.centerIn: parent
            text: circleRoot.showText ? circleRoot.textVal : circleRoot.icon
            font.pixelSize: Math.round(circleRoot.showText
                ? root.s(root.isCompact ? 7.5 : 9)
                : root.s(root.isCompact ? 9 : 11))
            font.bold: circleRoot.showText
            font.family: circleRoot.showText
                ? ((ThemeBackend.fontFamily !== undefined && ThemeBackend.fontFamily !== "") ? ThemeBackend.fontFamily : "sans-serif")
                : ThemeBackend.iconFont
            color: (ThemeBackend.text !== undefined && ThemeBackend.text !== "") ? ThemeBackend.text : "#ffffff"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    AxisFlow {
        id: sysLayout
        visible: !root.isText
        vertical: root.isVertical
        anchors.centerIn: parent
        anchors.verticalCenterOffset: (root.isChristmas && !root.isVertical) ? root.circleSize * 0.1 : 0
        spacing: root.s(root.isCompact ? 5 : 6)
        property int circleSize: root.circleSize

        Repeater {
            model: root.activeStats

            SysMonCircle {
                readonly property string statType: modelData
                sparkleIndex: index
                value: {
                    if (statType === "cpu") return isNaN(SysData.cpu) ? 0 : SysData.cpu / 100.0;
                    if (statType === "gpu") return isNaN(SysData.gpu) ? 0 : SysData.gpu / 100.0;
                    if (statType === "ram") return isNaN(SysData.ramPercent) ? 0 : SysData.ramPercent / 100.0;
                    if (statType === "temp") return isNaN(SysData.temp) ? 0 : Math.max(0, Math.min(1, SysData.temp / 100.0));
                    if (statType === "disk") return isNaN(SysData.diskPercent) ? 0 : SysData.diskPercent / 100.0;
                    return 0;
                }
                textVal: {
                    if (statType === "temp") return isNaN(SysData.temp) ? "0" : Math.round(SysData.temp).toString();
                    return "";
                }
                icon: {
                    if (statType === "cpu") return String.fromCodePoint(0xF035B);
                    if (statType === "gpu") return String.fromCodePoint(0xF08AE);
                    if (statType === "ram") return String.fromCodePoint(0xF035C);
                    if (statType === "temp") return String.fromCodePoint(0xF050F);
                    if (statType === "disk") return String.fromCodePoint(0xF0A0);
                    return "";
                }
                accentColor: {
                    if (statType === "cpu") return Qt.tint(root.basePrimary, Qt.rgba(1.0, 0.22, 0.22, 0.25));
                    if (statType === "gpu") return Qt.tint(root.basePrimary, Qt.rgba(0.20, 0.85, 0.55, 0.28));
                    if (statType === "ram") return Qt.lighter(root.basePrimary, 1.15);
                    if (statType === "temp") return Qt.darker(root.basePrimary, 1.15);
                    if (statType === "disk") return Qt.darker(root.basePrimary, 1.35);
                    return root.basePrimary;
                }
            }
        }
    }
    function statRawNumber(statType) {
        if (statType === "cpu") return isNaN(SysData.cpu) ? 0 : Math.round(SysData.cpu);
        if (statType === "gpu") return isNaN(SysData.gpu) ? 0 : Math.round(SysData.gpu);
        if (statType === "ram") return isNaN(SysData.ramPercent) ? 0 : Math.round(SysData.ramPercent);
        if (statType === "temp") return isNaN(SysData.temp) ? 0 : Math.round(SysData.temp);
        if (statType === "disk") return isNaN(SysData.diskPercent) ? 0 : Math.round(SysData.diskPercent);
        return 0;
    }

    function statShortLabel(statType, shortMode) {
        if (statType === "cpu") return shortMode ? "C" : "CPU";
        if (statType === "gpu") return shortMode ? "G" : "GPU";
        if (statType === "ram") return shortMode ? "R" : "RAM";
        if (statType === "temp") return shortMode ? "T" : "TMP";
        if (statType === "disk") return shortMode ? "D" : "DSK";
        return statType.toUpperCase();
    }

    function statFormattedValue(statType) {
        let v = statRawNumber(statType);
        if (statType === "temp") return v + "°";
        return (v < 10 ? "0" : "") + v + "%";
    }

    function statDotColor(statType) {
        let v = statRawNumber(statType);
        let hi = statType === "temp" ? 78 : 70;
        let mid = statType === "temp" ? 60 : 45;
        if (v >= hi) return ThemeBackend.red;
        if (v >= mid) return ThemeBackend.peach;
        return ThemeBackend.green;
    }

    Item {
        id: textStatsContainer
        visible: root.isText
        anchors.centerIn: parent
        implicitWidth: root.isVertical ? textVertLayout.implicitWidth : textHorizLayout.implicitWidth
        implicitHeight: root.isVertical ? textVertLayout.implicitHeight : textHorizLayout.implicitHeight

        Row {
            id: textHorizLayout
            visible: !root.isVertical
            anchors.centerIn: parent
            spacing: root.s(root.isCompact ? 5 : 7)

            Repeater {
                model: root.activeStats
                delegate: Row {
                    readonly property string statType: modelData
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.s(root.isCompact ? 3 : 4)

                    Rectangle {
                        visible: index > 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: 1
                        height: root.s(9)
                        color: Qt.alpha(ThemeBackend.surface2, 0.45)
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.s(4)
                        height: root.s(4)
                        radius: root.s(2)
                        color: root.statDotColor(statType)
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.statShortLabel(statType, false)
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(root.isCompact ? 9 : 10)
                        font.bold: true
                        color: ThemeBackend.subtext0
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.statFormattedValue(statType)
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(root.isCompact ? 10 : 11)
                        font.bold: true
                        color: root.statRawNumber(statType) >= (statType === "temp" ? 78 : 70) ? ThemeBackend.red : ThemeBackend.text
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }
                }
            }
        }

        Column {
            id: textVertLayout
            visible: root.isVertical
            anchors.centerIn: parent
            spacing: root.s(root.isCompact ? 2 : 4)

            Repeater {
                model: root.activeStats
                delegate: Row {
                    readonly property string statType: modelData
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: root.s(2)

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.s(3)
                        height: root.s(3)
                        radius: root.s(1.5)
                        color: root.statDotColor(statType)
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.statShortLabel(statType, true) + " " + root.statRawNumber(statType) + (statType === "temp" ? "°" : "%")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(root.isCompact ? 8 : 9)
                        font.bold: true
                        color: ThemeBackend.text
                    }
                }
            }
        }
    }


    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        enabled: !root.isPreview
        onClicked: {
            FloatingController.showSystemUsage(root.barWindow ? root.barWindow.screen : null);
        }
    }
}
