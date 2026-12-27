import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"

GridLayout {
    id: stats
    required property var tab
    readonly property var rootObj: tab.rootObj
    readonly property int diff: tab.totalSeconds - tab.yesterdaySeconds
    readonly property bool noData: tab.totalSeconds === 0 && tab.yesterdaySeconds === 0
    readonly property int limit: tab.activeLimitSeconds
    readonly property bool overLimit: limit > 0 && tab.totalSeconds >= limit
    readonly property color deltaColor: diff > 0 ? ThemeBackend.peach : ThemeBackend.green
    readonly property bool stacked: width < rootObj.s(540)

    Layout.fillWidth: true
    columns: stacked ? 2 : 3
    columnSpacing: rootObj.s(8)
    rowSpacing: rootObj.s(8)

    Rectangle {
        id: timeCard
        Layout.columnSpan: stats.stacked ? 2 : 1
        Layout.fillWidth: true
        Layout.preferredWidth: rootObj.s(260)
        Layout.minimumWidth: rootObj.s(210)
        Layout.fillHeight: true
        implicitHeight: timeLayout.implicitHeight + rootObj.s(28)
        radius: ThemeBackend.borderRadius
        color: timeGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

        GlassFill {
            id: timeGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
            tintAmount: 0.25
        }

        ColumnLayout {
            id: timeLayout
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: rootObj.s(14)
            spacing: rootObj.s(4)

            Text {
                font.family: ThemeBackend.fontFamily
                font.weight: Font.Bold
                font.pixelSize: rootObj.s(36)
                font.features: ({ "tnum": 1 })
                color: stats.tab.textMain
                text: stats.tab.formatTimeLarge(stats.tab.animatedTotalSeconds)
            }

            RowLayout {
                visible: !stats.noData
                spacing: rootObj.s(6)

                Text {
                    visible: stats.diff !== 0
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: rootObj.s(14)
                    color: stats.deltaColor
                    text: stats.diff > 0 ? "󰁝" : "󰁅"
                }

                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Medium
                    font.pixelSize: rootObj.s(12)
                    color: stats.diff === 0 ? stats.tab.textSub : stats.deltaColor
                    text: {
                        if (stats.diff === 0) return I18n.t("guide.wellbeing.same_as_prev");
                        let t = stats.tab.formatTimeList(Math.abs(stats.diff));
                        return stats.diff > 0
                            ? I18n.t("guide.wellbeing.more_than_prev", { "time": t })
                            : I18n.t("guide.wellbeing.less_than_prev", { "time": t });
                    }
                }
            }

            ColumnLayout {
                visible: stats.limit > 0
                Layout.fillWidth: true
                Layout.topMargin: rootObj.s(6)
                spacing: rootObj.s(4)

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: rootObj.s(6)
                    radius: height / 2
                    color: ThemeBackend.surface1

                    Rectangle {
                        height: parent.height
                        width: parent.width * Math.min(1, stats.tab.totalSeconds / Math.max(1, stats.limit))
                        radius: parent.radius
                        color: stats.overLimit ? ThemeBackend.red : ThemeBackend.mauve
                        Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Medium
                    font.pixelSize: rootObj.s(12)
                    color: stats.overLimit ? ThemeBackend.red : stats.tab.textSub
                    text: stats.overLimit
                        ? I18n.t("guide.wellbeing.limit_reached", { "limit": stats.tab.formatTimeList(stats.limit) })
                        : I18n.t("guide.wellbeing.limit_progress", { "used": stats.tab.formatTimeList(stats.tab.totalSeconds), "limit": stats.tab.formatTimeList(stats.limit) })
                }
            }
        }
    }

    Repeater {
        model: ["peak", "avg"]

        delegate: Rectangle {
            id: card
            required property string modelData

            Layout.fillWidth: true
            Layout.preferredWidth: rootObj.s(135)
            Layout.minimumWidth: rootObj.s(100)
            Layout.fillHeight: true
            implicitHeight: metricItem.implicitHeight + rootObj.s(28)
            radius: ThemeBackend.borderRadius
            color: cardGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

            GlassFill {
                id: cardGlass
                anchors.fill: parent
                radius: parent.radius
                tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
                tintAmount: 0.25
            }

            WellbeingMetric {
                id: metricItem
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: rootObj.s(14)
                tab: stats.tab
                caption: card.modelData === "peak" ? I18n.t("guide.wellbeing.peak_hour") : I18n.t("guide.wellbeing.daily_average")
                value: card.modelData === "peak" ? stats.tab.peakHourToday : stats.tab.formatTimeList(stats.tab.averageSeconds)
                valueSize: rootObj.s(20)
                minimumValueSize: rootObj.s(14)
            }
        }
    }
}
