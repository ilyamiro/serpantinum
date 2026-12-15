import QtQuick
import QtQuick.Layouts
import "../../../"
import "../../../reusables"

Item {
    id: dockButton
    required property var face
    required property var model
    required property int index
    property bool pinned: true

    readonly property real btnSize: face.btnSize
    readonly property int cornerRadius: Math.round(btnSize * 0.28)
    property real popScale: 1.0
    property real flashOpacity: 0.0

    implicitWidth: btnSize
    implicitHeight: btnSize
    Layout.preferredWidth: btnSize
    Layout.preferredHeight: btnSize
    Layout.alignment: Qt.AlignCenter

    readonly property var runningInfo: {
        let _rev = face.runningInfoRevision;
        return face.getRunningInfoForApp(model.desktop_id);
    }
    readonly property bool previewSampleRunning: face.isPreview && pinned && index === 0
    readonly property bool isAppRunning: (runningInfo !== null && runningInfo.hasWindows) || previewSampleRunning
    readonly property bool isAppFocused: runningInfo !== null ? runningInfo.isFocused : previewSampleRunning
    readonly property int appWindowCount: runningInfo !== null ? runningInfo.count : (previewSampleRunning ? 1 : 0)
    readonly property bool isOnlyElsewhere: runningInfo !== null && runningInfo.count === 0 && runningInfo.elsewhere.length > 0

    function openAppMenu(mode) {
        if (face.isPreview || typeof DockAppMenuController === "undefined" || !face.barWindow) return;
        let pt = dockButton.mapToItem(null, 0, 0);
        let origin = SurfaceRegistry.windowOrigin(face.barWindow, face.barWindow.screen);
        let globX = origin.x + pt.x + (dockButton.width / 2);
        let globY = origin.y + pt.y + (dockButton.height / 2);
        let info = face.getRunningInfoForApp(model.desktop_id);
        let winList = [];
        if (info) {
            if (info.here) winList = winList.concat(info.here);
            if (info.elsewhere) winList = winList.concat(info.elsewhere);
        }
        let fn = mode === "show" ? DockAppMenuController.show : DockAppMenuController.toggle;
        fn(
            face.barWindow.screen,
            globX,
            globY,
            face.barPosition,
            model.desktop_id,
            model.name || (info ? info.appId : ""),
            model.icon || "",
            dockButton.pinned,
            winList,
            dockButton.width,
            "bardock"
        );
    }

    Rectangle {
        id: btnShape
        anchors.fill: parent
        radius: dockButton.cornerRadius
        clip: true
        color: !face.showButtonBox
            ? (ThemeBackend.liquidGlass && (btnMa.pressed || btnMa.containsMouse) ? (btnMa.pressed ? ThemeBackend.glassPlatterPressed : ThemeBackend.glassPlatterHover) : "transparent")
            : (ThemeBackend.liquidGlass
                ? (btnMa.pressed ? ThemeBackend.glassPlatterPressed : (btnMa.containsMouse ? ThemeBackend.glassPlatterHover : ThemeBackend.glassPlatter))
                : Qt.alpha(btnMa.pressed ? Qt.darker(ThemeBackend.surface0, 1.12) : (btnMa.containsMouse ? Qt.lighter(ThemeBackend.surface0, 1.12) : ThemeBackend.surface0), face.barOpacity))
        border.width: ThemeBackend.liquidGlass && face.showButtonBox ? 1 : 0
        border.color: ThemeBackend.glassSubtleBorder

        Behavior on color {
            ColorAnimation { duration: 150 }
        }

        transformOrigin: Item.Center
        scale: (btnMa.pressed ? 0.94 : (btnMa.containsMouse ? 1.07 : 1.0)) * dockButton.popScale
        Behavior on scale {
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }

        SequentialAnimation {
            id: btnPopAnim
            NumberAnimation { target: dockButton; property: "popScale"; to: 1.08; duration: 100; easing.type: Easing.OutQuad }
            NumberAnimation { target: dockButton; property: "popScale"; to: 1.0; duration: 320; easing.type: Easing.OutQuint }
        }

        Image {
            id: appIcon
            anchors.fill: parent
            anchors.margins: !face.showButtonBox ? Math.max(1, Math.round(dockButton.btnSize * 0.06)) : Math.max(2, Math.round(dockButton.btnSize * 0.14))
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            smooth: true
            mipmap: true
            sourceSize: {
                let sz = Math.max(1, Math.ceil(dockButton.btnSize * 1.5 * (Screen.devicePixelRatio || 1)));
                return Qt.size(sz, sz);
            }
            property bool failedLoad: false

            visible: source !== "" && status === Image.Ready && !failedLoad && !AppMatcher.iconMissing(source)
            source: AppMatcher.iconSource(model.icon || "")

            onSourceChanged: failedLoad = false
            onStatusChanged: {
                if (status === Image.Error) failedLoad = true;
            }
        }

        Text {
            anchors.centerIn: parent
            visible: !appIcon.visible && appIcon.status !== Image.Loading
            text: model.name ? model.name.charAt(0).toUpperCase() : "?"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: Math.max(10, Math.round(dockButton.btnSize * 0.42))
            font.weight: Font.Bold
            color: ThemeBackend.text
        }

        Rectangle {
            anchors.fill: parent
            radius: dockButton.cornerRadius
            color: "#ffffff"
            visible: face.showButtonBox && dockButton.flashOpacity > 0.001
            opacity: dockButton.flashOpacity
        }

        NumberAnimation {
            id: btnFlashAnim
            target: dockButton
            property: "flashOpacity"
            to: 0
            duration: 360
            easing.type: Easing.OutExpo
        }
    }

    Item {
        id: indicatorContainer
        visible: face.dockShowRunningIndicators && dockButton.isAppRunning
        opacity: visible ? 1.0 : 0.0
        Behavior on opacity {
            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }

        readonly property real dotSize: Math.max(2, face.s(2.5))
        readonly property real pillLength: Math.max(8, face.s(10))
        readonly property real edgeOffset: Math.max(1, face.s(1))

        anchors.horizontalCenter: !face.isVertical ? parent.horizontalCenter : undefined
        anchors.verticalCenter: face.isVertical ? parent.verticalCenter : undefined
        anchors.bottom: face.barPosition === "bottom" ? parent.bottom : undefined
        anchors.top: face.barPosition === "top" ? parent.top : undefined
        anchors.left: face.barPosition === "left" ? parent.left : undefined
        anchors.right: face.barPosition === "right" ? parent.right : undefined
        anchors.bottomMargin: face.barPosition === "bottom" ? edgeOffset : 0
        anchors.topMargin: face.barPosition === "top" ? edgeOffset : 0
        anchors.leftMargin: face.barPosition === "left" ? edgeOffset : 0
        anchors.rightMargin: face.barPosition === "right" ? edgeOffset : 0

        width: face.isVertical ? dotSize : Math.max(singlePill.visible ? pillLength : contentRow.implicitWidth, dotSize)
        height: face.isVertical ? Math.max(singlePill.visible ? pillLength : contentCol.implicitHeight, dotSize) : dotSize

        Rectangle {
            id: elsewhereRing
            visible: dockButton.isOnlyElsewhere
            anchors.centerIn: parent
            width: indicatorContainer.dotSize + 1
            height: width
            radius: width / 2
            color: "transparent"
            border.width: 1
            border.color: ThemeBackend.subtext0
        }

        Rectangle {
            id: singlePill
            visible: !dockButton.isOnlyElsewhere && dockButton.appWindowCount === 1 && dockButton.isAppFocused
            anchors.centerIn: parent
            width: face.isVertical ? indicatorContainer.dotSize : indicatorContainer.pillLength
            height: face.isVertical ? indicatorContainer.pillLength : indicatorContainer.dotSize
            radius: indicatorContainer.dotSize / 2
            color: face.moduleAccent

            Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        }

        Row {
            id: contentRow
            visible: !dockButton.isOnlyElsewhere && !singlePill.visible && !face.isVertical
            anchors.centerIn: parent
            spacing: Math.max(1.5, face.s(2))

            Repeater {
                model: Math.min(3, Math.max(1, dockButton.appWindowCount))
                delegate: Rectangle {
                    width: indicatorContainer.dotSize
                    height: indicatorContainer.dotSize
                    radius: width / 2
                    color: (index === 0 && dockButton.isAppFocused) ? face.moduleAccent : (index === 0 ? ThemeBackend.subtext0 : ThemeBackend.surface2)
                }
            }
        }

        Column {
            id: contentCol
            visible: !dockButton.isOnlyElsewhere && !singlePill.visible && face.isVertical
            anchors.centerIn: parent
            spacing: Math.max(1.5, face.s(2))

            Repeater {
                model: Math.min(3, Math.max(1, dockButton.appWindowCount))
                delegate: Rectangle {
                    width: indicatorContainer.dotSize
                    height: indicatorContainer.dotSize
                    radius: width / 2
                    color: (index === 0 && dockButton.isAppFocused) ? face.moduleAccent : (index === 0 ? ThemeBackend.subtext0 : ThemeBackend.surface2)
                }
            }
        }
    }

    MouseArea {
        id: btnMa
        anchors.fill: parent
        anchors.margins: -Math.round(face.itemSpacing / 2)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        pressAndHoldInterval: 350

        property bool heldTriggered: false
        property bool leftPressed: false

        onPressed: function(mouse) {
            heldTriggered = false;
            leftPressed = (mouse.button === Qt.LeftButton);
        }

        onPressAndHold: {
            if (face.isPreview || !leftPressed) return;
            heldTriggered = true;
            face.openBarDockSettings();
        }

        onClicked: function(mouse) {
            if (face.isPreview) return;
            if (mouse.wasHeld || heldTriggered) {
                heldTriggered = false;
                return;
            }

            if (mouse.button === Qt.MiddleButton) {
                if (dockButton.pinned) {
                    btnPopAnim.start();
                    dockButton.flashOpacity = 0.4;
                    btnFlashAnim.start();
                    if (typeof Sounds !== "undefined") Sounds.playSfx("reusables/iconbutton/click.wav");
                }
                face.launchApp(model.desktop_id);
                return;
            }

            if (mouse.button === Qt.RightButton) {
                dockButton.openAppMenu("toggle");
                return;
            }

            if (mouse.button === Qt.LeftButton) {
                if (typeof DockAppMenuController !== "undefined" && DockAppMenuController.isVisible && DockAppMenuController.source === "bardock" && !DockAppMenuController.isSameApp(DockAppMenuController.desktopId, model.desktop_id)) {
                    dockButton.openAppMenu("show");
                    return;
                }

                if (typeof DockAppMenuController !== "undefined" && DockAppMenuController.isVisible && DockAppMenuController.source === "bardock" && DockAppMenuController.isSameApp(DockAppMenuController.desktopId, model.desktop_id)) {
                    DockAppMenuController.hide();
                }

                if (dockButton.pinned) btnPopAnim.start();
                dockButton.flashOpacity = 0.4;
                btnFlashAnim.start();
                if (typeof Sounds !== "undefined") Sounds.playSfx("reusables/iconbutton/click.wav");
                face.activateOrLaunch(model.desktop_id, mouse.modifiers);
            }
        }
    }
}
