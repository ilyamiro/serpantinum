import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../"
import "../reusables"

Flickable {
    id: results
    required property var popup
    property alias column: resultsColumn
    readonly property bool empty: popup.filteredSearchResults.length === 0
    readonly property bool typed: popup.searchQuery.trim() !== ""
    readonly property string selectedKey: popup.flatSearchResults[popup.searchSelectedIndex]?.key ?? ""
    readonly property color selectedInk: ThemeBackend.liquidGlass ? ThemeBackend.mauve : ThemeBackend.crust
    property Item selectedRow: null
    readonly property point selectedAt: {
        let x = 0;
        let y = 0;
        for (let item = selectedRow; item && item !== resultsColumn; item = item.parent) {
            x += item.x;
            y += item.y;
        }
        return Qt.point(x, y);
    }
    readonly property real indent: popup.s(28)
    readonly property bool indexing: typed && !popup.searchIndexReady

    contentHeight: resultsColumn.implicitHeight + popup.s(10)
    contentWidth: width
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    ScrollBar.vertical: StyledScrollBar {
        policy: ScrollBar.AlwaysOff
        rootObj: results.popup
    }

    function select(item) {
        selectedRow = item;
        popup.ensureSearchItemVisible(item);
    }

    component SearchResultRow: Rectangle {
        id: row
        required property var modelData
        readonly property var node: modelData.node
        readonly property var item: modelData.item
        readonly property int level: modelData.level
        readonly property bool selected: !!item && results.selectedKey === item.key
        readonly property string title: node ? node.title : popup.resolveI18nText(item.title)
        readonly property string description: node ? "" : popup.resolveI18nText(item.desc)

        onSelectedChanged: if (selected) results.select(row)

        Layout.fillWidth: true
        Layout.leftMargin: I18n.rtl ? 0 : level * results.indent
        Layout.rightMargin: I18n.rtl ? level * results.indent : 0
        implicitHeight: popup.s(level === 0 ? 38 : node ? 34 : 30)
        radius: ThemeBackend.borderRadius
        color: !selected && rowMouse.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.5) : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }

        Repeater {
            model: row.level

            Rectangle {
                required property int index
                readonly property real offset: (row.level - index) * results.indent - popup.s(19)
                x: I18n.rtl ? row.width + offset - width : -offset
                width: popup.s(2)
                height: row.height
                color: ThemeBackend.surface1
            }
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (!row.node || row.node.isSection) {
                    popup.selectSearchResult(row.item || row.node.first);
                } else {
                    popup.gotoTab(row.node.first.tab, row.level > 0 ? row.node.first.subtab : "");
                    popup.closeSearch();
                }
            }
        }

        RowLayout {
            layoutDirection: I18n.layoutDirection
            anchors.fill: parent
            anchors.leftMargin: popup.s(10)
            anchors.rightMargin: popup.s(10)
            spacing: popup.s(10)

            Text {
                visible: !!row.node
                Layout.preferredWidth: popup.s(20)
                horizontalAlignment: Text.AlignHCenter
                text: row.node ? row.node.icon : ""
                font.family: ThemeBackend.iconFont
                font.pixelSize: popup.s(row.level === 0 ? 17 : 14)
                color: row.selected ? results.selectedInk : row.level === 0 ? ThemeBackend.mauve : ThemeBackend.subtext0
                Behavior on color { ColorAnimation { duration: 150 } }
            }

            Text {
                Layout.fillWidth: !rowDescription.visible
                Layout.preferredWidth: rowDescription.visible ? results.width * 0.38 - row.level * results.indent : -1
                text: row.selected ? row.title : popup.highlightSearchText(row.title)
                textFormat: row.selected ? Text.PlainText : Text.StyledText
                font.family: ThemeBackend.fontFamily
                font.pixelSize: popup.s(row.level === 0 ? 14 : row.node ? 13 : 12)
                font.weight: row.level === 0 ? Font.Bold : row.node ? Font.DemiBold : Font.Normal
                color: row.selected ? results.selectedInk : ThemeBackend.text
                Behavior on color { ColorAnimation { duration: 150 } }
                horizontalAlignment: I18n.textAlignment
                elide: Text.ElideRight
            }

            Text {
                id: rowDescription
                Layout.fillWidth: true
                visible: row.description !== "" && results.width > popup.s(620)
                text: row.description
                textFormat: Text.PlainText
                font.family: ThemeBackend.fontFamily
                font.pixelSize: popup.s(11)
                color: row.selected ? results.selectedInk : ThemeBackend.subtext0
                Behavior on color { ColorAnimation { duration: 150 } }
                horizontalAlignment: I18n.textAlignment
                elide: Text.ElideRight
            }
        }
    }

    Column {
        parent: results
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -popup.s(30)
        visible: results.empty
        spacing: popup.s(12)

        LoaderIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            width: popup.s(56)
            height: width
            visible: results.indexing
            running: visible && popup.searchActive
            accentColor: ThemeBackend.mauve
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !results.indexing
            text: results.typed ? "󰩌" : "󰍉"
            font.family: ThemeBackend.iconFont
            font.pixelSize: popup.s(44)
            color: ThemeBackend.surface2
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: !results.typed ? I18n.t("guide.search.prompt", "Type to search settings...")
                : results.indexing ? I18n.t("guide.search.indexing", "Indexing settings...")
                : I18n.t("guide.search.no_results", "No settings found")
            font.family: ThemeBackend.fontFamily
            font.pixelSize: popup.s(13)
            color: ThemeBackend.subtext0
        }
    }

    Item { id: cardLayer }

    Rectangle {
        id: pill
        property real indent: results.selectedAt.x
        property real baseHeight: results.selectedRow ? results.selectedRow.height : 0

        visible: !!results.selectedRow
        x: I18n.rtl ? results.selectedAt.x : indent
        width: I18n.rtl ? (results.selectedRow ? results.selectedRow.width : 0) : resultsColumn.width - popup.s(6) - indent
        y: Math.max(0, morph.start)
        height: Math.max(0, morph.start + morph.stretch + baseHeight - y)
        radius: Math.min(baseHeight / 2, ThemeBackend.borderRadius)
        color: pillGlass.active ? "transparent" : ThemeBackend.mauve

        Behavior on indent { enabled: morph.animated; NumberAnimation { duration: 320; easing.type: Easing.InOutCubic } }
        Behavior on baseHeight { enabled: morph.animated; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

        GlassFill {
            id: pillGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: ThemeBackend.mauve
            tintAmount: 0.22
            press: 0.3
        }

        StretchSpring {
            id: morph
            target: results.selectedAt.y
            reach: popup.s(42)
            animated: popup.searchNavigated
        }
    }

    ColumnLayout {
        id: resultsColumn
        width: parent.width
        spacing: popup.s(10)

        Repeater {
            model: results.visible ? popup.groupedSearchResults : []

            Item {
                id: tabCard
                required property var modelData

                Layout.fillWidth: true
                implicitHeight: tabColumn.implicitHeight + popup.s(12)

                Rectangle {
                    parent: cardLayer
                    y: tabCard.y
                    width: tabCard.width
                    height: tabCard.height
                    radius: ThemeBackend.borderRadius
                    color: cardGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

                    GlassFill {
                        id: cardGlass
                        anchors.fill: parent
                        radius: parent.radius
                        tintColor: ThemeBackend.surface0
                        tintAmount: 0.26
                    }
                }

                ColumnLayout {
                    id: tabColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: popup.s(6)
                    spacing: 0

                    Repeater {
                        model: tabCard.modelData
                        SearchResultRow {}
                    }
                }
            }
        }
    }
}
