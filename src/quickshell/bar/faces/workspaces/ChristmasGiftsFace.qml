import QtQuick
import "../../../reusables"
import "../../../"
import "."

Item {
    id: face
    property var widget: null

    readonly property bool isVertical: widget ? widget.orientation === "vertical" : false
    readonly property bool compact: widget ? Boolean(widget.isCompact) : false

    function s(v) { return widget ? widget.s(v) : v; }

    readonly property int activeIdx: widget ? Number(widget.activeIndex) : -1
    readonly property var shownIndices: widget ? widget.shownIndices : []
    readonly property int shownCount: shownIndices ? shownIndices.length : 0

    readonly property real u: s(1)
    readonly property real box: s(compact ? 14 : 16)
    readonly property real bodyH: box * 0.72
    readonly property real lidH: box * 0.3
    readonly property real pitch: isVertical ? s(compact ? 23 : 26) : s(compact ? 20 : 23)
    readonly property real cross: s(compact ? 24 : 28)

    readonly property var wrapPalette: [Festive.red, Festive.green, Festive.blue, Festive.gold]
    readonly property var ribbonPalette: [Festive.gold, Festive.red, Festive.snow, Festive.red]

    readonly property real length: shownCount * pitch

    implicitWidth: isVertical ? cross : length
    implicitHeight: isVertical ? length : cross

    property real twinkle: 0

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }

    readonly property bool animating: Boolean(face.visible && face.widget && face.widget.moduleActive
        && face.activeIdx >= 0
        && (!face.widget.barWindow || face.widget.barWindow.isStartupReady !== false))

    property real rise: 0

    NumberAnimation on rise {
        running: face.animating
        from: 0
        to: 1
        duration: 2400
        loops: Animation.Infinite
    }

    SequentialAnimation {
        running: face.animating
        loops: Animation.Infinite
        NumberAnimation { target: face; property: "twinkle"; to: 1; duration: 1300; easing.type: Easing.InOutSine }
        NumberAnimation { target: face; property: "twinkle"; to: 0; duration: 1300; easing.type: Easing.InOutSine }
    }

    AxisFlow {
        id: wsLayout
        vertical: face.isVertical

        Repeater {
            model: face.widget ? (face.widget.slotModel || face.widget.workspaceCount) : 0

            delegate: WorkspaceSlot {
                id: slot
                widget: face.widget
                isVertical: face.isVertical
                cascadeBaseDelay: 0
                cascadeStepDelay: 55
                slideDuration: 500
                slideEasing: Easing.OutBack
                opacityDuration: 450

                readonly property real len: shown ? face.pitch : 0
                width: face.isVertical ? face.cross : len
                height: face.isVertical ? len : face.cross

                readonly property color wrap: face.wrapPalette[Math.max(0, index) % 4]
                readonly property color ribbon: face.ribbonPalette[Math.max(0, index) % 4]
                readonly property real litTarget: isActive ? 1.0 : (isOccupied ? 0.82 : (isHovered ? 0.45 : 0.14))
                property real lit: litTarget
                Behavior on lit { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

                readonly property color paper: face.mix(ThemeBackend.surface1, wrap, lit)
                readonly property color band: face.mix(Qt.lighter(ThemeBackend.surface2, 1.1), ribbon, lit)
                readonly property real bowShown: isActive ? 1.0 : (isOccupied ? 0.85 : 0.0)

                Item {
                    id: gift
                    width: face.box
                    height: face.lidH + face.bodyH
                    x: (slot.width - width) / 2
                    y: (slot.height - height) / 2 + face.box * 0.14
                    transformOrigin: Item.Bottom
                    scale: slot.pressed ? 0.9 : (slot.isActive ? 1.1 : (slot.isHovered ? 1.07 : 1.0))
                    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }

                    Rectangle {
                        anchors.centerIn: body
                        width: face.box * 1.35
                        height: width
                        radius: width / 2
                        color: Qt.alpha(slot.wrap, 0.05 + 0.04 * face.twinkle)
                        visible: slot.isActive
                    }

                    Item {
                        id: spill
                        width: face.box * 0.66
                        height: face.box * 0.55
                        x: (gift.width - width) / 2
                        y: face.lidH - height + face.u
                        opacity: slot.isActive ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.alpha(Festive.gold, 0) }
                                GradientStop { position: 1.0; color: Qt.alpha(Festive.gold, 0.32 + 0.16 * face.twinkle) }
                            }
                        }

                        Repeater {
                            model: 3
                            Rectangle {
                                required property int index
                                readonly property real p: (face.rise + index / 3) % 1
                                width: Math.max(1.5, face.u * (index === 1 ? 1.8 : 1.4))
                                height: width
                                radius: width / 2
                                color: index === 1 ? Festive.snow : Festive.gold
                                x: spill.width * (0.3 + 0.2 * index) - width / 2 + Math.sin((p + index * 0.4) * 6.283) * face.u * 1.2
                                y: spill.height - p * face.box * 0.62
                                opacity: Math.sin(p * Math.PI)
                            }
                        }
                    }

                    Rectangle {
                        id: body
                        y: face.lidH
                        width: parent.width
                        height: face.bodyH
                        radius: face.u * 2
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.lighter(slot.paper, 1.12) }
                            GradientStop { position: 1.0; color: Qt.darker(slot.paper, 1.18) }
                        }
                        border.width: Math.max(1, face.u * 0.8)
                        border.color: Qt.alpha(Qt.darker(slot.paper, 1.6), 0.55 + 0.3 * slot.lit)

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: face.box * 0.2
                            height: parent.height
                            color: slot.band
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: face.box * 0.16
                            color: slot.band
                        }
                    }

                    Item {
                        id: lid
                        x: -face.u
                        width: parent.width + face.u * 2
                        height: face.lidH
                        transformOrigin: Item.BottomLeft
                        y: slot.isActive ? -face.box * 0.24 : face.u * 0.6
                        rotation: slot.isActive ? (I18n.rtl ? 9 : -9) : 0
                        Behavior on y { NumberAnimation { duration: 380; easing.type: Easing.OutBack } }
                        Behavior on rotation { NumberAnimation { duration: 380; easing.type: Easing.OutBack } }

                        Rectangle {
                            anchors.fill: parent
                            radius: face.u * 2
                            color: Qt.lighter(slot.paper, 1.08)
                            border.width: Math.max(1, face.u * 0.8)
                            border.color: Qt.alpha(Qt.darker(slot.paper, 1.6), 0.55 + 0.3 * slot.lit)
                        }

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: face.box * 0.2
                            height: parent.height
                            color: Qt.lighter(slot.band, 1.06)
                        }

                        Rectangle {
                            x: face.u * 1.2
                            width: parent.width - face.u * 2.4
                            height: Math.max(1, face.u * 1.3)
                            radius: height / 2
                            color: Festive.snow
                            opacity: slot.isActive ? 0.0 : (0.5 + 0.4 * (1 - slot.lit))
                            Behavior on opacity { NumberAnimation { duration: 260 } }
                        }

                        Item {
                            id: bow
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.top
                            anchors.bottomMargin: -face.u * 1.2
                            width: face.box * 0.7
                            height: face.box * 0.36
                            opacity: slot.bowShown
                            scale: 0.6 + 0.4 * slot.bowShown + (slot.isActive ? 0.12 * face.twinkle : 0)
                            transformOrigin: Item.Bottom
                            Behavior on opacity { NumberAnimation { duration: 260 } }

                            Repeater {
                                model: 2
                                Rectangle {
                                    required property int index
                                    width: bow.width * 0.5
                                    height: bow.height * 0.78
                                    radius: height / 2
                                    x: index === 0 ? bow.width * 0.04 : bow.width * 0.46
                                    y: bow.height * 0.12
                                    rotation: index === 0 ? -28 : 28
                                    color: slot.band
                                    border.width: Math.max(1, face.u * 0.7)
                                    border.color: Qt.darker(slot.ribbon, 1.5)
                                }
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                width: bow.height * 0.5
                                height: width
                                radius: width / 2
                                color: Qt.lighter(slot.band, 1.1)
                                border.width: Math.max(1, face.u * 0.7)
                                border.color: Qt.darker(slot.ribbon, 1.5)
                            }
                        }
                    }

                    Item {
                        id: glint
                        visible: slot.isActive
                        width: face.u * 5
                        height: width
                        x: I18n.rtl ? -width * 0.6 : gift.width - width * 0.4
                        y: -face.box * 0.38
                        opacity: 0.3 + 0.7 * face.twinkle
                        scale: 0.7 + 0.45 * face.twinkle
                        rotation: 45 * face.twinkle

                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width
                            height: Math.max(1, face.u * 0.8)
                            radius: height / 2
                            color: Festive.gold
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.max(1, face.u * 0.8)
                            height: parent.height
                            radius: width / 2
                            color: Festive.gold
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width * 0.36
                            height: width
                            radius: width / 2
                            color: Festive.snow
                        }
                    }
                }
            }
        }
    }
}
