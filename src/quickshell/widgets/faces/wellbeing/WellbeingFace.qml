import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../reusables"
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent
    clip: true
    LayoutMirroring.enabled: I18n.rtl
    LayoutMirroring.childrenInherit: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    property real minWidth: 270
    property real minHeight: 230
    property real maxWidth: 680
    property real maxHeight: 540
    property real minAspect: 0.85
    property real maxAspect: 2.2

    readonly property real k: Math.max(0.65, Math.min(1.8, Math.min(root.width / 360, root.height / 290)))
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

    readonly property int currentHour: DateTime.currentHour24
    readonly property real innerRadius: Math.min(root.u(14), Math.max(root.u(6), ThemeBackend.borderRadius))
    readonly property real chipRadius: Math.min(root.u(11), Math.max(root.u(5), ThemeBackend.borderRadius))

    property real animTotal: totalSeconds
    Behavior on animTotal { enabled: root.visible && !root.previewMode; NumberAnimation { duration: 700; easing.type: Easing.OutQuint } }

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

    readonly property var appPalette: Festive.decorations
        ? [Festive.red, Festive.green, Festive.gold, Festive.blue]
        : [ThemeBackend.mauve, ThemeBackend.peach, ThemeBackend.green, ThemeBackend.teal]

    readonly property int maxAppChips: root.width < root.u(310) ? 2 : 3
    readonly property var topApps: ScreenTime.topApps.slice(0, root.maxAppChips)

    readonly property var mixSegments: {
        let apps = ScreenTime.topApps.slice(0, root.maxAppChips);
        let out = [];
        let sumPct = 0;
        for (let i = 0; i < apps.length; i++) {
            let pct = Math.max(0, Number(apps[i].percent) || 0);
            if (pct <= 0) continue;
            sumPct += pct;
            out.push({
                percent: pct,
                color: root.appPalette[i % root.appPalette.length]
            });
        }
        let rest = Math.max(0, 100 - sumPct);
        if (out.length > 0 && rest >= 3) {
            out.push({
                percent: rest,
                color: ThemeBackend.surface2
            });
        }
        return out;
    }

    readonly property var hourlyBuckets: {
        let src = ScreenTime.hourlyData || [];
        let out = [];
        let mx = 1;
        for (let h = 0; h < 24; h++) {
            let v = (Number(src[h * 2]) || 0) + (Number(src[h * 2 + 1]) || 0);
            if (v > mx) mx = v;
            out.push(v);
        }
        return { values: out, max: mx };
    }

    readonly property string pulseRightText: {
        if (root.hasGoal) {
            return ScreenTime.formatTime(root.totalSeconds) + " / " + ScreenTime.formatTime(root.goalSeconds);
        }
        if (ScreenTime.peakHourIndex >= 0) {
            return I18n.t("widgets.usageGraph.peak", "Peak") + " · " + ScreenTime.formatHour(ScreenTime.peakHourIndex);
        }
        return "";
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
            id: heroRow
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: root.u(86)
            Layout.maximumHeight: root.u(86)
            spacing: root.u(16)

            Item {
                id: burstHero
                Layout.preferredWidth: root.u(86)
                Layout.preferredHeight: root.u(86)
                Layout.alignment: Qt.AlignVCenter

                ShaderEffect {
                    anchors.centerIn: parent
                    width: burstHero.width / 0.72
                    height: width
                    property vector2d itemSize: Qt.vector2d(width, height)
                    property color accentColor: root.tone
                    property vector4d cfg1: Qt.vector4d(12, 0.055, 1, 1)
                    property vector4d cfg2: Qt.vector4d(12, 0.055, 1, 1)
                    property vector4d params: Qt.vector4d(0, 0, 0, 0)
                    fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/loader_blob.frag.qsb"
                }

                Column {
                    anchors.centerIn: parent
                    width: parent.width * 0.76
                    spacing: root.u(1)

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: String.fromCodePoint(0xF0379)
                        color: ThemeBackend.base
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: Math.max(10, root.u(17))
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: ScreenTime.formatTime(Math.round(root.animTotal))
                        color: ThemeBackend.base
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.u(19)
                        font.weight: Font.Black
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 8
                    }
                }

                Loader {
                    active: Festive.decorations
                    anchors.fill: parent
                    sourceComponent: Item {
                        enabled: false
                        SantaHat {
                            u: Math.max(0.42, burstHero.width / 64)
                            swaying: root.christmasRunning
                            baseRotation: I18n.rtl ? 16 : -16
                            felt: Festive.red
                            x: I18n.rtl ? burstHero.width - width * 0.82 - burstHero.width * 0.04 : -width * 0.18 + burstHero.width * 0.04
                            y: -height * 0.36
                        }
                    }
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
                spacing: root.u(8)

                Text {
                    Layout.fillWidth: true
                    text: I18n.t("widgets.types.wellbeing", "Wellbeing")
                    elide: Text.ElideRight
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Math.max(11, root.u(17))
                    font.weight: Font.Black
                }

                RowLayout {
                    id: metricPair
                    readonly property real outerR: Math.min(root.u(12), Math.max(root.u(6), ThemeBackend.borderRadius))
                    readonly property real innerR: root.u(4)
                    Layout.fillWidth: true
                    spacing: root.u(3)

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: root.u(42)
                        topLeftRadius: I18n.rtl ? metricPair.innerR : metricPair.outerR
                        bottomLeftRadius: topLeftRadius
                        topRightRadius: I18n.rtl ? metricPair.outerR : metricPair.innerR
                        bottomRightRadius: topRightRadius
                        color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)

                        ColumnLayout {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: root.u(10)
                            anchors.rightMargin: root.u(10)
                            spacing: root.u(1)

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: I18n.t("guide.wellbeing.daily_average")
                                color: ThemeBackend.overlay1
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: Math.max(7, root.u(9.5))
                                font.weight: Font.Bold
                            }

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: ScreenTime.formatTime(root.averageSeconds)
                                color: ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: Math.max(9, root.u(13))
                                font.weight: Font.Black
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: root.u(42)
                        topLeftRadius: I18n.rtl ? metricPair.outerR : metricPair.innerR
                        bottomLeftRadius: topLeftRadius
                        topRightRadius: I18n.rtl ? metricPair.innerR : metricPair.outerR
                        bottomRightRadius: topRightRadius
                        color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)

                        ColumnLayout {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: root.u(10)
                            anchors.rightMargin: root.u(10)
                            spacing: root.u(1)

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: I18n.t("guide.wellbeing.week_total")
                                color: ThemeBackend.overlay1
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: Math.max(7, root.u(9.5))
                                font.weight: Font.Bold
                            }

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: ScreenTime.formatTime(root.weekTotalSeconds)
                                color: ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: Math.max(9, root.u(13))
                                font.weight: Font.Black
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            id: pulseCard
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: root.u(58)
            radius: root.innerRadius
            color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: root.u(12)
                anchors.rightMargin: root.u(12)
                anchors.topMargin: root.u(8)
                anchors.bottomMargin: root.u(7)
                spacing: root.u(5)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.u(6)

                    Text {
                        Layout.fillWidth: true
                        text: I18n.t("guide.wellbeing.daily_usage")
                        elide: Text.ElideRight
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Math.max(8, root.u(10))
                        font.weight: Font.DemiBold
                    }

                    Text {
                        visible: root.pulseRightText !== ""
                        text: root.pulseRightText
                        color: root.overLimit ? root.tone : ThemeBackend.overlay1
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Math.max(8, root.u(10))
                        font.weight: Font.Bold
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: root.u(3)

                    Repeater {
                        model: 24

                        Item {
                            id: hourSlot
                            required property int index
                            readonly property real val: root.hourlyBuckets.values[index] || 0
                            readonly property real frac: Math.max(0, Math.min(1, val / root.hourlyBuckets.max))
                            readonly property bool isPeak: index === ScreenTime.peakHourIndex && val > 0
                            readonly property bool isNow: index === root.currentHour

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 1

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: hourSlot.val > 0
                                    ? Math.max(root.u(6), parent.height * hourSlot.frac)
                                    : root.u(3)
                                radius: Math.min(width, height) / 2
                                color: {
                                    if (hourSlot.val <= 0) return hourSlot.isNow ? root.tone : ThemeBackend.surface2;
                                    if (hourSlot.isPeak) return Festive.decorations ? Festive.gold : ThemeBackend.peach;
                                    if (hourSlot.isNow) return Festive.decorations ? Festive.green : ThemeBackend.green;
                                    return root.tone;
                                }
                                Behavior on height { enabled: root.visible && !root.previewMode; NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Repeater {
                        model: ["00", "06", "12", "18", "23"]

                        Text {
                            required property string modelData
                            required property int index
                            Layout.fillWidth: index < 4
                            horizontalAlignment: index === 0 ? Text.AlignLeft : (index === 4 ? Text.AlignRight : Text.AlignLeft)
                            text: modelData
                            color: ThemeBackend.overlay0
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(7, root.u(8.5))
                            font.weight: Font.Bold
                        }
                    }
                }
            }
        }

        ColumnLayout {
            id: appsSection
            Layout.fillWidth: true
            Layout.fillHeight: false
            spacing: root.u(8)

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: root.u(12)

                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    visible: root.mixSegments.length === 0
                    color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)
                }

                RowLayout {
                    anchors.fill: parent
                    visible: root.mixSegments.length > 0
                    spacing: root.u(3)

                    Repeater {
                        model: root.mixSegments.length

                        Rectangle {
                            required property int index
                            readonly property var seg: index < root.mixSegments.length ? root.mixSegments[index] : null
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: seg ? Math.max(1, Math.round(seg.percent * 10)) : 1
                            Layout.minimumWidth: root.u(10)
                            radius: height / 2
                            color: seg ? seg.color : "transparent"
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: root.u(44)

                Rectangle {
                    anchors.fill: parent
                    visible: root.topApps.length === 0
                    radius: root.chipRadius
                    color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)

                    Text {
                        anchors.centerIn: parent
                        text: I18n.t("guide.wellbeing.no_data")
                        color: ThemeBackend.overlay0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Math.max(8, root.u(11))
                        font.weight: Font.Medium
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    visible: root.topApps.length > 0
                    spacing: root.u(6)

                    Repeater {
                        model: root.topApps.length

                        Rectangle {
                            id: appChip
                            required property int index
                            readonly property var entry: index < root.topApps.length ? root.topApps[index] : null
                            readonly property color segColor: root.appPalette[index % root.appPalette.length]

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 1
                            radius: root.chipRadius
                            color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: root.u(8)
                                anchors.rightMargin: root.u(8)
                                spacing: root.u(6)

                                Rectangle {
                                    Layout.preferredWidth: root.u(26)
                                    Layout.preferredHeight: root.u(26)
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: Math.round(width * 0.3)
                                    color: ThemeBackend.surface0
                                    clip: true

                                    Image {
                                        id: chipIcon
                                        anchors.fill: parent
                                        anchors.margins: root.u(3)
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        smooth: true
                                        mipmap: true
                                        sourceSize: {
                                            let s = Math.max(16, Math.ceil((root.u(26) * (Screen.devicePixelRatio || 1)) / 16) * 16);
                                            return Qt.size(s, s);
                                        }
                                        visible: !!(appChip.entry && appChip.entry.icon !== "") && status === Image.Ready && !AppMatcher.iconMissing(source)
                                        source: AppMatcher.iconSource((appChip.entry && appChip.entry.icon) ? appChip.entry.icon : "")
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: !chipIcon.visible && chipIcon.status !== Image.Loading
                                        text: (appChip.entry && appChip.entry.name) ? appChip.entry.name.charAt(0).toUpperCase() : "?"
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: Math.max(8, root.u(11))
                                        font.weight: Font.Black
                                        color: appChip.segColor
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: root.u(1)

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: root.u(4)

                                        Rectangle {
                                            Layout.preferredWidth: root.u(6)
                                            Layout.preferredHeight: root.u(6)
                                            Layout.alignment: Qt.AlignVCenter
                                            radius: width / 2
                                            color: appChip.segColor
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: appChip.entry ? (appChip.entry.name || appChip.entry.class) : ""
                                            elide: Text.ElideRight
                                            color: ThemeBackend.subtext0
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: Math.max(7, root.u(9.5))
                                            font.weight: Font.Bold
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: appChip.entry ? ScreenTime.formatTime(appChip.entry.seconds) : ""
                                        elide: Text.ElideRight
                                        color: ThemeBackend.text
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: Math.max(8, root.u(11.5))
                                        font.weight: Font.Black
                                    }
                                }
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
            seed: 853
        }
    }
}
