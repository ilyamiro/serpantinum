import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"

Column {
    id: details
    required property var tab
    readonly property var rootObj: tab.rootObj

    Layout.fillWidth: true
    spacing: rootObj.s(8)

    Rectangle {
        visible: details.tab.weekAppListModel.count === 0 && !details.tab.loadingData && !details.tab.loadFailed
        width: details.width
        implicitHeight: weekEmptyCol.implicitHeight + rootObj.s(36)
        radius: ThemeBackend.borderRadius
        color: weekEmptyGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

        GlassFill {
            id: weekEmptyGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
            tintAmount: 0.25
        }

        ColumnLayout {
            id: weekEmptyCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: rootObj.s(18)
            spacing: rootObj.s(4)

            Text {
                Layout.alignment: Qt.AlignHCenter
                font.family: ThemeBackend.iconFont
                font.pixelSize: rootObj.s(24)
                color: details.tab.textSub
                text: "󰔛"
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                font.family: ThemeBackend.fontFamily
                font.weight: Font.DemiBold
                font.pixelSize: rootObj.s(13)
                color: details.tab.textMain
                text: I18n.t("guide.wellbeing.no_data")
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                font.family: ThemeBackend.fontFamily
                font.pixelSize: rootObj.s(12)
                color: details.tab.textSub
                text: I18n.t("guide.wellbeing.empty_week_hint", "No screen time recorded for this week")
            }
        }
    }

    Repeater {
        model: details.tab.weekAppListModel

        delegate: Rectangle {
            id: weekAppDelegateCard
            readonly property bool highlighted: weekRowMa.containsMouse || weekAppDelegateCard.activeFocus

            width: details.width
            height: rootObj.s(54)
            radius: ThemeBackend.borderRadius
            activeFocusOnTab: true
            color: gfWeekRow.active ? "transparent" : (highlighted ? Qt.alpha(ThemeBackend.surface1, 0.7) : Qt.alpha(ThemeBackend.surface0, 0.4))

            Behavior on color { ColorAnimation { duration: 150 } }

            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                    details.tab.selectApp(model.appClass, model.name, model.icon, true);
                    event.accepted = true;
                }
            }

            GlassFill {
                id: gfWeekRow
                anchors.fill: parent
                radius: parent.radius
                tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
                tintAmount: 0.25
                press: weekRowMa.pressed ? 0.8 : (weekAppDelegateCard.highlighted ? 0.25 : 0)
                Behavior on press { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            }

            MouseArea {
                id: weekRowMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: details.tab.selectApp(model.appClass, model.name, model.icon, true)
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: rootObj.s(12)
                anchors.rightMargin: rootObj.s(14)
                spacing: rootObj.s(10)

                Rectangle {
                    implicitWidth: rootObj.s(32)
                    implicitHeight: rootObj.s(32)
                    Layout.preferredWidth: rootObj.s(32)
                    Layout.preferredHeight: rootObj.s(32)
                    Layout.alignment: Qt.AlignVCenter
                    radius: Math.round(rootObj.s(32) * 0.28)
                    color: gf11.active ? "transparent" : ThemeBackend.surface1
                    clip: true

                    GlassFill {
                        id: gf11
                        anchors.fill: parent
                        radius: parent.radius
                        tintColor: ThemeBackend.surface1
                        tintAmount: 0.25
                    }

                    Image {
                        id: weekAppIcon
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
                        visible: model.icon !== "" && status === Image.Ready && !AppMatcher.iconMissing(weekAppIcon)
                        source: AppMatcher.iconSource(model.icon || "")
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !weekAppIcon.visible && weekAppIcon.status !== Image.Loading
                        text: model.name ? model.name.charAt(0).toUpperCase() : "?"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(13)
                        font.bold: true
                        color: details.tab.textMain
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
                            color: details.tab.textMain
                            text: model.name
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: model.percent > 0
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Medium
                            font.pixelSize: rootObj.s(11)
                            font.features: ({ "tnum": 1 })
                            color: details.tab.textSub
                            text: Math.round(model.percent) + "%"
                        }

                        Text {
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.DemiBold
                            font.pixelSize: rootObj.s(13)
                            font.features: ({ "tnum": 1 })
                            color: details.tab.textMain
                            text: details.tab.formatTimeList(model.seconds)
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        height: rootObj.s(6)

                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: pbTrack2.active ? "transparent" : ThemeBackend.surface1

                            GlassFill {
                                id: pbTrack2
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
                                visible: !pbFill2.active
                            }

                            GlassFill {
                                id: pbFill2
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
