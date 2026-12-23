import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

Item {
    id: card
    required property var tab
    readonly property var rootObj: tab.rootObj

    Layout.fillWidth: true
    implicitHeight: row.implicitHeight

    function s(v) { return row.s(v); }
    property Flickable scrollView: null
    readonly property bool onScreen: !scrollView || (y + height >= scrollView.contentY && y <= scrollView.contentY + scrollView.height)
    readonly property real radius: ThemeBackend.borderRadius
    readonly property bool lit: tab.currentChristmasDecorations
    readonly property bool running: lit && visible && tab.visible && onScreen

    property bool armed: false
    Timer {
        interval: 120
        running: !card.armed && card.visible && card.tab.visible
        onTriggered: card.armed = true
    }

    Rectangle {
        anchors.fill: parent
        radius: card.radius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.blue.r, Festive.blue.g, Festive.blue.b, card.lit ? 0.14 : 0.06)), 0.55) }
            GradientStop { position: 1.0; color: Qt.alpha(Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, card.lit ? 0.18 : 0.08)), 0.55) }
        }
    }

    Item {
        anchors.fill: parent
        clip: true

        Loader {
            id: sceneryLoader
            anchors.fill: parent
            asynchronous: true
            active: card.armed
            source: "ThemeChristmasScenery.qml"
            opacity: status === Loader.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
        }

        Binding { target: sceneryLoader.item; property: "u"; value: card.s(1); when: sceneryLoader.item !== null }
        Binding { target: sceneryLoader.item; property: "lit"; value: card.lit; when: sceneryLoader.item !== null }
        Binding { target: sceneryLoader.item; property: "running"; value: card.running; when: sceneryLoader.item !== null }
        Binding { target: sceneryLoader.item; property: "radius"; value: card.radius; when: sceneryLoader.item !== null }

        Loader {
            id: garlandsLoader
            anchors.fill: parent
            asynchronous: true
            active: card.armed && sceneryLoader.status === Loader.Ready
            source: "ThemeChristmasGarlands.qml"
            opacity: status === Loader.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
        }

        Binding { target: garlandsLoader.item; property: "u"; value: card.s(1); when: garlandsLoader.item !== null }
        Binding { target: garlandsLoader.item; property: "lit"; value: card.lit; when: garlandsLoader.item !== null }
        Binding { target: garlandsLoader.item; property: "running"; value: card.running; when: garlandsLoader.item !== null }
        Binding { target: garlandsLoader.item; property: "inset"; value: Math.max(card.radius, card.s(6)); when: garlandsLoader.item !== null }
    }

    SettingsRow {
        id: row
        anchors.left: parent.left
        anchors.right: parent.right
        rootObj: card.rootObj
        settingId: "christmas_decorations"
        icon: " "
        iconTextColor: "transparent"
        cornerRadius: card.radius
        verticalPadding: row.s(22)
        baseColor: "transparent"
        hoverColor: "transparent"
        title: I18n.t("guide.theme.christmas_decorations.title", "Enable christmas decorations")
        description: I18n.t("guide.theme.christmas_decorations.desc", "Decorate the network popup, dashboard, system panel and other shell windows for the holidays")
        searchKeywords: "christmas xmas new year holiday festive winter snow decorations decor garland lights santa"

        Item {
            id: toggleSlot
            readonly property real tu: xmasToggle.trackHeight / 24
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: xmasToggle.implicitWidth
            implicitHeight: xmasToggle.implicitHeight + 4 * toggleSlot.tu

            property real pulse: 1
            SequentialAnimation on pulse {
                running: card.running
                loops: Animation.Infinite
                NumberAnimation { to: 0.55; duration: 1600; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 1600; easing.type: Easing.InOutSine }
            }

            Canvas {
                id: toggleGlow
                anchors.centerIn: xmasToggle
                width: xmasToggle.trackWidth + 44 * toggleSlot.tu
                height: xmasToggle.trackHeight + 30 * toggleSlot.tu
                opacity: card.lit ? 0.55 + 0.45 * toggleSlot.pulse : 0.7
                property color tint: card.lit ? Qt.tint(Festive.green, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.25)) : Festive.red
                onTintChanged: requestPaint()
                onWidthChanged: requestPaint()
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.reset();
                    let w = width, h = height;
                    if (w <= 0 || h <= 0) return;
                    ctx.save();
                    ctx.translate(w / 2, h / 2);
                    ctx.scale(w / h, 1);
                    let g = ctx.createRadialGradient(0, 0, 0, 0, 0, h / 2);
                    g.addColorStop(0, Qt.rgba(tint.r, tint.g, tint.b, 0.42));
                    g.addColorStop(0.45, Qt.rgba(tint.r, tint.g, tint.b, 0.2));
                    g.addColorStop(1, Qt.rgba(tint.r, tint.g, tint.b, 0));
                    ctx.fillStyle = g;
                    ctx.beginPath();
                    ctx.arc(0, 0, h / 2, 0, Math.PI * 2);
                    ctx.fill();
                    ctx.restore();
                }
            }

            Toggle {
                id: xmasToggle
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 1 * toggleSlot.tu
                checked: card.lit
                accentColor: Festive.green
                baseColor: Qt.darker(Festive.red, 1.7)
                handleColor: Festive.cream
                handleOffColor: Festive.cream
                onToggled: function(val) {
                    card.tab.updateChristmasDecorationsSetting(val);
                }
            }

            Item {
                id: toggleDecor
                anchors.centerIn: xmasToggle
                width: xmasToggle.trackWidth
                height: xmasToggle.trackHeight

                Canvas {
                    x: parent.height * 0.3
                    y: -3 * toggleSlot.tu
                    width: parent.width - parent.height * 0.6
                    height: 7 * toggleSlot.tu
                    property color snow: Festive.snow
                    property color shade: Festive.snowShade
                    onWidthChanged: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.reset();
                        let w = width, h = height;
                        if (w <= 0) return;
                        let r = Festive.rng(61);
                        let g = ctx.createLinearGradient(0, 0, 0, h);
                        g.addColorStop(0, snow);
                        g.addColorStop(1, shade);
                        ctx.beginPath();
                        ctx.moveTo(0, h * 0.55);
                        ctx.quadraticCurveTo(w * 0.05, h * 0.1, w * 0.2, h * 0.2);
                        for (let i = 1; i <= 4; i++) {
                            let x = w * (0.2 + i * 0.18);
                            ctx.quadraticCurveTo(x - w * 0.09, -h * 0.05 + r() * h * 0.2, Math.min(w, x), h * (0.15 + r() * 0.15));
                        }
                        ctx.lineTo(w, h * 0.55);
                        ctx.quadraticCurveTo(w * 0.85, h * 0.62, w * 0.72, h * 0.5);
                        ctx.quadraticCurveTo(w * 0.69, h * 0.95, w * 0.66, h * 0.5);
                        ctx.quadraticCurveTo(w * 0.4, h * 0.6, w * 0.3, h * 0.52);
                        ctx.quadraticCurveTo(w * 0.27, h * 0.85, w * 0.24, h * 0.5);
                        ctx.quadraticCurveTo(w * 0.1, h * 0.62, 0, h * 0.55);
                        ctx.closePath();
                        ctx.fillStyle = g;
                        ctx.fill();
                    }
                }

                Canvas {
                    readonly property real u: toggleSlot.tu
                    x: -4 * u
                    y: -5 * u
                    width: 14 * u
                    height: 11 * u
                    property color leaf: Festive.green
                    property color berry: Festive.red
                    onUChanged: requestPaint()
                    onLeafChanged: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.reset();
                        ctx.scale(u, u);
                        function lf(cx, cy, ang) {
                            ctx.save();
                            ctx.translate(cx, cy);
                            ctx.rotate(ang);
                            ctx.beginPath();
                            ctx.moveTo(0, 0);
                            ctx.quadraticCurveTo(2, -2.2, 4, -1.4);
                            ctx.quadraticCurveTo(5, -2.6, 7, -1.2);
                            ctx.quadraticCurveTo(6, 0, 7, 1.2);
                            ctx.quadraticCurveTo(5, 2.6, 4, 1.4);
                            ctx.quadraticCurveTo(2, 2.2, 0, 0);
                            let g = ctx.createLinearGradient(0, -2, 0, 2);
                            g.addColorStop(0, Qt.lighter(leaf, 1.3));
                            g.addColorStop(1, Qt.darker(leaf, 1.5));
                            ctx.fillStyle = g;
                            ctx.fill();
                            ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.3);
                            ctx.lineWidth = 0.35;
                            ctx.beginPath();
                            ctx.moveTo(0.6, 0);
                            ctx.lineTo(6.2, 0);
                            ctx.stroke();
                            ctx.restore();
                        }
                        lf(5.5, 5.5, Math.PI + 0.35);
                        lf(5.5, 5.5, -0.25);
                        let bs = [[5, 5], [6.8, 6], [5.6, 7.2]];
                        for (let i = 0; i < bs.length; i++) {
                            let rg = ctx.createRadialGradient(bs[i][0] - 0.4, bs[i][1] - 0.4, 0.1, bs[i][0], bs[i][1], 1.3);
                            rg.addColorStop(0, Qt.lighter(berry, 1.5));
                            rg.addColorStop(1, Qt.darker(berry, 1.4));
                            ctx.fillStyle = rg;
                            ctx.beginPath();
                            ctx.arc(bs[i][0], bs[i][1], 1.2, 0, Math.PI * 2);
                            ctx.fill();
                        }
                    }
                }
            }
        }
    }

    Item {
        id: treeIcon
        readonly property real u: card.s(1)
        width: card.s(row.iconSize)
        height: width
        x: I18n.rtl ? card.width - row.horizontalPadding - width : row.horizontalPadding
        y: (card.height - height) / 2

        property real glow: 1
        SequentialAnimation on glow {
            running: card.running
            loops: Animation.Infinite
            NumberAnimation { to: 0.45; duration: 1100; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 1100; easing.type: Easing.InOutSine }
        }

        Rectangle {
            visible: card.lit
            x: parent.width / 2 - width / 2
            y: 4 * treeIcon.u - height / 2
            width: 16 * treeIcon.u
            height: width
            radius: width / 2
            color: Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.3 * treeIcon.glow)
        }

        Canvas {
            anchors.fill: parent
            property bool lit: card.lit
            property color pine: Festive.green
            property color gold: Festive.gold
            property color red: Festive.red
            property color blue: Festive.blue
            property color dim: ThemeBackend.overlay0
            onLitChanged: requestPaint()
            onPineChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let u = treeIcon.u;
                ctx.scale(u, u);
                ctx.fillStyle = "#6b4a2b";
                ctx.fillRect(14, 25, 4, 5);
                let tiers = [[16, 6, 7, 14], [16, 11, 9.5, 20], [16, 16, 12, 26]];
                for (let i = 0; i < tiers.length; i++) {
                    let t = tiers[i];
                    let g = ctx.createLinearGradient(0, t[1], 0, t[3]);
                    g.addColorStop(0, Qt.lighter(pine, 1.2));
                    g.addColorStop(1, Qt.darker(pine, 1.5));
                    ctx.beginPath();
                    ctx.moveTo(t[0], t[1]);
                    ctx.lineTo(t[0] + t[2], t[3]);
                    ctx.lineTo(t[0] - t[2], t[3]);
                    ctx.closePath();
                    ctx.fillStyle = g;
                    ctx.fill();
                }
                let balls = [[13, 13, red], [19, 17, gold], [11.5, 21, blue], [20, 23.5, red], [16, 21.5, gold]];
                for (let i = 0; i < balls.length; i++) {
                    ctx.beginPath();
                    ctx.arc(balls[i][0], balls[i][1], 1.4, 0, Math.PI * 2);
                    ctx.fillStyle = lit ? balls[i][2] : dim;
                    ctx.fill();
                }
                ctx.save();
                ctx.translate(16, 4.5);
                ctx.beginPath();
                for (let i = 0; i < 10; i++) {
                    let rr = i % 2 === 0 ? 3.6 : 1.5;
                    let a = -Math.PI / 2 + i * Math.PI / 5;
                    if (i === 0) ctx.moveTo(Math.cos(a) * rr, Math.sin(a) * rr);
                    else ctx.lineTo(Math.cos(a) * rr, Math.sin(a) * rr);
                }
                ctx.closePath();
                ctx.fillStyle = lit ? gold : dim;
                ctx.fill();
                ctx.restore();
            }
        }
    }
}
