import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"

Rectangle {
    id: chart
    required property var tab
    readonly property var rootObj: tab.rootObj
    readonly property real gap: rootObj.s(3)
    readonly property bool stacked: width < rootObj.s(560)
    readonly property real tileRadius: Math.max(rootObj.s(6), ThemeBackend.borderRadius - rootObj.s(4))
    readonly property var fullDayNames: [
        I18n.t("guide.wellbeing.days.monday"),
        I18n.t("guide.wellbeing.days.tuesday"),
        I18n.t("guide.wellbeing.days.wednesday"),
        I18n.t("guide.wellbeing.days.thursday"),
        I18n.t("guide.wellbeing.days.friday"),
        I18n.t("guide.wellbeing.days.saturday"),
        I18n.t("guide.wellbeing.days.sunday")
    ]
    property int hoverDay: -1
    property int hoverHour: -1

    function cellValue(day, hour) {
        let row = chart.tab.weekHeatmapData[day];
        return (row && row[hour]) ? row[hour] : 0;
    }

    function cellColor(val) {
        if (val <= 0) return Qt.alpha(ThemeBackend.surface1, 0.6);
        let ratio = Math.pow(Math.min(1.0, val / Math.max(chart.tab.maxWeekHour, 1)), 0.6);
        return Qt.alpha(ThemeBackend.mauve, 0.24 + 0.76 * ratio);
    }

    function dayDate(dayIdx) {
        let entry = chart.tab.weekData[dayIdx];
        return (entry && entry.date) ? entry.date : "";
    }

    function canOpenDay(dayIdx) {
        let d = dayDate(dayIdx);
        return d !== "" && d <= chart.tab.todayIso;
    }

    Layout.fillWidth: true
    implicitHeight: chartGrid.implicitHeight + rootObj.s(32)
    Layout.preferredHeight: implicitHeight
    radius: ThemeBackend.borderRadius
    color: gf8.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

    GlassFill {
        id: gf8
        anchors.fill: parent
        radius: parent.radius
        tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
        tintAmount: 0.25
    }

    GridLayout {
        id: chartGrid
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: rootObj.s(16)
        columns: chart.stacked ? 1 : 2
        columnSpacing: rootObj.s(16)
        rowSpacing: rootObj.s(12)

        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: rootObj.s(236)
            spacing: rootObj.s(6)

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: rootObj.s(10)

                Column {
                    id: dayLabels
                    Layout.preferredWidth: rootObj.s(28)
                    Layout.fillHeight: true
                    spacing: chart.gap

                    Repeater {
                        model: 7
                        delegate: Text {
                            readonly property bool isTarget: chart.tab.weekData[index] ? !!chart.tab.weekData[index].is_target : false
                            width: dayLabels.width
                            height: (dayLabels.height - chart.gap * 6) / 7
                            text: ScreenTime.shortDayLabels[index]
                            font.family: ThemeBackend.fontFamily
                            font.weight: (isTarget || chart.hoverDay === index) ? Font.Bold : Font.Medium
                            font.pixelSize: rootObj.s(11)
                            color: (isTarget || chart.hoverDay === index) ? chart.tab.textMain : chart.tab.textSub
                            verticalAlignment: Text.AlignVCenter
                            Behavior on color { ColorAnimation { duration: 150 } }
                        }
                    }
                }

                Item {
                    id: gridArea
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    readonly property real cellW: (width - chart.gap * 23) / 24
                    readonly property real cellH: (height - chart.gap * 6) / 7

                    Repeater {
                        model: 168
                        delegate: Rectangle {
                            readonly property int dayIdx: Math.floor(index / 24)
                            readonly property int hourIdx: index % 24
                            readonly property real val: chart.cellValue(dayIdx, hourIdx)

                            x: hourIdx * (gridArea.cellW + chart.gap)
                            y: dayIdx * (gridArea.cellH + chart.gap)
                            width: gridArea.cellW
                            height: gridArea.cellH
                            radius: Math.min(width, height) * 0.3
                            color: chart.cellColor(val)
                            opacity: (chart.hoverDay === dayIdx && chart.hoverHour === hourIdx) ? 0.78 : 1.0
                            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: (chart.hoverDay >= 0 && chart.canOpenDay(chart.hoverDay)) ? Qt.PointingHandCursor : Qt.ArrowCursor
                        function track(mx, my) {
                            let h = Math.floor(mx / (gridArea.cellW + chart.gap));
                            let d = Math.floor(my / (gridArea.cellH + chart.gap));
                            chart.hoverHour = (h >= 0 && h < 24) ? h : -1;
                            chart.hoverDay = (d >= 0 && d < 7) ? d : -1;
                        }
                        onPositionChanged: function(m) { track(m.x, m.y); }
                        onEntered: track(mouseX, mouseY)
                        onExited: { chart.hoverHour = -1; chart.hoverDay = -1; }
                        onClicked: {
                            if (chart.hoverDay >= 0 && chart.canOpenDay(chart.hoverDay)) {
                                let d = chart.dayDate(chart.hoverDay);
                                chart.tab.isWeekView = false;
                                chart.tab.changeToDate(d);
                            }
                        }
                    }

                    Rectangle {
                        id: tip
                        readonly property bool active: chart.hoverDay >= 0 && chart.hoverHour >= 0
                        readonly property real val: active ? chart.cellValue(chart.hoverDay, chart.hoverHour) : 0
                        visible: active
                        z: 5
                        width: tipText.implicitWidth + rootObj.s(18)
                        height: tipText.implicitHeight + rootObj.s(10)
                        radius: rootObj.s(8)
                        color: ThemeBackend.base
                        x: Math.max(0, Math.min(gridArea.width - width, (chart.hoverHour + 0.5) * (gridArea.cellW + chart.gap) - width / 2))
                        y: chart.hoverDay === 0
                            ? (gridArea.cellH + chart.gap * 2)
                            : Math.max(0, chart.hoverDay * (gridArea.cellH + chart.gap) - height - chart.gap)

                        Text {
                            id: tipText
                            anchors.centerIn: parent
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.DemiBold
                            font.pixelSize: rootObj.s(11)
                            font.features: ({ "tnum": 1 })
                            color: ThemeBackend.text
                            text: tip.active
                                ? chart.fullDayNames[chart.hoverDay] + "  " + ScreenTime.formatHour(chart.hoverHour) + " - " + ScreenTime.formatHour(chart.hoverHour + 1) + "  " + chart.tab.formatTooltipTime(tip.val)
                                : ""
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: rootObj.s(10)

                Item {
                    Layout.preferredWidth: dayLabels.width
                    Layout.preferredHeight: rootObj.s(16)
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: rootObj.s(16)

                    Repeater {
                        model: [0, 6, 12, 18]
                        delegate: Text {
                            x: modelData * (gridArea.cellW + chart.gap)
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Medium
                            font.pixelSize: rootObj.s(11)
                            font.features: ({ "tnum": 1 })
                            color: chart.tab.textSub
                            text: ScreenTime.formatHour(modelData)
                        }
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: rootObj.s(4)

                Text {
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Medium
                    font.pixelSize: rootObj.s(11)
                    color: chart.tab.textSub
                    text: I18n.t("guide.wellbeing.less")
                }

                Repeater {
                    model: [0, 0.2, 0.45, 0.7, 1.0]
                    delegate: Rectangle {
                        width: rootObj.s(10)
                        height: rootObj.s(10)
                        radius: rootObj.s(3)
                        color: modelData === 0 ? Qt.alpha(ThemeBackend.surface1, 0.6) : Qt.alpha(ThemeBackend.mauve, 0.24 + 0.76 * Math.pow(modelData, 0.6))
                    }
                }

                Text {
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Medium
                    font.pixelSize: rootObj.s(11)
                    color: chart.tab.textSub
                    text: I18n.t("guide.wellbeing.more")
                }
            }
        }

        GridLayout {
            Layout.fillWidth: chart.stacked
            Layout.preferredWidth: chart.stacked ? -1 : rootObj.s(170)
            Layout.maximumWidth: chart.stacked ? -1 : rootObj.s(170)
            Layout.fillHeight: !chart.stacked
            columns: chart.stacked ? 3 : 1
            columnSpacing: rootObj.s(8)
            rowSpacing: rootObj.s(8)

            Repeater {
                model: ["avg", "total", "peak"]
                delegate: Rectangle {
                    id: tile
                    required property string modelData
                    required property int index
                    Layout.fillWidth: true
                    Layout.fillHeight: !chart.stacked
                    implicitHeight: tileMetric.implicitHeight + rootObj.s(22)
                    radius: chart.tileRadius
                    color: tileGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface1, 0.5)

                    GlassFill {
                        id: tileGlass
                        anchors.fill: parent
                        radius: parent.radius
                        tintColor: Qt.alpha(ThemeBackend.surface1, 0.5)
                        tintAmount: 0.25
                    }

                    WellbeingMetric {
                        id: tileMetric
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: rootObj.s(12)
                        tab: chart.tab
                        valueSize: rootObj.s(18)
                        minimumValueSize: rootObj.s(13)
                        caption: tile.modelData === "avg" ? I18n.t("guide.wellbeing.daily_average")
                               : tile.modelData === "total" ? I18n.t("guide.wellbeing.week_total")
                               : I18n.t("guide.wellbeing.peak_hours")
                        value: tile.modelData === "avg" ? chart.tab.formatTimeList(chart.tab.averageSeconds)
                             : tile.modelData === "total" ? chart.tab.formatTimeList(chart.tab.weekTotalSeconds)
                             : chart.tab.peakUsageHours
                    }
                }
            }
        }
    }
}
