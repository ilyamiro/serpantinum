import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"

GridLayout {
    id: middleSection
    required property var tab
    readonly property var rootObj: tab.rootObj
    readonly property bool stacked: width < rootObj.s(620)

    Layout.fillWidth: true
    columns: stacked ? 1 : 2
    columnSpacing: rootObj.s(8)
    rowSpacing: rootObj.s(8)

    Rectangle {
        id: weekCard
        Layout.fillWidth: true
        Layout.preferredWidth: rootObj.s(420)
        Layout.preferredHeight: middleSection.stacked ? rootObj.s(200) : Math.max(rootObj.s(216), monthCard.implicitHeight)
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
            spacing: rootObj.s(8)

            RowLayout {
                Layout.fillWidth: true
                spacing: rootObj.s(8)

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.DemiBold
                    font.pixelSize: rootObj.s(13)
                    color: middleSection.tab.textMain
                    text: middleSection.tab.weekRangeStr
                }

                Text {
                    visible: middleSection.tab.maxWeekTotal > 1
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Medium
                    font.pixelSize: rootObj.s(11)
                    font.features: ({ "tnum": 1 })
                    color: middleSection.tab.textSub
                    text: middleSection.tab.formatTimeList(middleSection.tab.maxWeekTotal)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: rootObj.s(8)

                Repeater {
                    model: middleSection.tab.weekListModel
                    delegate: Item {
                        id: barCol
                        readonly property bool isFuture: model.dateStr > middleSection.tab.todayIso
                        readonly property bool highlighted: barMa.containsMouse || barCol.activeFocus

                        Layout.fillHeight: true
                        Layout.fillWidth: true
                        activeFocusOnTab: !isFuture

                        Keys.onPressed: function(event) {
                            if (!isFuture && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) {
                                middleSection.tab.changeToDate(model.dateStr);
                                event.accepted = true;
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                            color: ThemeBackend.surface1
                            opacity: barCol.highlighted && !barCol.isFuture ? 0.35 : 0.0
                            Behavior on opacity { NumberAnimation { duration: 150 } }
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
                            anchors.bottom: dayLbl.top
                            anchors.bottomMargin: rootObj.s(6)
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: rootObj.s(4)
                            anchors.rightMargin: rootObj.s(4)
                            readonly property real maxBarH: Math.max(rootObj.s(20), parent.height - rootObj.s(42))
                            height: model.total > 0
                                ? Math.max(rootObj.s(6), maxBarH * (model.total / Math.max(middleSection.tab.maxWeekTotal, 1)))
                                : rootObj.s(3)
                            Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                            Rectangle {
                                anchors.fill: parent
                                radius: rootObj.s(4)
                                visible: !weekBarGlass.active
                                color: model.total <= 0
                                    ? Qt.alpha(ThemeBackend.surface1, 0.7)
                                    : (model.isTarget ? ThemeBackend.mauve : ThemeBackend.surface1)
                                opacity: barCol.isFuture ? 0.35 : (barCol.highlighted ? 0.8 : 1.0)
                                Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            }

                            GlassFill {
                                id: weekBarGlass
                                anchors.fill: parent
                                radius: rootObj.s(4)
                                forceClear: model.isTarget && model.total > 0
                                tintColor: (model.isTarget && model.total > 0) ? ThemeBackend.mauve : ThemeBackend.surface1
                                tintAmount: (model.isTarget && model.total > 0) ? 0.6 : 0.22
                                tintStrength: 1.0
                                opacity: barCol.isFuture ? 0.35 : (barCol.highlighted ? 0.8 : 1.0)
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.top
                                anchors.bottomMargin: rootObj.s(4)
                                visible: model.total > 0 && (barCol.highlighted || model.isTarget)
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.DemiBold
                                font.pixelSize: rootObj.s(11)
                                font.features: ({ "tnum": 1 })
                                color: model.isTarget ? middleSection.tab.textMain : middleSection.tab.textSub
                                text: middleSection.tab.formatTooltipTime(model.total)
                            }
                        }

                        Text {
                            id: dayLbl
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: rootObj.s(2)
                            anchors.horizontalCenter: parent.horizontalCenter
                            font.family: ThemeBackend.fontFamily
                            font.weight: (model.isTarget || barCol.highlighted) ? Font.Bold : Font.Medium
                            font.pixelSize: rootObj.s(11)
                            color: barCol.isFuture
                                ? Qt.alpha(ThemeBackend.subtext0, 0.45)
                                : ((model.isTarget || barCol.highlighted) ? ThemeBackend.text : ThemeBackend.subtext0)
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
        Layout.fillWidth: true
        Layout.preferredWidth: rootObj.s(260)
        implicitHeight: monthCol.implicitHeight + rootObj.s(24)
        Layout.preferredHeight: middleSection.stacked ? implicitHeight : Math.max(rootObj.s(216), implicitHeight)
        radius: ThemeBackend.borderRadius
        color: gf5.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

        property int hoverIndex: -1
        property string hoverDateStr: ""
        property real hoverTotal: 0
        property real hoverX: 0
        property real hoverY: 0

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
                        readonly property string dayNumber: (!isPad && model.dateStr && model.dateStr.length >= 10) ? String(parseInt(model.dateStr.slice(8, 10), 10)) : ""
                        readonly property bool darkNumeral: model.isTarget || intensity >= 0.55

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

                        Text {
                            anchors.centerIn: parent
                            visible: !dayCell.isPad
                            font.family: ThemeBackend.fontFamily
                            font.weight: (model.isTarget || dayCell.highlighted) ? Font.Bold : Font.Medium
                            font.pixelSize: rootObj.s(10)
                            font.features: ({ "tnum": 1 })
                            color: dayCell.darkNumeral && !monthGlass.active ? ThemeBackend.crust : ThemeBackend.text
                            text: dayCell.dayNumber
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
                            onEntered: {
                                let pos = dayCell.mapToItem(monthCard, dayCell.width / 2, 0);
                                monthCard.hoverIndex = index;
                                monthCard.hoverDateStr = model.dateStr;
                                monthCard.hoverTotal = model.total;
                                monthCard.hoverX = pos.x;
                                monthCard.hoverY = pos.y;
                            }
                            onExited: {
                                if (monthCard.hoverIndex === index) monthCard.hoverIndex = -1;
                            }
                            onClicked: middleSection.tab.changeToDate(model.dateStr)
                        }
                    }
                }
            }
        }

        Rectangle {
            id: monthTip
            visible: monthCard.hoverIndex >= 0
            z: 5
            width: monthTipText.implicitWidth + rootObj.s(16)
            height: monthTipText.implicitHeight + rootObj.s(10)
            radius: rootObj.s(8)
            color: ThemeBackend.base
            x: Math.max(rootObj.s(6), Math.min(monthCard.width - width - rootObj.s(6), monthCard.hoverX - width / 2))
            y: monthCard.hoverY - height - rootObj.s(6) < rootObj.s(4)
                ? monthCard.hoverY + rootObj.s(30)
                : monthCard.hoverY - height - rootObj.s(6)

            Text {
                id: monthTipText
                anchors.centerIn: parent
                font.family: ThemeBackend.fontFamily
                font.weight: Font.DemiBold
                font.pixelSize: rootObj.s(11)
                font.features: ({ "tnum": 1 })
                color: ThemeBackend.text
                text: monthCard.hoverIndex >= 0
                    ? (middleSection.tab.formatDateFromIso(monthCard.hoverDateStr) + "  " + middleSection.tab.formatTooltipTime(monthCard.hoverTotal))
                    : ""
            }
        }
    }
}
