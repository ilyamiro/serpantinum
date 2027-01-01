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
    readonly property bool indexing: typed && !popup.searchIndexReady

    contentHeight: resultsColumn.implicitHeight + popup.s(10)
    contentWidth: width
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    ScrollBar.vertical: StyledScrollBar {
        policy: ScrollBar.AlwaysOff
        rootObj: results.popup
    }

    component SearchGroupHeader: RowLayout {
        id: heading
        required property var group
        readonly property bool clickable: group.tab !== ""

        layoutDirection: I18n.layoutDirection
        spacing: popup.s(8)

        Text {
            visible: heading.group.icon !== ""
            text: heading.group.icon
            font.family: ThemeBackend.iconFont
            font.pixelSize: popup.s(14)
            color: headingText.color
        }

        Text {
            id: headingText
            Layout.fillWidth: true
            text: heading.group.title
            textFormat: Text.PlainText
            font.family: ThemeBackend.fontFamily
            font.pixelSize: popup.s(12)
            font.weight: Font.DemiBold
            color: headingHover.hovered ? ThemeBackend.text : ThemeBackend.subtext0
            horizontalAlignment: I18n.textAlignment
            elide: Text.ElideRight
        }

        HoverHandler {
            id: headingHover
            enabled: heading.clickable
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            enabled: heading.clickable
            onTapped: {
                popup.gotoTab(heading.group.tab, heading.group.subtab);
                popup.closeSearch();
            }
        }
    }

    component SearchResultRow: Rectangle {
        id: row
        required property var modelData
        readonly property var selectedItem: popup.flatSearchResults[popup.searchSelectedIndex] || null
        readonly property bool selected: !!selectedItem && selectedItem.key === modelData.key
        readonly property string description: popup.resolveI18nText(modelData.desc)

        onSelectedChanged: if (selected) popup.ensureSearchItemVisible(row)

        Layout.fillWidth: true
        implicitHeight: popup.s(description !== "" ? 52 : 42)
        radius: ThemeBackend.borderRadius
        color: {
            if (rowGlass.active) return "transparent";
            if (selected) return Qt.alpha(ThemeBackend.mauve, 0.16);
            return rowMouse.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.5) : "transparent";
        }
        Behavior on color { ColorAnimation { duration: 120 } }

        GlassFill {
            id: rowGlass
            anchors.fill: parent
            radius: parent.radius
            allowed: row.selected || rowMouse.containsMouse
            tintColor: row.selected ? ThemeBackend.mauve : ThemeBackend.surface1
            tintAmount: 0.22
            press: rowMouse.pressed ? 0.8 : 0.2
        }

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
            anchors.leftMargin: popup.s(12)
            anchors.rightMargin: popup.s(14)
            spacing: popup.s(12)

            Text {
                Layout.preferredWidth: popup.s(24)
                horizontalAlignment: Text.AlignHCenter
                text: row.modelData.icon
                font.family: ThemeBackend.iconFont
                font.pixelSize: popup.s(16)
                color: row.selected ? ThemeBackend.mauve : ThemeBackend.subtext0
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: popup.s(2)

                Text {
                    Layout.fillWidth: true
                    text: popup.highlightSearchText(popup.searchItemTitle(row.modelData))
                    textFormat: Text.StyledText
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(13)
                    font.weight: Font.Medium
                    color: ThemeBackend.text
                    horizontalAlignment: I18n.textAlignment
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    visible: row.description !== ""
                    text: popup.highlightSearchText(row.description)
                    textFormat: Text.StyledText
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(11)
                    color: ThemeBackend.subtext0
                    horizontalAlignment: I18n.textAlignment
                    elide: Text.ElideRight
                }
            }

            Text {
                visible: row.selected
                text: "󰌑"
                font.family: ThemeBackend.iconFont
                font.pixelSize: popup.s(15)
                color: ThemeBackend.mauve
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

    ColumnLayout {
        id: resultsColumn
        width: parent.width
        spacing: popup.s(6)

        Repeater {
            model: results.visible ? popup.groupedSearchResults : []

            ColumnLayout {
                id: group
                required property var modelData
                required property int index

                Layout.fillWidth: true
                spacing: popup.s(6)

                SearchGroupHeader {
                    Layout.fillWidth: true
                    Layout.topMargin: popup.s(group.index === 0 ? 2 : 10)
                    Layout.leftMargin: popup.s(14)
                    Layout.rightMargin: popup.s(14)
                    group: group.modelData
                }

                SettingsBlob {
                    Repeater {
                        model: group.modelData.items
                        SearchResultRow {}
                    }
                }
            }
        }
    }
}
