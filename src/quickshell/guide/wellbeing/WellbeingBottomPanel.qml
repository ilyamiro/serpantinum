import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"
import "../../reusables/inputs"

Item {
    id: bottomPanel
    required property var tab
    readonly property var rootObj: tab.rootObj
    readonly property real detailHeight: appDetailLoader.item ? appDetailLoader.item.implicitHeight : rootObj.s(300)

    Layout.fillWidth: true
    Layout.fillHeight: false
    Layout.preferredHeight: appList.implicitHeight * (1.0 - tab.appViewFocus) + detailHeight * tab.appViewFocus

    Column {
        id: appList
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: rootObj.s(8)

        opacity: 1.0 - bottomPanel.tab.appViewFocus
        visible: opacity > 0
        transform: Translate { x: rootObj.s(-16) * bottomPanel.tab.appViewFocus }

        Rectangle {
            visible: bottomPanel.tab.appListModel.count === 0 && !bottomPanel.tab.loadingData && !bottomPanel.tab.loadFailed
            width: appList.width
            implicitHeight: emptyCol.implicitHeight + rootObj.s(36)
            radius: ThemeBackend.borderRadius
            color: emptyGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

            GlassFill {
                id: emptyGlass
                anchors.fill: parent
                radius: parent.radius
                tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
                tintAmount: 0.25
            }

            ColumnLayout {
                id: emptyCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: rootObj.s(18)
                spacing: rootObj.s(4)

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: rootObj.s(24)
                    color: bottomPanel.tab.textSub
                    text: "󰔛"
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.DemiBold
                    font.pixelSize: rootObj.s(13)
                    color: bottomPanel.tab.textMain
                    text: I18n.t("guide.wellbeing.no_data")
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(12)
                    color: bottomPanel.tab.textSub
                    text: I18n.t("guide.wellbeing.empty_day_hint", "Activity appears here once screen time is recorded for this day")
                }
            }
        }

        Repeater {
            model: bottomPanel.tab.appListModel

            delegate: Rectangle {
                id: appDelegateCard
                readonly property bool highlighted: rowMa.containsMouse || appDelegateCard.activeFocus

                width: appList.width
                height: rootObj.s(54)
                radius: ThemeBackend.borderRadius
                activeFocusOnTab: true
                color: gfRow.active ? "transparent" : (highlighted ? Qt.alpha(ThemeBackend.surface1, 0.7) : Qt.alpha(ThemeBackend.surface0, 0.4))

                Behavior on color { ColorAnimation { duration: 150 } }

                Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        bottomPanel.tab.selectApp(model.appClass, model.name, model.icon, false);
                        event.accepted = true;
                    }
                }

                GlassFill {
                    id: gfRow
                    anchors.fill: parent
                    radius: parent.radius
                    tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
                    tintAmount: 0.25
                    press: rowMa.pressed ? 0.8 : (appDelegateCard.highlighted ? 0.25 : 0)
                    Behavior on press { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    id: rowMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bottomPanel.tab.selectApp(model.appClass, model.name, model.icon, false)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: rootObj.s(12)
                    anchors.rightMargin: rootObj.s(14)
                    spacing: rootObj.s(10)

                    Rectangle {
                        id: iconWrapper
                        implicitWidth: rootObj.s(32)
                        implicitHeight: rootObj.s(32)
                        Layout.preferredWidth: rootObj.s(32)
                        Layout.preferredHeight: rootObj.s(32)
                        Layout.alignment: Qt.AlignVCenter
                        radius: Math.round(rootObj.s(32) * 0.28)
                        color: gf6.active ? "transparent" : ThemeBackend.surface1
                        clip: true

                        GlassFill {
                            id: gf6
                            anchors.fill: parent
                            radius: parent.radius
                            tintColor: ThemeBackend.surface1
                            tintAmount: 0.25
                        }

                        Image {
                            id: appRowIcon
                            anchors.fill: parent
                            anchors.margins: rootObj.s(4)
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            smooth: true
                            mipmap: true
                            sourceSize: {
                                let s = Math.max(1, Math.ceil(rootObj.s(32) * (Screen.devicePixelRatio || 1)));
                                return Qt.size(s, s);
                            }
                            visible: model.icon !== "" && status === Image.Ready && !AppMatcher.iconMissing(source)
                            source: AppMatcher.iconSource(model.icon || "")
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !appRowIcon.visible && appRowIcon.status !== Image.Loading
                            text: model.name ? model.name.charAt(0).toUpperCase() : "?"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: rootObj.s(13)
                            font.bold: true
                            color: bottomPanel.tab.textMain
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        Layout.bottomMargin: rootObj.s(4)
                        spacing: rootObj.s(6)

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: rootObj.s(8)

                            Text {
                                Layout.fillWidth: true
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.DemiBold
                                font.pixelSize: rootObj.s(13)
                                color: bottomPanel.tab.textMain
                                text: model.name
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: model.percent > 0
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Medium
                                font.pixelSize: rootObj.s(11)
                                font.features: ({ "tnum": 1 })
                                color: bottomPanel.tab.textSub
                                text: Math.round(model.percent) + "%"
                            }

                            Text {
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.DemiBold
                                font.pixelSize: rootObj.s(13)
                                font.features: ({ "tnum": 1 })
                                color: bottomPanel.tab.textMain
                                text: bottomPanel.tab.formatTimeList(model.seconds)
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            height: rootObj.s(6)

                            Rectangle {
                                anchors.fill: parent
                                radius: height / 2
                                color: pbTrack1.active ? "transparent" : ThemeBackend.surface1

                                GlassFill {
                                    id: pbTrack1
                                    anchors.fill: parent
                                    radius: parent.radius
                                    tintColor: ThemeBackend.surface1
                                    tintAmount: 0.22
                                }
                            }

                            Item {
                                height: parent.height
                                width: model.percent > 0 ? Math.max(rootObj.s(6), parent.width * (model.percent / 100.0)) : 0
                                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: height / 2
                                    color: ThemeBackend.mauve
                                    visible: !pbFill1.active
                                }

                                GlassFill {
                                    id: pbFill1
                                    anchors.fill: parent
                                    radius: height / 2
                                    forceClear: true
                                    tintColor: ThemeBackend.mauve
                                    tintAmount: 0.6
                                    tintStrength: 1.0
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Loader {
        id: appDetailLoader
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        active: bottomPanel.tab.selectedAppClass !== "" || bottomPanel.tab.appViewFocus > 0.001
        visible: active
        sourceComponent: ColumnLayout {
            id: appDetailCol
            width: appDetailLoader.width
            spacing: rootObj.s(8)

            opacity: bottomPanel.tab.appViewFocus
            visible: opacity > 0
            transform: Translate { x: rootObj.s(16) * (1 - bottomPanel.tab.appViewFocus) }

            Rectangle {
                id: appChartCard
                Layout.fillWidth: true
                Layout.preferredHeight: rootObj.s(236)
                radius: ThemeBackend.borderRadius
                color: gf7.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

                property int hoverSlot: -1

                GlassFill {
                    id: gf7
                    anchors.fill: parent
                    radius: parent.radius
                    tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
                    tintAmount: 0.25
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: rootObj.s(14)
                    spacing: rootObj.s(10)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: rootObj.s(8)

                        Text {
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: rootObj.s(14)
                            color: bottomPanel.tab.textAccent
                            text: "󰘖"
                        }

                        Text {
                            Layout.fillWidth: true
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.DemiBold
                            font.pixelSize: rootObj.s(13)
                            color: bottomPanel.tab.textMain
                            text: I18n.t("guide.wellbeing.daily_usage")
                        }

                        Text {
                            visible: bottomPanel.tab.maxHourlyTotal > 1
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Medium
                            font.pixelSize: rootObj.s(11)
                            font.features: ({ "tnum": 1 })
                            color: bottomPanel.tab.textSub
                            text: bottomPanel.tab.formatTooltipTime(bottomPanel.tab.maxHourlyTotal)
                        }
                    }

                    Item {
                        id: hourlyPlot
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        RowLayout {
                            anchors.fill: parent
                            spacing: rootObj.s(2)

                            Repeater {
                                model: 48
                                delegate: Item {
                                    id: hourSlot
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    readonly property real hourValue: bottomPanel.tab.hourlyData[index] || 0
                                    readonly property real fill: hourValue > 0 ? (hourValue / Math.max(bottomPanel.tab.maxHourlyTotal, 1)) : 0
                                    readonly property bool hovered: appChartCard.hoverSlot === index

                                    Rectangle {
                                        anchors.bottom: parent.bottom
                                        width: parent.width
                                        height: hourSlot.hourValue > 0 ? Math.max(rootObj.s(5), parent.height * hourSlot.fill) : rootObj.s(2)
                                        radius: hourSlot.hourValue > 0 ? rootObj.s(2) : rootObj.s(1)
                                        color: hourGlass.active ? "transparent" : (hourSlot.hourValue > 0 ? ThemeBackend.mauve : ThemeBackend.surface1)
                                        opacity: hourSlot.hovered ? 0.72 : (hourSlot.hourValue > 0 ? 1.0 : 0.7)

                                        GlassFill {
                                            id: hourGlass
                                            anchors.fill: parent
                                            radius: parent.radius
                                            forceClear: hourSlot.hourValue > 0
                                            tintColor: hourSlot.hourValue > 0 ? ThemeBackend.mauve : ThemeBackend.surface1
                                            tintAmount: hourSlot.hourValue > 0 ? 0.6 : 0.22
                                            tintStrength: 1.0
                                        }

                                        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                        Behavior on color { ColorAnimation { duration: 150 } }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            function track(mx) {
                                let slot = Math.floor((mx / Math.max(1, width)) * 48);
                                appChartCard.hoverSlot = (slot >= 0 && slot < 48) ? slot : -1;
                            }
                            onPositionChanged: function(m) { track(m.x); }
                            onEntered: track(mouseX)
                            onExited: appChartCard.hoverSlot = -1
                        }

                        Rectangle {
                            id: hourlyTip
                            readonly property bool active: appChartCard.hoverSlot >= 0
                            readonly property real val: active ? (bottomPanel.tab.hourlyData[appChartCard.hoverSlot] || 0) : 0
                            visible: active
                            z: 5
                            width: hourlyTipText.implicitWidth + rootObj.s(16)
                            height: hourlyTipText.implicitHeight + rootObj.s(10)
                            radius: rootObj.s(8)
                            color: ThemeBackend.base
                            x: Math.max(0, Math.min(hourlyPlot.width - width, ((appChartCard.hoverSlot + 0.5) / 48) * hourlyPlot.width - width / 2))
                            y: rootObj.s(2)

                            Text {
                                id: hourlyTipText
                                anchors.centerIn: parent
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.DemiBold
                                font.pixelSize: rootObj.s(11)
                                font.features: ({ "tnum": 1 })
                                color: ThemeBackend.text
                                text: hourlyTip.active
                                    ? (bottomPanel.tab.formatHalfHourRange(appChartCard.hoverSlot) + "  " + bottomPanel.tab.formatTooltipTime(hourlyTip.val))
                                    : ""
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        Repeater {
                            model: [0, 6, 12, 18, 24]
                            delegate: Item {
                                required property int modelData
                                required property int index
                                Layout.fillWidth: index < 4
                                implicitHeight: tickLbl.implicitHeight
                                implicitWidth: tickLbl.implicitWidth

                                Text {
                                    id: tickLbl
                                    anchors.left: index === 0 ? parent.left : undefined
                                    anchors.right: index === 4 ? parent.right : undefined
                                    anchors.horizontalCenter: (index > 0 && index < 4) ? parent.horizontalCenter : undefined
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Medium
                                    font.pixelSize: rootObj.s(11)
                                    font.features: ({ "tnum": 1 })
                                    color: bottomPanel.tab.textSub
                                    text: ScreenTime.formatHour(modelData)
                                }
                            }
                        }
                    }
                }
            }

            SettingsBlob {
                visible: bottomPanel.tab.selectedAppClass !== ""

                SettingsRow {
                    rootObj: bottomPanel.rootObj
                    searchable: false
                    icon: "󰔛"
                    title: I18n.t("guide.wellbeing.app_limit", "Daily limit")
                    description: bottomPanel.tab.isAppExcluded(bottomPanel.tab.selectedAppClass)
                        ? I18n.t("guide.wellbeing.app_excluded_note", "Excluded from tracking")
                        : I18n.t("guide.wellbeing.app_limit_desc", "Show a pause overlay when daily usage for this app reaches this limit")

                    NumberSelector {
                        id: appLimitSelector
                        visible: !bottomPanel.tab.isAppExcluded(bottomPanel.tab.selectedAppClass)
                        implicitWidth: bottomPanel.rootObj.s(150)
                        implicitHeight: bottomPanel.rootObj.s(32)
                        from: 0
                        to: 1440
                        stepSize: 5
                        decimals: 0
                        suffix: I18n.t("guide.wellbeing.unit_min", " min")
                        specialZeroText: I18n.t("guide.wellbeing.settings.off")
                        baseColor: ThemeBackend.surface1
                        accentColor: ThemeBackend.mauve
                        buttonColor: ThemeBackend.surface2
                        buttonTextColor: ThemeBackend.text
                        textColor: ThemeBackend.text
                        subTextColor: ThemeBackend.subtext0
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: bottomPanel.rootObj.s(11)
                        onValueChanged: {
                            let cls = bottomPanel.tab.selectedAppClass;
                            if (!cls) return;
                            let mins = Math.round(value);
                            if (mins !== Math.round(bottomPanel.tab.selectedAppLimitSeconds / 60)) {
                                bottomPanel.tab.setAppLimit(cls, mins * 60);
                            }
                        }

                        Binding {
                            target: appLimitSelector
                            property: "value"
                            value: Math.round(bottomPanel.tab.selectedAppLimitSeconds / 60)
                            when: !appLimitSelector.isEditing
                        }
                    }
                }
            }
        }
    }
}
