import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"

GridLayout {
    id: middleSection
    required property var tab
    readonly property var rootObj: tab.rootObj
    readonly property bool stacked: width < rootObj.s(840)

    Layout.fillWidth: true
    columns: stacked ? 1 : 3
    columnSpacing: rootObj.s(8)
    rowSpacing: rootObj.s(8)

    WellbeingStatsRow {
        tab: middleSection.tab
        stacked: !middleSection.stacked || width < rootObj.s(540)
        Layout.fillHeight: !middleSection.stacked
    }

    Rectangle {
        id: weekCard
        property int hovered: -1
        readonly property var hoveredDay: hovered >= 0 ? (middleSection.tab.weekData[hovered] || null) : null

        Layout.fillWidth: middleSection.stacked
        Layout.fillHeight: !middleSection.stacked
        Layout.preferredWidth: rootObj.s(330)
        Layout.preferredHeight: rootObj.s(200)
        radius: ThemeBackend.borderRadius
        color: gf4.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

        GlassFill {
            id: gf4
            anchors.fill: parent
            radius: parent.radius
            tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
            tintAmount: 0.25
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: rootObj.s(12)
            spacing: rootObj.s(10)

            RowLayout {
                Layout.fillWidth: true
                spacing: rootObj.s(8)

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Bold
                    font.pixelSize: rootObj.s(13)
                    color: middleSection.tab.textMain
                    text: weekCard.hoveredDay
                        ? new Date(weekCard.hoveredDay.date + "T12:00").toLocaleDateString(Qt.locale(I18n.qtLocaleName), "dddd, d MMMM")
                        : middleSection.tab.weekRangeStr
                }

                Text {
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Bold
                    font.pixelSize: rootObj.s(13)
                    font.features: ({ "tnum": 1 })
                    color: middleSection.tab.textMain
                    text: middleSection.tab.formatTooltipTime(weekCard.hoveredDay ? weekCard.hoveredDay.total : middleSection.tab.weekTotalSeconds)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: -rootObj.s(4)
                Layout.rightMargin: -rootObj.s(4)
                uniformCellSizes: true
                spacing: 0

                Repeater {
                    model: middleSection.tab.weekListModel
                    delegate: Item {
                        id: barCol
                        readonly property bool isFuture: model.dateStr > middleSection.tab.todayIso
                        readonly property bool highlighted: barMa.containsMouse || barCol.activeFocus
                        readonly property bool lit: model.isTarget && model.total > 0
                        readonly property color barColor: highlighted ? middleSection.tab.barHover : lit ? ThemeBackend.mauve : (model.total > 0 ? Qt.alpha(ThemeBackend.mauve, 0.45) : ThemeBackend.surface2)

                        Layout.fillHeight: true
                        Layout.fillWidth: true
                        activeFocusOnTab: !isFuture

                        onHighlightedChanged: {
                            if (highlighted) weekCard.hovered = index;
                            else if (weekCard.hovered === index) weekCard.hovered = -1;
                        }

                        Keys.onPressed: function(event) {
                            if (!isFuture && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) {
                                middleSection.tab.changeToDate(model.dateStr);
                                event.accepted = true;
                            }
                        }

                        MouseArea {
                            id: barMa
                            anchors.fill: parent
                            hoverEnabled: !barCol.isFuture
                            enabled: !barCol.isFuture
                            cursorShape: !barCol.isFuture ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: middleSection.tab.changeToDate(model.dateStr)
                        }

                        Item {
                            anchors.top: parent.top
                            anchors.bottom: dayLbl.top
                            anchors.bottomMargin: rootObj.s(6)
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: rootObj.s(4)
                            anchors.rightMargin: rootObj.s(4)

                            Rectangle {
                                id: bar
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: Math.max(rootObj.s(4), parent.height * model.total / Math.max(middleSection.tab.maxWeekTotal, 1))
                                radius: Math.min(ThemeBackend.borderRadius, width / 2, height / 2)
                                color: weekBarGlass.active ? "transparent" : barCol.barColor
                                opacity: barCol.isFuture ? 0.35 : 1.0
                                Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: 150 } }

                                GlassFill {
                                    id: weekBarGlass
                                    anchors.fill: parent
                                    radius: parent.radius
                                    forceClear: barCol.highlighted || model.total > 0
                                    tintColor: barCol.barColor
                                    tintAmount: barCol.highlighted || barCol.lit ? 0.6 : 0.22
                                    tintStrength: 1.0
                                }
                            }
                        }

                        Text {
                            id: dayLbl
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            font.family: ThemeBackend.fontFamily
                            font.weight: model.isTarget ? Font.Bold : Font.Medium
                            font.pixelSize: rootObj.s(11)
                            color: barCol.isFuture
                                ? Qt.alpha(ThemeBackend.subtext0, 0.45)
                                : (model.isTarget ? ThemeBackend.text : ThemeBackend.subtext0)
                            text: ScreenTime.dayLabelFor({ date: model.dateStr }, index)
                            Behavior on color { ColorAnimation { duration: 150 } }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: monthCard
        Layout.fillWidth: middleSection.stacked
        Layout.preferredWidth: rootObj.s(240)
        implicitHeight: monthCol.implicitHeight + rootObj.s(24)
        Layout.fillHeight: !middleSection.stacked
        radius: ThemeBackend.borderRadius
        color: gf5.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

        GlassFill {
            id: gf5
            anchors.fill: parent
            radius: parent.radius
            tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
            tintAmount: 0.25
        }

        ColumnLayout {
            id: monthCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: rootObj.s(12)
            anchors.rightMargin: rootObj.s(12)
            spacing: rootObj.s(6)

            Text {
                Layout.alignment: Qt.AlignHCenter
                font.family: ThemeBackend.fontFamily
                font.weight: Font.DemiBold
                font.pixelSize: rootObj.s(13)
                color: middleSection.tab.textMain
                text: middleSection.tab.monthNames[middleSection.tab.activeDate.getMonth()] + " " + middleSection.tab.activeDate.getFullYear()
            }

            Grid {
                Layout.alignment: Qt.AlignHCenter
                columns: 7
                spacing: rootObj.s(5)

                Repeater {
                    model: ScreenTime.shortDayLabels
                    delegate: Text {
                        required property string modelData
                        width: rootObj.s(24)
                        horizontalAlignment: Text.AlignHCenter
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Medium
                        font.pixelSize: rootObj.s(10)
                        color: middleSection.tab.textSub
                        text: modelData
                    }
                }
            }

            Grid {
                id: monthGrid
                Layout.alignment: Qt.AlignHCenter
                columns: 7
                flow: Grid.LeftToRight
                spacing: rootObj.s(5)

                Repeater {
                    model: middleSection.tab.monthListModel
                    delegate: Rectangle {
                        id: dayCell
                        readonly property bool isPad: model.total === -1
                        readonly property bool isFuture: !isPad && model.dateStr > middleSection.tab.todayIso
                        readonly property bool interactiveCell: !isPad && !isFuture
                        readonly property bool highlighted: cellMa.containsMouse || dayCell.activeFocus
                        readonly property real intensity: model.total > 0 ? Math.min(1.0, 0.28 + 0.72 * (model.total / Math.max(middleSection.tab.maxMonthTotal, 1))) : 0

                        width: rootObj.s(24)
                        height: rootObj.s(24)
                        radius: rootObj.s(5)
                        opacity: isPad ? 0.0 : (isFuture ? 0.35 : 1.0)
                        activeFocusOnTab: interactiveCell

                        color: monthGlass.active || isPad
                            ? "transparent"
                            : (model.isTarget
                                ? ThemeBackend.mauve
                                : (model.total <= 0
                                    ? (highlighted ? ThemeBackend.surface2 : ThemeBackend.surface1)
                                    : Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, highlighted ? Math.min(1.0, intensity + 0.15) : intensity)))
                        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

                        GlassFill {
                            id: monthGlass
                            anchors.fill: parent
                            radius: parent.radius
                            allowed: !dayCell.isPad
                            forceClear: model.total > 0 || model.isTarget
                            tintColor: (model.total > 0 || model.isTarget) ? ThemeBackend.mauve : ThemeBackend.surface1
                            tintAmount: model.isTarget ? 0.7 : (model.total > 0 ? 0.25 + 0.45 * dayCell.intensity : 0.22)
                            tintStrength: 1.0
                        }

                        Keys.onPressed: function(event) {
                            if (dayCell.interactiveCell && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) {
                                middleSection.tab.changeToDate(model.dateStr);
                                event.accepted = true;
                            }
                        }

                        MouseArea {
                            id: cellMa
                            anchors.fill: parent
                            hoverEnabled: dayCell.interactiveCell
                            enabled: dayCell.interactiveCell
                            cursorShape: dayCell.interactiveCell ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: middleSection.tab.changeToDate(model.dateStr)
                        }
                    }
                }
            }
        }
    }
}
