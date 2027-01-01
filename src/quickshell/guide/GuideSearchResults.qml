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
    readonly property real titleWidth: width * 0.34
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

    component SearchGroupHeader: Rectangle {
        id: heading
        required property var group
        required property bool nested
        required property string tab
        required property string subtab
        readonly property bool selected: !!group.page && results.selectedKey === group.page.key

        onSelectedChanged: if (selected) results.select(heading)

        Layout.fillWidth: true
        implicitHeight: popup.s(nested ? 32 : 38)
        radius: ThemeBackend.borderRadius
        color: !selected && headingMouse.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.5) : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }

        MouseArea {
            id: headingMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                popup.gotoTab(heading.tab, heading.subtab);
                popup.closeSearch();
            }
        }

        RowLayout {
            layoutDirection: I18n.layoutDirection
            anchors.fill: parent
            anchors.leftMargin: popup.s(10)
            anchors.rightMargin: popup.s(10)
            spacing: popup.s(10)

            Text {
                Layout.preferredWidth: popup.s(20)
                horizontalAlignment: Text.AlignHCenter
                text: heading.group.icon
                font.family: ThemeBackend.iconFont
                font.pixelSize: popup.s(heading.nested ? 14 : 17)
                color: heading.selected ? results.selectedInk : heading.nested ? ThemeBackend.subtext0 : ThemeBackend.mauve
                Behavior on color { ColorAnimation { duration: 150 } }
            }

            Text {
                Layout.fillWidth: true
                text: highlighted ? popup.highlightSearchText(heading.group.title) : heading.group.title
                readonly property bool highlighted: !!heading.group.page && !heading.selected
                textFormat: highlighted ? Text.StyledText : Text.PlainText
                font.family: ThemeBackend.fontFamily
                font.pixelSize: popup.s(heading.nested ? 12 : 14)
                font.weight: heading.nested ? Font.DemiBold : Font.Bold
                color: heading.selected ? results.selectedInk : heading.nested ? ThemeBackend.subtext1 : ThemeBackend.text
                Behavior on color { ColorAnimation { duration: 150 } }
                horizontalAlignment: I18n.textAlignment
                elide: Text.ElideRight
            }
        }
    }

    component SearchResultRow: Rectangle {
        id: row
        required property var modelData
        readonly property bool selected: results.selectedKey === modelData.key
        readonly property string description: popup.resolveI18nText(modelData.desc)

        onSelectedChanged: if (selected) results.select(row)

        Layout.fillWidth: true
        implicitHeight: popup.s(32)
        radius: ThemeBackend.borderRadius
        color: !selected && rowMouse.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.5) : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: popup.selectSearchResult(row.modelData)
        }

        RowLayout {
            layoutDirection: I18n.layoutDirection
            anchors.fill: parent
            anchors.leftMargin: popup.s(10)
            anchors.rightMargin: popup.s(10)
            spacing: popup.s(16)

            Text {
                Layout.fillWidth: !rowDescription.visible
                Layout.preferredWidth: rowDescription.visible ? results.titleWidth : -1
                text: row.selected ? popup.searchItemTitle(row.modelData) : popup.highlightSearchText(popup.searchItemTitle(row.modelData))
                textFormat: row.selected ? Text.PlainText : Text.StyledText
                font.family: ThemeBackend.fontFamily
                font.pixelSize: popup.s(13)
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
                    spacing: popup.s(2)

                    Repeater {
                        model: [tabCard.modelData].concat(tabCard.modelData.subs)

                        ColumnLayout {
                            id: groupColumn
                            required property var modelData
                            required property int index
                            readonly property bool nested: index > 0

                            Layout.fillWidth: true
                            Layout.leftMargin: nested && !I18n.rtl ? popup.s(30) : 0
                            Layout.rightMargin: nested && I18n.rtl ? popup.s(30) : 0
                            Layout.bottomMargin: nested ? popup.s(4) : 0
                            spacing: popup.s(2)

                            SearchGroupHeader {
                                group: groupColumn.modelData
                                nested: groupColumn.nested
                                tab: tabCard.modelData.key
                                subtab: groupColumn.nested ? groupColumn.modelData.key : ""
                            }

                            RowLayout {
                                visible: groupColumn.modelData.items.length > 0
                                layoutDirection: I18n.layoutDirection
                                spacing: popup.s(8)

                                Rectangle {
                                    Layout.preferredWidth: popup.s(2)
                                    Layout.fillHeight: true
                                    Layout.leftMargin: I18n.rtl ? 0 : popup.s(19)
                                    Layout.rightMargin: I18n.rtl ? popup.s(19) : 0
                                    radius: width / 2
                                    color: ThemeBackend.surface1
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    Repeater {
                                        model: groupColumn.modelData.items
                                        SearchResultRow {}
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
