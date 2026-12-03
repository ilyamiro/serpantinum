pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: decorRoot
    anchors.fill: parent
    enabled: false

    property int fixedMode: 0
    property bool running: false
    property bool overlay: true
    property Item panelItem: null

    readonly property Item contentAreaItem: {
        if (!panelItem) return null;
        for (let i = 0; i < panelItem.children.length; i++) {
            const inner = panelItem.children[i];
            if (inner && inner.children && inner.children.length >= 2)
                return inner.children[0];
        }
        return null;
    }

    readonly property Item activeCard: {
        const area = contentAreaItem;
        if (!area) return null;
        const _idle = FocusTimer.isTimerIdle;
        const _settings = panelItem && panelItem.showSettings === true;
        for (let i = 0; i < area.children.length; i++) {
            const c = area.children[i];
            if (c && c.visible) return c;
        }
        return null;
    }

    readonly property bool hasCard: activeCard !== null && activeCard.width > 4 && activeCard.height > 4
    readonly property real cardX: hasCard && contentAreaItem && contentAreaItem.parent
        ? contentAreaItem.parent.x + contentAreaItem.x + activeCard.x
        : 0
    readonly property real cardY: hasCard && contentAreaItem && contentAreaItem.parent
        ? contentAreaItem.parent.y + contentAreaItem.y + activeCard.y
        : 0
    readonly property real cardW: hasCard ? activeCard.width : 0
    readonly property real cardH: hasCard ? activeCard.height : 0
    readonly property real cardInset: Math.min(cardW * 0.14, Math.max(ThemeBackend.borderRadius * 0.7, Scaler.s(14)))

    readonly property real playSize: Scaler.s(64)
    readonly property real playX: (width - playSize) / 2
    readonly property real playY: height - Scaler.s(84)

    readonly property color accentColor: fixedMode === 1
        ? Festive.blue
        : (fixedMode === 2 ? (FocusTimer.pomoState === 1 ? Festive.green : Festive.red) : Festive.red)
    readonly property bool isActive: fixedMode === 1
        ? FocusTimer.isStopwatchRunning
        : (fixedMode === 2 ? FocusTimer.isPomoRunning : FocusTimer.isTimerRunning)
    readonly property string detailKind: fixedMode === 1 ? "holly" : (fixedMode === 2 ? "bow" : "star")

    Loader {
        active: !decorRoot.overlay
        x: decorRoot.playX
        y: decorRoot.playY
        width: decorRoot.playSize
        height: decorRoot.playSize
        enabled: false
        sourceComponent: Component {
            WidgetControlGlow {
                glowColor: decorRoot.accentColor
                activeGlow: decorRoot.isActive
                running: decorRoot.running
            }
        }
    }

    Loader {
        active: decorRoot.overlay
        anchors.fill: parent
        enabled: false
        sourceComponent: Component {
            Item {
                anchors.fill: parent
                enabled: false

                Item {
                    x: decorRoot.playX
                    y: decorRoot.playY
                    width: decorRoot.playSize
                    height: decorRoot.playSize
                    enabled: false

                    WidgetControlOver {
                        detailKind: decorRoot.detailKind
                        running: decorRoot.running
                        accentColor: decorRoot.accentColor
                        seed: 751 + decorRoot.fixedMode * 11
                    }
                }

                WidgetGarland {
                    visible: decorRoot.hasCard
                    x: decorRoot.cardX
                    y: decorRoot.cardY - Scaler.s(3)
                    width: decorRoot.cardW
                    u: Scaler.s(1)
                    running: decorRoot.running
                    inset: decorRoot.cardInset
                    hookY: Scaler.s(3)
                    sag: Scaler.s(3.5)
                    bulbScale: 0.68
                    seed: 757 + decorRoot.fixedMode * 7
                }

                FestiveHolly {
                    visible: decorRoot.hasCard
                    u: Scaler.s(0.68)
                    leafColor: Festive.green
                    berryColor: decorRoot.accentColor
                    mirrored: false
                    x: decorRoot.cardX + Scaler.s(2)
                    y: decorRoot.cardY - Scaler.s(2)
                }

                FestiveHolly {
                    visible: decorRoot.hasCard
                    u: Scaler.s(0.68)
                    leafColor: Festive.green
                    berryColor: decorRoot.accentColor
                    mirrored: true
                    x: decorRoot.cardX + decorRoot.cardW - width - Scaler.s(2)
                    y: decorRoot.cardY - Scaler.s(2)
                }
            }
        }
    }
}
