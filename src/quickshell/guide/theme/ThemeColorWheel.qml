import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../../"
import "../../reusables"

Item {
    id: wheelRoot
    required property var tab
    readonly property var rootObj: tab.rootObj

    readonly property var wheelColors: [
        { id: "red",    label: I18n.t("guide.theme.wheel.red", "Red"),       swatch: "#e8647c" },
        { id: "orange", label: I18n.t("guide.theme.wheel.orange", "Orange"), swatch: "#f59d62" },
        { id: "yellow", label: I18n.t("guide.theme.wheel.yellow", "Yellow"), swatch: "#f2d06b" },
        { id: "green",  label: I18n.t("guide.theme.wheel.green", "Green"),   swatch: "#7fd48c" },
        { id: "cyan",   label: I18n.t("guide.theme.wheel.cyan", "Cyan"),     swatch: "#66d1c6" },
        { id: "blue",   label: I18n.t("guide.theme.wheel.blue", "Blue"),     swatch: "#6da0f5" },
        { id: "purple", label: I18n.t("guide.theme.wheel.purple", "Purple"), swatch: "#b482f2" },
        { id: "pink",   label: I18n.t("guide.theme.wheel.pink", "Pink"),     swatch: "#f092c8" }
    ]

    readonly property string activeMode: tab.selectedLightnessMode
    readonly property string activeFamily: tab.selectedColorFamily
    readonly property var modeCounts: tab.wheelCounts[activeMode] || ({})
    readonly property int lightTotal: (tab.wheelCounts.light && tab.wheelCounts.light.total) ? tab.wheelCounts.light.total : 0
    readonly property int darkTotal: (tab.wheelCounts.dark && tab.wheelCounts.dark.total) ? tab.wheelCounts.dark.total : 0

    property real wheelAngle: 0
    property bool draggingWheel: false
    property int hoveredWedge: -1
    property bool hoveredNeutral: false

    readonly property int selectedWedgeIndex: {
        for (let i = 0; i < wheelColors.length; i++) {
            if (wheelColors[i].id === activeFamily) return i;
        }
        return -1;
    }

    readonly property var previewInfo: {
        if (hoveredWedge >= 0 && hoveredWedge < wheelColors.length) {
            let item = wheelColors[hoveredWedge];
            return {
                id: item.id,
                label: item.label,
                swatch: item.swatch,
                count: modeCounts[item.id] || 0,
                isNeutral: false,
                isPreview: item.id !== activeFamily
            };
        }
        if (hoveredNeutral) {
            return {
                id: "neutral",
                label: I18n.t("guide.theme.wheel.neutral", "Neutral"),
                swatch: ThemeBackend.overlay2,
                count: modeCounts.neutral || 0,
                isNeutral: true,
                isPreview: activeFamily !== "neutral"
            };
        }
        if (selectedWedgeIndex >= 0) {
            let item = wheelColors[selectedWedgeIndex];
            return {
                id: item.id,
                label: item.label,
                swatch: item.swatch,
                count: modeCounts[item.id] || 0,
                isNeutral: false,
                isPreview: false
            };
        }
        return {
            id: "neutral",
            label: I18n.t("guide.theme.wheel.neutral", "Neutral"),
            swatch: ThemeBackend.overlay2,
            count: modeCounts.neutral || 0,
            isNeutral: true,
            isPreview: false
        };
    }

    readonly property color pointerColor: {
        if (selectedWedgeIndex >= 0) return wheelColors[selectedWedgeIndex].swatch;
        return ThemeBackend.mauve;
    }

    function rotateToIndex(idx, instant) {
        if (idx < 0 || idx >= wheelColors.length) return;
        let desired = -idx * 45.0;
        let cur = wheelRoot.wheelAngle;
        let raw = ((desired - cur) % 360 + 360) % 360;
        let delta = raw > 180 ? raw - 360 : raw;
        if (instant) {
            wheelRoot.draggingWheel = true;
            wheelRoot.wheelAngle = cur + delta;
            wheelRoot.draggingWheel = false;
        } else {
            wheelRoot.wheelAngle = cur + delta;
        }
    }

    function playClickSfx() {
        if (typeof Sounds !== "undefined") {
            Sounds.playSfx("reusables/clickbutton/click.wav");
        }
    }

    onSelectedWedgeIndexChanged: {
        if (selectedWedgeIndex >= 0) {
            rotateToIndex(selectedWedgeIndex, false);
        }
    }

    Component.onCompleted: {
        if (selectedWedgeIndex >= 0) {
            rotateToIndex(selectedWedgeIndex, true);
        }
    }

    Layout.fillWidth: true
    implicitHeight: wheelSectionCol.implicitHeight

    ColumnLayout {
        id: wheelSectionCol
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: rootObj.s(10)

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: rootObj.s(26)

            // Left side: Light mode button
            Rectangle {
                id: lightBtn
                readonly property bool active: wheelRoot.activeMode === "light"
                readonly property bool hovered: lightMouse.containsMouse
                property real flashOpacity: 0.0
                property real popScale: 1.0

                Layout.alignment: Qt.AlignVCenter
                implicitWidth: rootObj.s(114)
                implicitHeight: rootObj.s(82)
                radius: ThemeBackend.borderRadius
                color: lightGlass.active
                    ? "transparent"
                    : (active
                        ? ThemeBackend.mauve
                        : (hovered ? Qt.alpha(ThemeBackend.surface1, 0.78) : Qt.alpha(ThemeBackend.surface0, 0.75)))
                border.width: active ? rootObj.s(2) : 1
                border.color: active
                    ? (lightGlass.active ? ThemeBackend.mauve : Qt.lighter(ThemeBackend.mauve, 1.12))
                    : Qt.alpha(ThemeBackend.surface2, hovered ? 0.65 : 0.4)
                scale: (lightMouse.pressed ? 0.96 : (hovered ? 1.03 : 1.0)) * popScale

                Behavior on color { ColorAnimation { duration: 160 } }
                Behavior on border.color { ColorAnimation { duration: 160 } }
                Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }

                GlassFill {
                    id: lightGlass
                    anchors.fill: parent
                    radius: parent.radius
                    tintColor: lightBtn.active ? ThemeBackend.mauve : ThemeBackend.surface0
                    tintAmount: lightBtn.active ? 0.42 : (lightBtn.hovered ? 0.34 : 0.24)
                    press: lightMouse.pressed ? 0.8 : (lightBtn.hovered ? 0.2 : 0)
                    Behavior on tintAmount { NumberAnimation { duration: 150 } }
                    Behavior on press { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                }

                readonly property color fgColor: (lightBtn.active && !lightGlass.active) ? ThemeBackend.crust : ThemeBackend.text
                readonly property color subFgColor: (lightBtn.active && !lightGlass.active) ? Qt.alpha(ThemeBackend.crust, 0.78) : ThemeBackend.subtext0

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: rootObj.s(3)

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "󰖨"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: rootObj.s(22)
                        color: lightBtn.fgColor
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: I18n.t("guide.theme.mode.light", "Light")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(12)
                        font.bold: true
                        color: lightBtn.fgColor
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: wheelRoot.lightTotal + " " + (wheelRoot.lightTotal === 1 ? I18n.t("guide.theme.wheel.theme_one", "theme") : I18n.t("guide.theme.wheel.themes", "themes"))
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(10)
                        color: lightBtn.subFgColor
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "#ffffff"
                    opacity: lightBtn.flashOpacity
                    visible: !lightGlass.active
                    PropertyAnimation on opacity { id: lightFlash; to: 0; duration: 380; easing.type: Easing.OutExpo }
                }

                SequentialAnimation {
                    id: lightPop
                    NumberAnimation { target: lightBtn; property: "popScale"; to: 1.04; duration: 90; easing.type: Easing.OutQuad }
                    NumberAnimation { target: lightBtn; property: "popScale"; to: 1.0; duration: 360; easing.type: Easing.OutQuint }
                }

                MouseArea {
                    id: lightMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        lightPop.start();
                        lightBtn.flashOpacity = 0.16;
                        lightFlash.start();
                        wheelRoot.playClickSfx();
                        wheelRoot.tab.setWheelMode("light");
                    }
                }
            }

            // Center: Rotating Color Wheel
            Item {
                id: wheelStage
                readonly property real wheelSize: rootObj.s(208)
                readonly property real cx: wheelSize / 2
                readonly property real cy: wheelSize / 2
                readonly property real innerR: wheelSize * 0.245
                readonly property real outerR: wheelSize * 0.425
                readonly property real hubDiameter: wheelSize * 0.415

                Layout.alignment: Qt.AlignVCenter
                implicitWidth: wheelSize
                implicitHeight: wheelSize + rootObj.s(14)

                // Top 12 o'clock selection pointer
                Item {
                    id: topPointer
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    width: rootObj.s(16)
                    height: rootObj.s(11)
                    z: 10

                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeWidth: 0
                            strokeColor: "transparent"
                            fillColor: wheelRoot.pointerColor
                            Behavior on fillColor { ColorAnimation { duration: 220 } }
                            startX: topPointer.width * 0.12
                            startY: topPointer.height * 0.1
                            PathLine { x: topPointer.width * 0.88; y: topPointer.height * 0.1 }
                            PathLine { x: topPointer.width * 0.5; y: topPointer.height * 0.95 }
                            PathLine { x: topPointer.width * 0.12; y: topPointer.height * 0.1 }
                        }
                    }
                }

                // Wheel body container
                Item {
                    id: wheelContainer
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    width: wheelStage.wheelSize
                    height: wheelStage.wheelSize

                    // Subtle recessed track bed behind the wheel
                    Rectangle {
                        anchors.centerIn: parent
                        width: wheelStage.outerR * 2 + rootObj.s(14)
                        height: width
                        radius: width / 2
                        color: Qt.alpha(ThemeBackend.mantle, 0.72)
                        border.width: 1
                        border.color: Qt.alpha(ThemeBackend.surface2, 0.35)
                    }

                    // Rotating wedges layer
                    Item {
                        id: rotatingRing
                        anchors.fill: parent
                        rotation: wheelRoot.wheelAngle

                        Behavior on rotation {
                            enabled: !wheelRoot.draggingWheel
                            NumberAnimation {
                                duration: 480
                                easing.type: Easing.OutBack
                                easing.overshoot: 0.36
                            }
                        }

                        Repeater {
                            model: wheelRoot.wheelColors

                            Item {
                                id: wedgeItem
                                required property var modelData
                                required property int index
                                anchors.fill: parent

                                readonly property int themeCount: wheelRoot.modeCounts[modelData.id] || 0
                                readonly property bool isSelected: wheelRoot.activeFamily === modelData.id
                                readonly property bool isHovered: wheelRoot.hoveredWedge === index
                                readonly property bool hasThemes: themeCount > 0

                                readonly property real gapDeg: 2.8
                                readonly property real centerDeg: -90.0 + index * 45.0
                                readonly property real startRad: (centerDeg - (45.0 - gapDeg) / 2.0) * Math.PI / 180.0
                                readonly property real endRad: (centerDeg + (45.0 - gapDeg) / 2.0) * Math.PI / 180.0
                                readonly property real midRad: centerDeg * Math.PI / 180.0

                                property real currentOuterR: wheelStage.outerR + (isSelected ? rootObj.s(6.5) : (isHovered ? rootObj.s(4) : 0))
                                property real currentInnerR: wheelStage.innerR - (isSelected ? rootObj.s(1.5) : 0)

                                Behavior on currentOuterR {
                                    NumberAnimation { duration: 220; easing.type: Easing.OutQuint }
                                }
                                Behavior on currentInnerR {
                                    NumberAnimation { duration: 220; easing.type: Easing.OutQuint }
                                }

                                Shape {
                                    anchors.fill: parent
                                    preferredRendererType: Shape.CurveRenderer
                                    opacity: !wedgeItem.hasThemes
                                        ? (wedgeItem.isSelected ? 0.52 : (wedgeItem.isHovered ? 0.42 : 0.22))
                                        : (wedgeItem.isSelected ? 1.0 : (wedgeItem.isHovered ? 0.96 : 0.82))
                                    Behavior on opacity { NumberAnimation { duration: 180 } }

                                    ShapePath {
                                        strokeWidth: wedgeItem.isSelected ? rootObj.s(1.8) : (wedgeItem.isHovered ? rootObj.s(1.1) : 0)
                                        strokeColor: wedgeItem.isSelected
                                            ? Qt.alpha("#ffffff", 0.82)
                                            : Qt.alpha("#ffffff", 0.45)
                                        joinStyle: ShapePath.RoundJoin
                                        fillColor: wedgeItem.modelData.swatch

                                        startX: wheelStage.cx + wedgeItem.currentOuterR * Math.cos(wedgeItem.startRad)
                                        startY: wheelStage.cy + wedgeItem.currentOuterR * Math.sin(wedgeItem.startRad)

                                        PathArc {
                                            x: wheelStage.cx + wedgeItem.currentOuterR * Math.cos(wedgeItem.endRad)
                                            y: wheelStage.cy + wedgeItem.currentOuterR * Math.sin(wedgeItem.endRad)
                                            radiusX: wedgeItem.currentOuterR
                                            radiusY: wedgeItem.currentOuterR
                                            direction: PathArc.Clockwise
                                            useLargeArc: false
                                        }

                                        PathLine {
                                            x: wheelStage.cx + wedgeItem.currentInnerR * Math.cos(wedgeItem.endRad)
                                            y: wheelStage.cy + wedgeItem.currentInnerR * Math.sin(wedgeItem.endRad)
                                        }

                                        PathArc {
                                            x: wheelStage.cx + wedgeItem.currentInnerR * Math.cos(wedgeItem.startRad)
                                            y: wheelStage.cy + wedgeItem.currentInnerR * Math.sin(wedgeItem.startRad)
                                            radiusX: wedgeItem.currentInnerR
                                            radiusY: wedgeItem.currentInnerR
                                            direction: PathArc.Counterclockwise
                                            useLargeArc: false
                                        }

                                        PathLine {
                                            x: wheelStage.cx + wedgeItem.currentOuterR * Math.cos(wedgeItem.startRad)
                                            y: wheelStage.cy + wedgeItem.currentOuterR * Math.sin(wedgeItem.startRad)
                                        }
                                    }
                                }

                                // Subtle bright indicator pip on the active wedge
                                Rectangle {
                                    readonly property real pipR: (wedgeItem.currentInnerR + wedgeItem.currentOuterR) / 2
                                    width: wedgeItem.isSelected ? rootObj.s(7) : 0
                                    height: width
                                    radius: width / 2
                                    x: wheelStage.cx + pipR * Math.cos(wedgeItem.midRad) - width / 2
                                    y: wheelStage.cy + pipR * Math.sin(wedgeItem.midRad) - height / 2
                                    color: "#ffffff"
                                    opacity: wedgeItem.isSelected ? 0.92 : 0.0
                                    Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
                                    Behavior on opacity { NumberAnimation { duration: 180 } }
                                }
                            }
                        }
                    }

                    // Non-rotating Center Hub (Neutral / Classic themes)
                    Rectangle {
                        id: centerHub
                        readonly property bool isSelected: wheelRoot.activeFamily === "neutral"
                        readonly property int neutralCount: wheelRoot.modeCounts.neutral || 0
                        property real popScale: 1.0

                        anchors.centerIn: parent
                        width: wheelStage.hubDiameter
                        height: width
                        radius: width / 2
                        z: 5
                        color: isSelected
                            ? Qt.tint(ThemeBackend.mantle, Qt.alpha(ThemeBackend.mauve, 0.16))
                            : (wheelRoot.hoveredNeutral ? ThemeBackend.surface0 : ThemeBackend.mantle)
                        border.width: isSelected ? rootObj.s(2) : 1
                        border.color: isSelected
                            ? ThemeBackend.mauve
                            : Qt.alpha(ThemeBackend.surface2, wheelRoot.hoveredNeutral ? 0.8 : 0.5)
                        scale: (wheelRoot.hoveredNeutral ? 1.04 : 1.0) * popScale

                        Behavior on color { ColorAnimation { duration: 160 } }
                        Behavior on border.color { ColorAnimation { duration: 160 } }
                        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }

                        SequentialAnimation {
                            id: hubPop
                            NumberAnimation { target: centerHub; property: "popScale"; to: 1.06; duration: 90; easing.type: Easing.OutQuad }
                            NumberAnimation { target: centerHub; property: "popScale"; to: 1.0; duration: 360; easing.type: Easing.OutQuint }
                        }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: rootObj.s(1)

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "󰔎"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: rootObj.s(18)
                                color: centerHub.isSelected ? ThemeBackend.mauve : ThemeBackend.subtext0
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: I18n.t("guide.theme.wheel.neutral", "Neutral")
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: rootObj.s(10)
                                font.bold: centerHub.isSelected
                                color: centerHub.isSelected ? ThemeBackend.text : ThemeBackend.subtext1
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: String(centerHub.neutralCount)
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: rootObj.s(9)
                                color: ThemeBackend.subtext0
                            }
                        }
                    }

                    // Unified polar interaction area (click wedge, click center hub, or drag to spin!)
                    MouseArea {
                        id: wheelMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        z: 8
                        cursorShape: (wheelRoot.hoveredWedge >= 0 || wheelRoot.hoveredNeutral)
                            ? (wheelRoot.draggingWheel ? Qt.ClosedHandCursor : Qt.PointingHandCursor)
                            : Qt.ArrowCursor

                        property real pressX: 0
                        property real pressY: 0
                        property real prevMouseDeg: 0
                        property bool pressOnRing: false
                        property bool pressOnHub: false
                        property bool didDrag: false

                        function polarInfo(mx, my) {
                            let dx = mx - wheelStage.cx;
                            let dy = my - wheelStage.cy;
                            let dist = Math.sqrt(dx * dx + dy * dy);
                            let screenDeg = Math.atan2(dy, dx) * 180.0 / Math.PI;
                            let hubR = wheelStage.hubDiameter / 2.0;

                            if (dist <= hubR) {
                                return { zone: "hub", index: -1, screenDeg: screenDeg };
                            }
                            if (dist >= wheelStage.innerR - rootObj.s(2) && dist <= wheelStage.outerR + rootObj.s(10)) {
                                let localDeg = screenDeg - wheelRoot.wheelAngle;
                                let shifted = ((localDeg + 112.5) % 360 + 360) % 360;
                                let idx = Math.floor(shifted / 45.0) % wheelRoot.wheelColors.length;
                                return { zone: "ring", index: idx, screenDeg: screenDeg };
                            }
                            return { zone: "none", index: -1, screenDeg: screenDeg };
                        }

                        function updateHover(mx, my) {
                            let info = polarInfo(mx, my);
                            wheelRoot.hoveredNeutral = (info.zone === "hub");
                            wheelRoot.hoveredWedge = (info.zone === "ring") ? info.index : -1;
                        }

                        onExited: {
                            if (!pressed) {
                                wheelRoot.hoveredWedge = -1;
                                wheelRoot.hoveredNeutral = false;
                            }
                        }

                        onPressed: function(mouse) {
                            let info = polarInfo(mouse.x, mouse.y);
                            pressX = mouse.x;
                            pressY = mouse.y;
                            didDrag = false;
                            pressOnHub = (info.zone === "hub");
                            pressOnRing = (info.zone === "ring");
                            if (pressOnRing) {
                                prevMouseDeg = info.screenDeg;
                            } else if (!pressOnHub) {
                                mouse.accepted = false;
                            }
                        }

                        onPositionChanged: function(mouse) {
                            if (!pressed) {
                                updateHover(mouse.x, mouse.y);
                                return;
                            }
                            if (pressOnRing) {
                                let dx = mouse.x - pressX;
                                let dy = mouse.y - pressY;
                                let moveDist = Math.sqrt(dx * dx + dy * dy);
                                if (!didDrag && moveDist > rootObj.s(8)) {
                                    didDrag = true;
                                    wheelRoot.draggingWheel = true;
                                    prevMouseDeg = Math.atan2(mouse.y - wheelStage.cy, mouse.x - wheelStage.cx) * 180.0 / Math.PI;
                                }
                                if (didDrag) {
                                    let curDeg = Math.atan2(mouse.y - wheelStage.cy, mouse.x - wheelStage.cx) * 180.0 / Math.PI;
                                    let diff = curDeg - prevMouseDeg;
                                    if (diff > 180) diff -= 360;
                                    if (diff < -180) diff += 360;
                                    prevMouseDeg = curDeg;
                                    wheelRoot.wheelAngle = wheelRoot.wheelAngle + diff;
                                }
                            }
                        }

                        onReleased: function(mouse) {
                            if (didDrag && pressOnRing) {
                                wheelRoot.draggingWheel = false;
                                let localAtTop = -90.0 - wheelRoot.wheelAngle;
                                let shifted = ((localAtTop + 112.5) % 360 + 360) % 360;
                                let topIdx = Math.floor(shifted / 45.0) % wheelRoot.wheelColors.length;
                                wheelRoot.playClickSfx();
                                wheelRoot.tab.setWheelColor(wheelRoot.wheelColors[topIdx].id);
                                wheelRoot.rotateToIndex(topIdx, false);
                                updateHover(mouse.x, mouse.y);
                                return;
                            }

                            let info = polarInfo(mouse.x, mouse.y);
                            if (pressOnHub && info.zone === "hub") {
                                hubPop.start();
                                wheelRoot.playClickSfx();
                                wheelRoot.tab.setWheelColor("neutral");
                            } else if (pressOnRing && info.zone === "ring" && info.index >= 0) {
                                wheelRoot.playClickSfx();
                                wheelRoot.tab.setWheelColor(wheelRoot.wheelColors[info.index].id);
                                wheelRoot.rotateToIndex(info.index, false);
                            }
                            updateHover(mouse.x, mouse.y);
                        }

                        onCanceled: {
                            wheelRoot.draggingWheel = false;
                            wheelRoot.hoveredWedge = -1;
                            wheelRoot.hoveredNeutral = false;
                        }
                    }
                }
            }

            // Right side: Dark mode button
            Rectangle {
                id: darkBtn
                readonly property bool active: wheelRoot.activeMode === "dark"
                readonly property bool hovered: darkMouse.containsMouse
                property real flashOpacity: 0.0
                property real popScale: 1.0

                Layout.alignment: Qt.AlignVCenter
                implicitWidth: rootObj.s(114)
                implicitHeight: rootObj.s(82)
                radius: ThemeBackend.borderRadius
                color: darkGlass.active
                    ? "transparent"
                    : (active
                        ? ThemeBackend.mauve
                        : (hovered ? Qt.alpha(ThemeBackend.surface1, 0.78) : Qt.alpha(ThemeBackend.surface0, 0.75)))
                border.width: active ? rootObj.s(2) : 1
                border.color: active
                    ? (darkGlass.active ? ThemeBackend.mauve : Qt.lighter(ThemeBackend.mauve, 1.12))
                    : Qt.alpha(ThemeBackend.surface2, hovered ? 0.65 : 0.4)
                scale: (darkMouse.pressed ? 0.96 : (hovered ? 1.03 : 1.0)) * popScale

                Behavior on color { ColorAnimation { duration: 160 } }
                Behavior on border.color { ColorAnimation { duration: 160 } }
                Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }

                GlassFill {
                    id: darkGlass
                    anchors.fill: parent
                    radius: parent.radius
                    tintColor: darkBtn.active ? ThemeBackend.mauve : ThemeBackend.surface0
                    tintAmount: darkBtn.active ? 0.42 : (darkBtn.hovered ? 0.34 : 0.24)
                    press: darkMouse.pressed ? 0.8 : (darkBtn.hovered ? 0.2 : 0)
                    Behavior on tintAmount { NumberAnimation { duration: 150 } }
                    Behavior on press { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                }

                readonly property color fgColor: (darkBtn.active && !darkGlass.active) ? ThemeBackend.crust : ThemeBackend.text
                readonly property color subFgColor: (darkBtn.active && !darkGlass.active) ? Qt.alpha(ThemeBackend.crust, 0.78) : ThemeBackend.subtext0

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: rootObj.s(3)

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "󰖔"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: rootObj.s(22)
                        color: darkBtn.fgColor
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: I18n.t("guide.theme.mode.dark", "Dark")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(12)
                        font.bold: true
                        color: darkBtn.fgColor
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: wheelRoot.darkTotal + " " + (wheelRoot.darkTotal === 1 ? I18n.t("guide.theme.wheel.theme_one", "theme") : I18n.t("guide.theme.wheel.themes", "themes"))
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(10)
                        color: darkBtn.subFgColor
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "#ffffff"
                    opacity: darkBtn.flashOpacity
                    visible: !darkGlass.active
                    PropertyAnimation on opacity { id: darkFlash; to: 0; duration: 380; easing.type: Easing.OutExpo }
                }

                SequentialAnimation {
                    id: darkPop
                    NumberAnimation { target: darkBtn; property: "popScale"; to: 1.04; duration: 90; easing.type: Easing.OutQuad }
                    NumberAnimation { target: darkBtn; property: "popScale"; to: 1.0; duration: 360; easing.type: Easing.OutQuint }
                }

                MouseArea {
                    id: darkMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        darkPop.start();
                        darkBtn.flashOpacity = 0.16;
                        darkFlash.start();
                        wheelRoot.playClickSfx();
                        wheelRoot.tab.setWheelMode("dark");
                    }
                }
            }
        }

        // Active / hovered category status pill below the wheel
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: statusRow.implicitWidth + rootObj.s(22)
            implicitHeight: rootObj.s(28)
            radius: height / 2
            color: Qt.alpha(ThemeBackend.mantle, 0.72)
            border.width: 1
            border.color: wheelRoot.previewInfo.isPreview
                ? Qt.alpha(wheelRoot.previewInfo.swatch, 0.55)
                : Qt.alpha(ThemeBackend.surface2, 0.45)
            Behavior on border.color { ColorAnimation { duration: 160 } }

            RowLayout {
                id: statusRow
                anchors.centerIn: parent
                spacing: rootObj.s(7)

                Rectangle {
                    Layout.preferredWidth: rootObj.s(10)
                    Layout.preferredHeight: rootObj.s(10)
                    Layout.alignment: Qt.AlignVCenter
                    radius: rootObj.s(5)
                    color: wheelRoot.previewInfo.swatch
                    border.width: 1
                    border.color: Qt.alpha(ThemeBackend.text, 0.22)
                    Behavior on color { ColorAnimation { duration: 160 } }
                }

                Text {
                    text: wheelRoot.previewInfo.label
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(12)
                    font.bold: true
                    color: ThemeBackend.text
                }

                Text {
                    text: "·"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(12)
                    color: ThemeBackend.overlay1
                }

                Text {
                    readonly property string modeWord: wheelRoot.activeMode === "light"
                        ? I18n.t("guide.theme.mode.light", "Light").toLowerCase()
                        : I18n.t("guide.theme.mode.dark", "Dark").toLowerCase()
                    text: wheelRoot.previewInfo.count + " " + modeWord + " " + (wheelRoot.previewInfo.count === 1 ? I18n.t("guide.theme.wheel.theme_one", "theme") : I18n.t("guide.theme.wheel.themes", "themes"))
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(11)
                    color: ThemeBackend.subtext0
                }
            }
        }
    }
}
