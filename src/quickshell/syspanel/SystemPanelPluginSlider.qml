import QtQuick
import QtQuick.Layouts
import "../"
import "../reusables"

RowLayout {
    id: row
    required property var panel
    required property var entry
    required property var source
    property int seed: 1

    readonly property color fillColor: Festive.decorations
        ? (source.muted ? Qt.darker(Festive.red, 1.45) : Festive.green)
        : (source.muted ? ThemeBackend.surface2 : source.color)
    readonly property color gripColor: Festive.decorations ? Festive.cream : (source.muted ? ThemeBackend.overlay0 : Qt.lighter(source.color, 1.15))

    Layout.fillWidth: true
    spacing: panel.s(10)

    Connections {
        target: row.source
        function onValueChanged() { if (!slider.isDragging) slider.value = row.source.value; }
    }

    IconButton {
        Layout.alignment: Qt.AlignVCenter
        size: row.panel.s(26)
        cornerRadius: row.panel.s(8)
        buttonIcon: row.source.icon !== "" ? row.source.icon : row.entry.icon
        iconFontSize: row.panel.s(15)
        accentColor: ThemeBackend.surface1
        textColor: isHoveredOrHighlighted ? ThemeBackend.text : (row.source.muted ? ThemeBackend.overlay0 : row.source.color)
        onClicked: row.source.iconClicked()
    }

    Item {
        Layout.fillWidth: true
        implicitWidth: slider.implicitWidth
        implicitHeight: slider.implicitHeight

        Loader {
            anchors.fill: parent
            active: Festive.decorations && row.panel.visible
            sourceComponent: Component {
                SystemPanelControlGlow {
                    panel: row.panel
                    tint: row.source.muted ? Festive.red : Festive.green
                    active: !row.source.muted && slider.value > slider.from
                    u: slider.height > 0 ? slider.height / 18 : 1
                    spreadX: 28
                    spreadY: 18
                }
            }
        }

        Draggable {
            id: slider
            property bool unreleased: false
            anchors.fill: parent
            implicitHeight: row.panel.s(18)
            from: row.source.from
            to: row.source.to
            stepSize: row.source.stepSize
            valueFormatter: value => String(row.source.format(value))
            backgroundColor: Festive.decorations ? Qt.darker(Festive.red, 1.75) : ThemeBackend.surface1
            accentColor: row.fillColor
            cornerRadius: row.panel.s(6)
            handleSize: row.panel.s(22)
            handleColor: row.gripColor
            handleHoverColor: Festive.decorations ? Festive.cream : Qt.lighter(row.gripColor, 1.3)
            handleDragColor: Festive.decorations ? Festive.cream : Qt.lighter(row.gripColor, 1.25)
            handleBorderColor: Qt.rgba(0, 0, 0, 0.2)
            Component.onCompleted: value = row.source.value

            onMoved: val => {
                value = val;
                unreleased = true;
                row.source.moved(val);
                if (!isDragging) finish();
            }
            onDragFinished: finish()

            function finish() {
                if (!unreleased) return;
                unreleased = false;
                row.source.released();
                value = row.source.value;
            }
        }

        Loader {
            anchors.fill: parent
            active: Festive.decorations && row.panel.visible
            sourceComponent: Component {
                SystemPanelSliderChristmasDecor {
                    panel: row.panel
                    slider: slider
                    stripeColor: Festive.red
                    creamColor: Festive.cream
                    muted: row.source.muted
                    showHolly: false
                    seed: 83 + row.seed
                }
            }
        }
    }
}
