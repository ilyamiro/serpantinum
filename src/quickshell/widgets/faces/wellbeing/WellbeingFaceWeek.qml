import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../reusables"
import "../../../"
import "../christmas"

Item {
    id: root
    anchors.fill: parent
    clip: true
    LayoutMirroring.enabled: I18n.rtl
    LayoutMirroring.childrenInherit: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    property real minWidth: 250
    property real minHeight: 190
    property real maxWidth: 680
    property real maxHeight: 440
    property real minAspect: 1.0
    property real maxAspect: 2.5

    readonly property real k: Math.max(0.6, Math.min(1.8, Math.min(root.width / 360, root.height / 235)))
    function u(v) { return v * root.k; }

    SubscriptionGate {
        target: ScreenTime
        wanted: root.visible && !root.previewMode
    }

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode

    readonly property int totalSeconds: ScreenTime.totalSeconds
    readonly property int averageSeconds: ScreenTime.averageSeconds
    readonly property int weekTotalSeconds: ScreenTime.weekTotalSeconds
    readonly property int goalSeconds: ScreenTime.dailyLimitSeconds
    readonly property bool hasGoal: ScreenTime.hasDailyLimit
    readonly property real ratio: ScreenTime.progressRatio
    readonly property bool overLimit: hasGoal && ratio >= 1

    readonly property real innerRadius: Math.min(root.u(14), Math.max(root.u(6), ThemeBackend.borderRadius))

    property real animWeekTotal: weekTotalSeconds
    Behavior on animWeekTotal { enabled: root.visible && !root.previewMode; NumberAnimation { duration: 700; easing.type: Easing.OutQuint } }

    property color tone: {
        if (Festive.decorations) {
            if (hasGoal && ratio >= 1) return Festive.red;
            if (hasGoal && ratio >= 0.85) return Festive.gold;
            return Festive.red;
        }
        if (hasGoal && ratio >= 1) return ThemeBackend.red;
        if (hasGoal && ratio >= 0.85) return ThemeBackend.yellow;
        return ThemeBackend.mauve;
    }
    Behavior on tone { enabled: root.visible && !root.previewMode; ColorAnimation { duration: 300 } }

    readonly property var weekBars: {
        let items = [];
        if (ScreenTime.weekData && ScreenTime.weekData.length > 0) {
            for (let i = 0; i < ScreenTime.weekData.length; i++) {
                let d = ScreenTime.weekData[i];
                items.push({
                    label: ScreenTime.dayLabelFor(d, i),
                    total: Number(d.total) || 0,
                    isToday: !!d.is_target
                });
            }
        } else {
            let todayIdx = (new Date().getDay() + 6) % 7;
            for (let i = 0; i < 7; i++) {
                items.push({
                    label: ScreenTime.shortDayLabels[i],
                    total: i === todayIdx ? root.totalSeconds : 0,
                    isToday: i === todayIdx
                });
            }
        }
        let peakIdx = -1;
        let peakVal = 0;
        for (let i = 0; i < items.length; i++) {
            if (items[i].total > peakVal) {
                peakVal = items[i].total;
                peakIdx = i;
            }
        }
        return items.map(function(item, idx) {
            return {
                label: item.label,
                total: item.total,
                isToday: item.isToday,
                isPeak: idx === peakIdx && peakVal > 0
            };
        });
    }

    readonly property real chartMax: Math.max(1, ScreenTime.maxWeekTotal)

    function compactBarLabel(secs) {
        let s = Math.max(0, Math.floor(Number(secs) || 0));
        if (s <= 0) return "";
        let h = Math.floor(s / 3600);
        let m = Math.floor((s % 3600) / 60);
        if (h > 0) return h + I18n.t("widgets.uptime.hours", "h");
        return ScreenTime.formatTime(s);
    }

    function openWellbeing() {
        if (root.previewMode) return;
        ShellRouter.toggle("settings", "wellbeing");
    }

    Rectangle {
        id: cardBg
        anchors.fill: parent
        color: (ThemeBackend.liquidGlass && widgetBgBlur.active) ? "transparent" : Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * root.surfaceOpacity)
        radius: ThemeBackend.borderRadius

        WallpaperBlur {
            id: widgetBgBlur
            z: -1
            opacity: root.surfaceOpacity
            anchors.fill: parent
            radius: parent.radius
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.u(16)
        spacing: root.u(12)

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            spacing: root.u(12)

            Item {
                id: weekBurst
                Layout.preferredWidth: root.u(44)
                Layout.preferredHeight: root.u(44)
                Layout.alignment: Qt.AlignVCenter

                ShaderEffect {
                    anchors.centerIn: parent
                    width: weekBurst.width / 0.72
                    height: width
                    property vector2d itemSize: Qt.vector2d(width, height)
                    property color accentColor: root.tone
                    property vector4d cfg1: Qt.vector4d(12, 0.055, 1, 1)
                    property vector4d cfg2: Qt.vector4d(12, 0.055, 1, 1)
                    property vector4d params: Qt.vector4d(0, 0, 0, 0)
                    fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/loader_blob.frag.qsb"
                }

                Text {
                    anchors.centerIn: parent
                    text: String.fromCodePoint(0xF0109)
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: Math.max(10, root.u(18))
                    color: ThemeBackend.base
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !root.previewMode
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openWellbeing()
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: root.u(1)

                Text {
                    Layout.fillWidth: true
                    text: ScreenTime.weekRange !== "" ? ScreenTime.weekRange : I18n.t("guide.wellbeing.week_overview")
                    elide: Text.ElideRight
                    color: ThemeBackend.overlay1
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Math.max(8, root.u(10))
                    font.weight: Font.Bold
                }

                Text {
                    Layout.fillWidth: true
                    text: ScreenTime.formatTime(Math.round(root.animWeekTotal))
                    elide: Text.ElideRight
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Math.max(13, root.u(22))
                    font.weight: Font.Black
                }
            }

            Row {
                id: statGroup
                readonly property bool showAvg: root.width >= root.u(310)
                readonly property real outerR: Math.min(root.u(13), Math.max(root.u(6), ThemeBackend.borderRadius))
                readonly property real innerR: root.u(4)
                Layout.alignment: Qt.AlignVCenter
                spacing: root.u(3)

                Rectangle {
                    implicitWidth: todayCol.implicitWidth + root.u(18)
                    implicitHeight: root.u(42)
                    topLeftRadius: I18n.rtl ? (statGroup.showAvg ? statGroup.innerR : statGroup.outerR) : statGroup.outerR
                    bottomLeftRadius: topLeftRadius
                    topRightRadius: I18n.rtl ? statGroup.outerR : (statGroup.showAvg ? statGroup.innerR : statGroup.outerR)
                    bottomRightRadius: topRightRadius
                    color: root.tone

                    Column {
                        id: todayCol
                        anchors.centerIn: parent
                        spacing: root.u(1)

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: I18n.t("guide.wellbeing.today")
                            color: ThemeBackend.base
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(7, root.u(9))
                            font.weight: Font.Bold
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: ScreenTime.formatTime(root.totalSeconds)
                            color: ThemeBackend.base
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(9, root.u(12.5))
                            font.weight: Font.Black
                        }
                    }
                }

                Rectangle {
                    visible: statGroup.showAvg
                    implicitWidth: avgCol.implicitWidth + root.u(18)
                    implicitHeight: root.u(42)
                    topLeftRadius: I18n.rtl ? statGroup.outerR : statGroup.innerR
                    bottomLeftRadius: topLeftRadius
                    topRightRadius: I18n.rtl ? statGroup.innerR : statGroup.outerR
                    bottomRightRadius: topRightRadius
                    color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)

                    Column {
                        id: avgCol
                        anchors.centerIn: parent
                        spacing: root.u(1)

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: I18n.t("widgets.usageGraph.average", "Avg")
                            color: ThemeBackend.overlay1
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(7, root.u(9))
                            font.weight: Font.Bold
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: ScreenTime.formatTime(root.averageSeconds)
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(9, root.u(12.5))
                            font.weight: Font.Black
                        }
                    }
                }
            }
        }

        Rectangle {
            id: chartCard
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: root.u(84)
            radius: root.innerRadius
            color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)

            RowLayout {
                anchors.fill: parent
                anchors.margins: root.u(6)
                spacing: root.u(4)

                Repeater {
                    model: root.weekBars.length

                    Rectangle {
                        id: barCol
                        required property int index
                        readonly property var entry: index < root.weekBars.length ? root.weekBars[index] : null
                        readonly property real barFraction: entry ? Math.max(0, Math.min(1, entry.total / root.chartMax)) : 0

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        radius: Math.max(root.u(4), root.innerRadius - root.u(4))
                        color: (barCol.entry && barCol.entry.isToday) ? Qt.alpha(ThemeBackend.surface2, ThemeBackend.elementOpacity) : "transparent"

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.topMargin: root.u(6)
                            anchors.bottomMargin: root.u(6)
                            anchors.leftMargin: root.u(2)
                            anchors.rightMargin: root.u(2)
                            spacing: root.u(5)

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: barCol.entry ? root.compactBarLabel(barCol.entry.total) : ""
                                color: (barCol.entry && barCol.entry.isToday) ? root.tone : ((barCol.entry && barCol.entry.isPeak) ? (Festive.decorations ? Festive.gold : ThemeBackend.peach) : ThemeBackend.overlay1)
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: Math.max(7, root.u(9.5))
                                font.weight: (barCol.entry && (barCol.entry.isToday || barCol.entry.isPeak)) ? Font.Black : Font.Bold
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    width: Math.min(parent.width - root.u(4), root.u(20))
                                    height: (barCol.entry && barCol.entry.total > 0)
                                        ? Math.max(root.u(8), parent.height * barCol.barFraction)
                                        : root.u(4)
                                    topLeftRadius: Math.min(root.u(7), width / 2, height / 2)
                                    topRightRadius: Math.min(root.u(7), width / 2, height / 2)
                                    bottomLeftRadius: Math.min(root.u(2.5), height / 2)
                                    bottomRightRadius: Math.min(root.u(2.5), height / 2)
                                    color: {
                                        if (!barCol.entry || barCol.entry.total <= 0) return (barCol.entry && barCol.entry.isToday) ? ThemeBackend.overlay0 : ThemeBackend.surface2;
                                        if (barCol.entry.isToday) return root.tone;
                                        if (barCol.entry.isPeak) return Festive.decorations ? Festive.gold : ThemeBackend.peach;
                                        return ThemeBackend.overlay0;
                                    }
                                    Behavior on height { enabled: root.visible && !root.previewMode; NumberAnimation { duration: 480; easing.type: Easing.OutQuint } }
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: barCol.entry ? barCol.entry.label : ""
                                color: (barCol.entry && barCol.entry.isToday) ? ThemeBackend.text : ThemeBackend.overlay1
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: Math.max(8, root.u(10))
                                font.weight: (barCol.entry && barCol.entry.isToday) ? Font.Black : Font.Bold
                            }
                        }
                    }
                }
            }
        }
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: 10
        sourceComponent: WidgetCardDecor {
            running: root.christmasRunning
            cardRadius: cardBg.radius
            seed: 863
        }
    }
}
