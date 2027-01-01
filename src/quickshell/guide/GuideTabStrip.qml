import QtQuick
import "../"
import "../reusables"

Flickable {
    id: strip
    required property var popup
    required property int tabIndex
    property var tabs: []

    readonly property int current: popup.currentTab === tabIndex ? Math.min(popup.currentSubTab, tabs.length - 1) : 0
    readonly property real tabHeight: popup.s(30)
    readonly property real gap: popup.s(4)

    function startOf(index) {
        let before = 0;
        let total = 0;
        for (let i = 0; i < tabItems.count; i++) {
            let item = tabItems.itemAt(i);
            let w = item ? item.width + gap : 0;
            if (i < index) before += w;
            total += w;
        }
        let own = tabItems.itemAt(index);
        return I18n.rtl ? Math.max(width, total - gap) - before - (own ? own.width : 0) : before;
    }

    function reveal() {
        let item = tabItems.itemAt(current);
        if (!item) return;
        if (item.x < contentX) contentX = item.x;
        else if (item.x + item.width > contentX + width) contentX = item.x + item.width - width;
    }

    contentWidth: {
        let total = 0;
        for (let i = 0; i < tabItems.count; i++) {
            let item = tabItems.itemAt(i);
            total += item ? item.width + gap : 0;
        }
        return Math.max(width, total - gap);
    }
    contentHeight: height
    flickableDirection: Flickable.HorizontalFlick
    boundsBehavior: Flickable.StopAtBounds
    clip: contentWidth > width
    onCurrentChanged: reveal()
    onWidthChanged: reveal()

    Rectangle {
        id: pill
        readonly property Item target: tabItems.count > strip.current ? tabItems.itemAt(strip.current) : null
        readonly property real targetWidth: target ? target.width : 0
        property real baseWidth: targetWidth

        visible: target !== null
        x: Math.max(0, morph.start)
        width: Math.max(0, morph.start + morph.stretch + baseWidth - x)
        y: (strip.height - height) / 2
        height: strip.tabHeight
        radius: Math.min(height / 2, ThemeBackend.borderRadius)
        color: pillGlass.active ? "transparent" : ThemeBackend.mauve

        Behavior on baseWidth {
            enabled: morph.animated
            NumberAnimation { duration: 250; easing.type: Easing.OutQuint }
        }

        StretchSpring {
            id: morph
            target: pill.target ? pill.target.x : 0
            animated: strip.popup.settledTab === strip.tabIndex
        }

        GlassFill {
            id: pillGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: ThemeBackend.mauve
            tintAmount: 0.22
            press: 0.3
        }
    }

    Repeater {
        id: tabItems
        model: strip.tabs

        Rectangle {
            id: tab
            required property var modelData
            required property int index
            readonly property bool covered: pill.x <= x + width / 2 && pill.x + pill.width >= x + width / 2

            x: strip.startOf(index)
            y: (strip.height - height) / 2
            width: content.implicitWidth + strip.popup.s(24)
            height: strip.tabHeight
            radius: pill.radius
            color: mouse.containsMouse && !covered ? Qt.alpha(ThemeBackend.text, 0.06) : "transparent"
            Behavior on color { ColorAnimation { duration: 90 } }

            Row {
                id: content
                readonly property color ink: tab.covered ? (ThemeBackend.liquidGlass ? ThemeBackend.mauve : ThemeBackend.crust) : (mouse.containsMouse ? ThemeBackend.text : ThemeBackend.subtext1)
                anchors.centerIn: parent
                layoutDirection: I18n.layoutDirection
                spacing: strip.popup.s(6)

                Text {
                    visible: text !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: tab.modelData.icon || ""
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: strip.popup.s(14)
                    color: content.ink
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: strip.popup.tabTitle(tab.modelData)
                    textFormat: Text.PlainText
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: strip.popup.s(12)
                    font.weight: Font.Medium
                    color: content.ink
                }
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    strip.popup.forceActiveFocus();
                    strip.popup.navigate(strip.tabIndex, tab.index);
                }
            }
        }
    }
}
