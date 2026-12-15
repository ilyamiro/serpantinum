import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../reusables"
import "../../../"
import "../../"
import "../christmas"

BarFaceBase {
    id: root

    readonly property bool showLayout: (barWindow && !isPreview) ? Boolean(barWindow.isStartupReady) : true

    property string menuStyle: String(readSetting("menuStyle", "", "button"))

    property var menuItems: {
        if (widget && widget !== root && widget.menuItems !== undefined) return widget.menuItems;
        let dummy = configRevision;
        let bs = (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) ? Config.rawSettings.bar : {};
        return BarModuleRegistry.menuItemsFromSettings(bs);
    }

    readonly property bool iconOnly: menuStyle === "icon"
    readonly property bool xmas: menuStyle === "christmas"
    readonly property real px: s(10) / 10
    readonly property bool decorActive: showLayout && moduleActive && root.visible && barShown

    readonly property var helpButton: {
        let dummy = menuRepeater.count;
        let found = null;
        for (let i = 0; i < menuRepeater.count; i++) {
            let it = menuRepeater.itemAt(i);
            if (!it) continue;
            if (it.itemId === "settings") return it;
            if (!found && it.itemId === "launcher") found = it;
        }
        return found || menuRepeater.itemAt(0);
    }

    readonly property var idleService: ShellRouter.idleService
    readonly property bool nightLightActive: (typeof Gamma !== "undefined") ? Gamma.anyEnabled : false
    readonly property bool caffeineActive: root.idleService ? root.idleService.caffeineActive : false

    function toggleNightLight() {
        if (typeof Gamma !== "undefined" && typeof Gamma.toggleAll === "function") {
            Gamma.toggleAll();
        }
    }

    function shuffleWallpaper(btn) {
        let scr = barWindow ? barWindow.screen : null;
        let transition = "circle";
        if (btn && scr && scr.width > 0 && scr.height > 0) {
            let pt = btn.mapToItem(null, btn.width / 2, btn.height / 2);
            let pos = barWindow.barPosition;
            let x = pt.x + (pos === "right" ? scr.width - barWindow.width : 0);
            let y = pt.y + (pos === "bottom" ? scr.height - barWindow.height : 0);
            transition = "circle:" + Math.max(0, Math.min(1, x / scr.width)) + ":" + Math.max(0, Math.min(1, y / scr.height));
        }
        Wallpaper.shuffle(scr && scr.name ? scr.name : "", transition);
    }

    function toggleCaffeine() {
        if (root.idleService && typeof root.idleService.toggleCaffeine === "function") {
            root.idleService.toggleCaffeine();
        }
    }

    function openColorPicker() {
        let scr = barWindow ? barWindow.screen : null;
        let args = ["bash", Caching.serpantinumDir + "/scripts/screenshot.sh", "--color-picker"];
        if (scr && scr.name) {
            args.push("--monitor", scr.name);
        }
        Quickshell.execDetached(args);
    }

    readonly property int menuCount: menuItems ? menuItems.length : 0
    readonly property real buttonsLength: menuCount > 0
        ? menuCount * (isVertical ? s(isCompact ? 28 : 30) : s(isCompact ? 30 : 32)) + (menuCount - 1) * s(isCompact ? 2 : 4)
        : 0
    property real targetLength: (!module || module.moduleActive) ? (buttonsLength + s(isCompact ? 6 : 8)) : 0

    implicitWidth: isVertical ? (parent ? parent.width : 0) : targetLength
    implicitHeight: isVertical ? targetLength : s(isCompact ? 28 : 30)

    component MenuButton: Item {
        id: menuBtn
        property string glyph: ""
        property bool active: false
        property color activeColor: ThemeBackend.peach
        property int glyphYOffset: 0
        property int slot: 0
        property string slotId: ""
        signal clicked()

        width: root.isVertical ? root.s(root.isCompact ? 28 : 30) : root.s(root.isCompact ? 30 : 32)
        height: root.s(root.isCompact ? 28 : 30)

        opacity: (root.isVertical || root.showLayout) ? 1.0 : 0.0
        transform: Translate {
            y: (root.isVertical || root.showLayout) ? 0 : root.s(15)
            Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } }
        }
        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

        IconButton {
            anchors.fill: parent
            visible: !root.iconOnly && !root.xmas
            cornerRadius: Math.max(0, ThemeBackend.borderRadius - root.s(2))
            buttonIcon: menuBtn.glyph
            iconOffsetY: menuBtn.glyphYOffset
            iconFontSize: root.s(root.isCompact ? 14 : 15)
            accentColor: menuBtn.active ? menuBtn.activeColor : (root.isCompact ? Qt.lighter(ThemeBackend.surface0, 1.18) : ThemeBackend.surface0)
            bgOpacity: menuBtn.active ? 1.0 : root.barOpacity
            textColor: ThemeBackend.liquidGlass
                ? (menuBtn.active ? ThemeBackend.glassContrastText(menuBtn.activeColor) : (isHoveredOrHighlighted ? ThemeBackend.text : Qt.alpha(ThemeBackend.text, 0.90)))
                : (menuBtn.active ? ThemeBackend.crust : (isHoveredOrHighlighted ? ThemeBackend.text : (root.isCompact ? ThemeBackend.subtext0 : ThemeBackend.overlay2)))
            onClicked: menuBtn.clicked()
        }

        Loader {
            anchors.fill: parent
            active: root.xmas
            sourceComponent: Item {
                id: xmasBody
                anchors.fill: parent

                readonly property bool hot: xmasMouse.containsMouse
                readonly property bool pressedNow: xmasMouse.pressed
                readonly property real d: root.s(root.isCompact ? 19 : 21)
                readonly property real stackH: root.s(5.5) + d
                readonly property var palette: [Festive.red, Festive.green, Festive.blue, Qt.hsva(0.07, 0.85, 0.9, 1.0)]
                readonly property bool brewing: menuBtn.active && menuBtn.slotId === "caffeine"
                readonly property bool glowing: menuBtn.active && menuBtn.slotId !== "caffeine"
                readonly property color baseColor: brewing ? "#7a4524" : (menuBtn.active ? Festive.gold : palette[Math.max(0, BarModuleRegistry.menuItemIds.indexOf(menuBtn.slotId)) % palette.length])
                readonly property color ballColor: pressedNow ? Qt.darker(baseColor, 1.2) : (hot ? Qt.lighter(baseColor, 1.12) : baseColor)

                scale: pressedNow ? 0.93 : (hot ? 1.07 : 1.0)
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }

                Item {
                    id: swing
                    width: parent.width
                    height: xmasBody.stackH
                    y: (parent.height - height) / 2 - root.s(1.5)
                    transformOrigin: Item.Top
                    readonly property real sway: Festive.sequence(swayTimeline.elapsed * 1000, 0, [
                        [null, (menuBtn.slot % 4) * 350],
                        [1, 1800, 1],
                        [-1, 1800, 1]
                    ])
                    rotation: sway * 3
                    FestiveTimeline {
                        id: swayTimeline
                        running: root.decorActive && menuBtn.visible && root.xmas
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: root.s(0.5)
                        width: root.s(5)
                        height: root.s(4.5)
                        radius: width / 2
                        color: "transparent"
                        border.width: Math.max(1, root.px * 0.9)
                        border.color: Qt.darker(Festive.gold, 1.25)
                    }

                    Rectangle {
                        id: halo
                        anchors.centerIn: ball
                        width: ball.width * (1.4 + 0.2 * pulse)
                        height: width
                        radius: width / 2
                        color: Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.1 + 0.1 * pulse)
                        visible: xmasBody.glowing
                        readonly property real pulse: 0.5 - 0.5 * Math.cos(Math.PI * haloTimeline.elapsed / 1.1)
                        FestiveTimeline {
                            id: haloTimeline
                            running: halo.visible && root.decorActive
                        }
                    }

                    Repeater {
                        model: xmasBody.brewing ? 2 : 0

                        Rectangle {
                            id: wisp
                            required property int index
                            readonly property real t: (wispTimeline.elapsed / 1.5) % 1
                            readonly property real p: (t + index * 0.5) % 1
                            width: root.s(2.6)
                            height: root.s(6)
                            radius: width / 2
                            color: Festive.cream
                            x: ball.x + ball.width * (index === 0 ? 0.24 : 0.68) + Math.sin(p * Math.PI * 2) * root.s(1.4)
                            y: ball.y - height * 0.3 - p * root.s(7)
                            opacity: Math.min(1, 1.2 * Math.sin(p * Math.PI))
                            FestiveTimeline {
                                id: wispTimeline
                                running: root.decorActive && root.xmas && root.visible
                            }
                        }
                    }

                    Rectangle {
                        id: ball
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: root.s(5.5)
                        width: xmasBody.d
                        height: width
                        radius: width / 2
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.lighter(xmasBody.ballColor, 1.3) }
                            GradientStop { position: 0.55; color: xmasBody.ballColor }
                            GradientStop { position: 1.0; color: Qt.darker(xmasBody.ballColor, 1.45) }
                        }
                        border.width: 1
                        border.color: Qt.darker(xmasBody.baseColor, 1.7)

                        Rectangle {
                            x: parent.width * 0.16
                            y: parent.height * 0.1
                            width: parent.width * 0.3
                            height: parent.height * 0.18
                            radius: height / 2
                            rotation: -28
                            color: "white"
                            opacity: 0.45
                        }
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: root.s(3)
                        width: root.s(7)
                        height: root.s(3.5)
                        radius: root.s(1)
                        color: Festive.gold
                        border.width: 1
                        border.color: Qt.darker(Festive.gold, 1.7)
                    }

                    Canvas {
                        id: caneRing
                        anchors.centerIn: ball
                        width: ball.width + root.s(4.5)
                        height: width
                        opacity: (menuBtn.active || xmasBody.hot) ? 1 : 0
                        visible: opacity > 0
                        rotation: spin
                        readonly property real spin: (spinTimeline.elapsed / 9 % 1) * 360
                        FestiveTimeline {
                            id: spinTimeline
                            running: menuBtn.active && root.decorActive && root.xmas && root.visible
                            hold: true
                        }
                        Behavior on opacity { NumberAnimation { duration: 180 } }
                        onWidthChanged: requestPaint()
                        onPaint: {
                            let ctx = getContext("2d");
                            ctx.reset();
                            let lw = Math.max(1.5, width * 0.085);
                            let r = (width - lw) / 2;
                            let n = 16;
                            ctx.lineWidth = lw;
                            for (let i = 0; i < n; i++) {
                                ctx.beginPath();
                                ctx.arc(width / 2, height / 2, r, i * 2 * Math.PI / n, (i + 1) * 2 * Math.PI / n);
                                ctx.strokeStyle = i % 2 === 0 ? "#e8364a" : "#fbfdff";
                                ctx.stroke();
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: ball
                        anchors.verticalCenterOffset: menuBtn.glyphYOffset
                        text: menuBtn.glyph
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(root.isCompact ? 12 : 13)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        color: xmasBody.glowing ? "#3a1d0a" : Festive.cream
                    }
                }

                Loader {
                    active: root.xmas && menuBtn.slot === 0
                    x: (parent.width - width) / 2 - root.s(2.5)
                    y: root.s(-0.5)
                    sourceComponent: SantaHat {
                        u: root.px * 0.36
                        swaying: root.decorActive
                        baseRotation: -12
                    }
                }

                Loader {
                    active: root.xmas && menuBtn.slot === root.menuCount - 1
                    x: parent.width - root.px * 11
                    y: parent.height - root.px * 9
                    sourceComponent: FestiveHolly {
                        u: root.px * 0.42
                        mirrored: true
                    }
                }
            }
        }

        MouseArea {
            id: xmasMouse
            anchors.fill: parent
            visible: root.xmas
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (typeof Sounds !== "undefined") Sounds.playSfx("reusables/iconbutton/click.wav");
                menuBtn.clicked();
            }
        }

        Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: menuBtn.glyphYOffset
            visible: root.iconOnly
            text: menuBtn.glyph
            font.family: ThemeBackend.iconFont
            font.pixelSize: root.s(root.isCompact ? 15 : 16)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: menuBtn.active ? menuBtn.activeColor : (iconMouse.containsMouse ? ThemeBackend.text : (root.isCompact ? ThemeBackend.subtext0 : ThemeBackend.overlay2))
            Behavior on color { ColorAnimation { duration: 150 } }
        }

        Rectangle {
            visible: root.iconOnly && menuBtn.active
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: root.s(4)
            height: width
            radius: width / 2
            color: menuBtn.activeColor
        }

        MouseArea {
            id: iconMouse
            anchors.fill: parent
            visible: root.iconOnly
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: menuBtn.clicked()
        }
    }

    AxisFlow {
        id: buttonsFlow
        vertical: root.isVertical
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        spacing: root.s(root.isCompact ? 2 : 4)
        anchors.centerIn: root.isVertical ? parent : undefined
        anchors.verticalCenter: root.isVertical ? undefined : parent.verticalCenter
        anchors.left: root.isVertical ? undefined : parent.left
        anchors.leftMargin: root.isVertical ? 0 : root.s(root.isCompact ? 3 : 4)

        Repeater {
            id: menuRepeater
            model: root.menuItems

            MenuButton {
                id: menuItem
                required property string modelData
                required property int index
                readonly property string itemId: modelData
                slot: index
                slotId: modelData
                glyph: BarModuleRegistry.menuItemIcon(itemId)
                glyphYOffset: itemId === "nightlight" ? -1 : 0
                active: itemId === "nightlight" ? root.nightLightActive : (itemId === "caffeine" ? root.caffeineActive : false)
                activeColor: itemId === "caffeine" ? Qt.tint(ThemeBackend.peach, "#5c3016") : ThemeBackend.yellow
                onClicked: {
                    if (root.isPreview) return;
                    if (itemId === "settings") root.togglePanel("settings");
                    else if (itemId === "launcher") root.togglePanel("launcher");
                    else if (itemId === "nightlight") root.toggleNightLight();
                    else if (itemId === "caffeine") root.toggleCaffeine();
                    else if (itemId === "shuffle") root.shuffleWallpaper(menuItem);
                    else if (itemId === "colorpicker") root.openColorPicker();
                    else if (itemId === "clipboard") root.togglePanel("clipboard");
                }
            }
        }
    }
}
