import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../"
import "../reusables"
import "../reusables/buttons"

Rectangle {
    id: sidebar
    required property var popup

    readonly property real rowHeight: popup.s(32)
    readonly property real subHeight: popup.s(28)
    readonly property real subIndent: popup.compact ? 0 : popup.s(22)
    readonly property real gap: popup.s(2)
    readonly property real iconBox: popup.s(24)
    readonly property color activeColor: ThemeBackend.mauve
    readonly property color activeInk: ThemeBackend.liquidGlass ? ThemeBackend.mauve : ThemeBackend.crust

    function gapBefore(tab) {
        return popup.tabsModel[tab].separatorBefore ? popup.s(13) : 0;
    }

    function subRows(tab) {
        let subs = popup.tabsModel[tab].subtabs || [];
        let rows = [];
        for (let i = 0; subs.length > 1 && i < subs.length; i++) {
            let parent = subs[i].parent;
            let last = rows[rows.length - 1];
            if (!parent) rows.push({ model: subs[i], first: i, children: [] });
            else if (last && last.model.key === parent.key) last.children.push(subs[i]);
            else rows.push({ model: parent, first: i, children: [subs[i]] });
        }
        return rows;
    }

    readonly property var currentRows: subRows(popup.currentTab)
    readonly property var currentGroup: currentRows.find(row => row.children.length > 0 && popup.currentSubTab >= row.first && popup.currentSubTab < row.first + row.children.length) || null
    readonly property int currentRow: currentGroup
        ? currentRows.indexOf(currentGroup) + 1 + popup.currentSubTab - currentGroup.first
        : currentRows.findIndex(row => row.children.length === 0 && row.first === popup.currentSubTab)
    readonly property real currentSubsHeight: (currentRows.length + (currentGroup ? currentGroup.children.length : 0)) * (subHeight + gap)

    function rowTop(tab) {
        let y = gapBefore(tab);
        for (let i = 0; i < tab; i++) y += gapBefore(i) + rowHeight + gap;
        return y;
    }

    function reveal() {
        let tab = popup.currentTab;
        let top = rowTop(tab) - gapBefore(tab);
        let bottom = rowTop(tab) + rowHeight + currentSubsHeight + popup.s(8);
        let y = tabsFlickable.contentY;
        if (bottom > y + tabsFlickable.height) y = bottom - tabsFlickable.height;
        if (top < y) y = top;
        y = Math.max(0, Math.min(y, tabsFlickable.contentHeight - tabsFlickable.height));
        if (y === tabsFlickable.contentY) return;
        scrollAnim.to = y;
        scrollAnim.restart();
    }

    Connections {
        target: popup
        function onPageChanged() { sidebar.reveal(); }
    }

    component NavRow: Rectangle {
        id: row
        property var model
        property real origin: 0
        property bool lit: false
        property int level: 0
        readonly property bool nested: level > 0
        property real unfolded: -1
        readonly property real middle: origin + y + height / 2
        readonly property bool covered: pill.visible && pill.y <= middle && pill.y + pill.height >= middle
        readonly property color restInk: lit || mouse.containsMouse ? ThemeBackend.text : ThemeBackend.subtext1
        readonly property color ink: covered ? sidebar.activeInk : restInk
        signal activated()

        height: nested ? sidebar.subHeight : sidebar.rowHeight
        radius: Math.min(height / 2, ThemeBackend.borderRadius)
        color: mouse.containsMouse && !covered && !hoverGlass.active ? Qt.alpha(ThemeBackend.text, 0.06) : "transparent"
        Behavior on color { ColorAnimation { duration: 90 } }

        GlassFill {
            id: hoverGlass
            anchors.fill: parent
            radius: parent.radius
            allowed: mouse.containsMouse && !row.covered
            tintColor: ThemeBackend.surface1
            tintAmount: 0.25
            press: mouse.pressed ? 0.8 : 0.2
        }

        RowLayout {
            layoutDirection: I18n.layoutDirection
            anchors.fill: parent
            anchors.leftMargin: popup.compact ? (row.width - sidebar.iconBox) / 2 : popup.s(12)
            anchors.rightMargin: popup.compact ? (row.width - sidebar.iconBox) / 2 : popup.s(12)
            spacing: popup.s(row.nested ? 8 : 12)

            Text {
                Layout.preferredWidth: sidebar.iconBox
                Layout.alignment: Qt.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
                text: row.model.icon || ""
                font.family: ThemeBackend.iconFont
                font.pixelSize: popup.s(row.nested ? 14 : 17)
                color: pill.indent <= row.level * sidebar.subIndent + popup.s(12) ? row.ink : row.restInk
            }

            Text {
                visible: !popup.compact
                text: popup.tabTitle(row.model)
                textFormat: Text.PlainText
                font.family: ThemeBackend.fontFamily
                font.weight: Font.Medium
                font.pixelSize: popup.s(row.nested ? 12 : 13)
                color: row.ink
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                horizontalAlignment: I18n.textAlignment
                elide: Text.ElideRight
            }

            Text {
                visible: row.unfolded >= 0 && !popup.compact
                text: "󰅀"
                font.family: ThemeBackend.iconFont
                font.pixelSize: popup.s(12)
                color: row.ink
                Layout.alignment: Qt.AlignVCenter
                rotation: row.unfolded * 180
            }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                popup.closeSearch();
                popup.forceActiveFocus();
                row.activated();
            }
        }
    }

    x: I18n.rtl ? (parent.width - width) : 0
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: popup.compact ? popup.s(64) : popup.s(232)
    color: sidebarGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

    topLeftRadius: !I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
    bottomLeftRadius: !I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
    topRightRadius: I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
    bottomRightRadius: I18n.rtl ? ThemeBackend.clampedBorderRadius : 0

    Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    opacity: popup.introSidebar
    transform: Translate { x: (I18n.rtl ? popup.s(30) : popup.s(-30)) * (1.0 - popup.introSidebar) }

    GlassFill {
        id: sidebarGlass
        anchors.fill: parent
        topLeftRadius: sidebar.topLeftRadius
        topRightRadius: sidebar.topRightRadius
        bottomLeftRadius: sidebar.bottomLeftRadius
        bottomRightRadius: sidebar.bottomRightRadius
        tintColor: ThemeBackend.surface0
        tintAmount: 0.2
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: popup.s(12)
        spacing: popup.s(8)

        RowLayout {
            layoutDirection: I18n.layoutDirection
            Layout.fillWidth: true
            Layout.preferredHeight: popup.s(40)
            spacing: popup.s(8)

            Text {
                visible: !popup.compact
                Layout.fillWidth: true
                Layout.leftMargin: popup.s(10)
                horizontalAlignment: I18n.textAlignment
                text: I18n.t("guide.settings", "Settings")
                font.family: ThemeBackend.fontFamily
                font.pixelSize: popup.s(15)
                font.bold: true
                color: ThemeBackend.text
            }

            Item { visible: popup.compact; Layout.fillWidth: true }

            IconButton {
                id: searchBtn
                size: popup.s(34)
                Layout.preferredWidth: popup.s(34)
                Layout.preferredHeight: popup.s(34)
                Layout.alignment: Qt.AlignVCenter
                cornerRadius: ThemeBackend.borderRadius
                buttonIcon: "󰍉"
                iconFontSize: popup.s(16)
                glassShadow: 0
                accentColor: popup.searchActive ? Qt.alpha(ThemeBackend.mauve, 0.16) : Qt.alpha(ThemeBackend.surface0, 0.7)
                textColor: popup.searchActive ? ThemeBackend.mauve : ThemeBackend.text
                onClicked: popup.searchActive ? popup.closeSearch() : popup.openSearch()
            }

            Item { visible: popup.compact; Layout.fillWidth: true }
        }

        Flickable {
            id: tabsFlickable
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: {
                let last = popup.tabsModel.length - 1;
                return sidebar.rowTop(last) + sidebar.rowHeight + sidebar.currentSubsHeight + popup.s(8);
            }
            contentWidth: width
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            NumberAnimation {
                id: scrollAnim
                target: tabsFlickable
                property: "contentY"
                duration: 300
                easing.type: Easing.OutCubic
            }

            Rectangle {
                id: pill
                readonly property bool nested: sidebar.currentRow >= 0
                property real indent: nested ? sidebar.subIndent * (sidebar.currentGroup ? 2 : 1) : 0
                property real baseHeight: nested ? sidebar.subHeight : sidebar.rowHeight

                z: -1
                visible: popup.visible
                x: I18n.rtl ? 0 : indent
                width: tabsFlickable.width - indent
                y: Math.max(0, morph.start)
                height: Math.max(0, morph.start + morph.stretch + baseHeight - y)
                radius: Math.min(baseHeight / 2, ThemeBackend.borderRadius)
                color: pillGlass.active ? "transparent" : sidebar.activeColor
                opacity: popup.getTabOpacity(popup.currentTab)
                transform: Translate { x: (I18n.rtl ? popup.s(24) : popup.s(-24)) * (1.0 - popup.getTabProgress(popup.currentTab)) }

                Behavior on indent { enabled: morph.animated; NumberAnimation { duration: 320; easing.type: Easing.InOutCubic } }
                Behavior on baseHeight { enabled: morph.animated; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

                property real lift: pillGlass.active && morph.stretch > 0.5 ? 1.0 : 0.0
                Behavior on lift { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                scale: 1.0 + 0.04 * lift

                GlassFill {
                    id: pillGlass
                    anchors.fill: parent
                    radius: parent.radius
                    tintColor: sidebar.activeColor
                    tintAmount: 0.22
                    press: 0.3 + 0.7 * pill.lift
                }

                StretchSpring {
                    id: morph
                    target: sidebar.rowTop(popup.currentTab) + (pill.nested ? sidebar.rowHeight + sidebar.gap + sidebar.currentRow * (sidebar.subHeight + sidebar.gap) : 0)
                    reach: (sidebar.rowHeight + sidebar.gap) * 1.25
                    animated: popup.settledTab >= 0 && popup.introSidebar > 0
                }
            }

            Column {
                id: tabsCol
                width: tabsFlickable.width
                spacing: sidebar.gap

                Repeater {
                    model: popup.tabsDefinition.length
                    delegate: Item {
                        id: entry
                        required property int index
                        readonly property var tab: popup.tabsModel[index]
                        readonly property bool isCurrent: popup.currentTab === index
                        readonly property var rows: sidebar.subRows(index)
                        readonly property bool hasSubs: rows.length > 0
                        property real unfold: isCurrent && hasSubs ? 1 : 0
                        Behavior on unfold {
                            enabled: morph.animated
                            NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] }
                        }

                        width: tabsCol.width
                        height: subs.y + subs.height
                        opacity: popup.getTabOpacity(index)
                        transform: Translate { x: (I18n.rtl ? popup.s(24) : popup.s(-24)) * (1.0 - popup.getTabProgress(index)) }

                        Rectangle {
                            visible: !!entry.tab.separatorBefore
                            x: popup.s(10)
                            y: popup.s(5)
                            width: parent.width - x * 2
                            height: 1
                            color: Qt.alpha(ThemeBackend.surface2, 0.4)
                        }

                        NavRow {
                            id: tabRow
                            y: sidebar.gapBefore(entry.index)
                            width: parent.width
                            model: entry.tab
                            origin: entry.y
                            lit: entry.isCurrent
                            unfolded: entry.hasSubs ? entry.unfold : -1
                            onActivated: popup.navigate(entry.index, 0)
                        }

                        Item {
                            id: subs
                            x: I18n.rtl ? 0 : sidebar.subIndent
                            y: tabRow.y + tabRow.height
                            width: parent.width - sidebar.subIndent
                            height: subsColumn.height * entry.unfold
                            visible: entry.unfold > 0
                            enabled: entry.isCurrent
                            opacity: entry.unfold
                            clip: entry.unfold < 1

                            Column {
                                id: subsColumn
                                width: subs.width

                                Repeater {
                                    model: entry.rows

                                    Item {
                                        id: subEntry
                                        required property var modelData
                                        readonly property bool isGroup: modelData.children.length > 0
                                        readonly property bool open: isGroup && entry.isCurrent && !!sidebar.currentGroup && sidebar.currentGroup.model.key === modelData.model.key
                                        property real unfold: open ? 1 : 0
                                        Behavior on unfold {
                                            enabled: morph.animated
                                            NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] }
                                        }

                                        width: subsColumn.width
                                        height: leaves.y + leaves.height

                                        NavRow {
                                            id: subRow
                                            y: sidebar.gap
                                            width: parent.width
                                            model: subEntry.modelData.model
                                            origin: entry.y + subs.y + subEntry.y
                                            level: 1
                                            lit: subEntry.open
                                            unfolded: subEntry.isGroup ? subEntry.unfold : -1
                                            onActivated: popup.navigate(entry.index, subEntry.modelData.first)
                                        }

                                        Item {
                                            id: leaves
                                            x: I18n.rtl ? 0 : sidebar.subIndent
                                            y: subRow.y + subRow.height
                                            width: parent.width - sidebar.subIndent
                                            height: subEntry.modelData.children.length * (sidebar.subHeight + sidebar.gap) * subEntry.unfold
                                            visible: subEntry.unfold > 0
                                            enabled: subEntry.open
                                            opacity: subEntry.unfold
                                            clip: subEntry.unfold < 1

                                            Repeater {
                                                model: subEntry.modelData.children

                                                NavRow {
                                                    required property var modelData
                                                    required property int index
                                                    y: sidebar.gap + index * (sidebar.subHeight + sidebar.gap)
                                                    width: leaves.width
                                                    model: modelData
                                                    origin: entry.y + subs.y + subEntry.y + leaves.y
                                                    level: 2
                                                    onActivated: popup.navigate(entry.index, subEntry.modelData.first + index)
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
        }

        ClickButton {
            visible: Updater.state === "available"
                || Updater.state === "downloading"
                || Updater.state === "ready"
                || Updater.state === "needs_system"
                || Updater.state === "error"
            Layout.fillWidth: true
            implicitHeight: popup.s(38)
            cornerRadius: ThemeBackend.borderRadius
            buttonText: {
                if (popup.compact) return "";
                if (Updater.state === "downloading") {
                    return I18n.t("updater.sidebar.downloading", { pct: Math.round(Updater.progress * 100) }) || ("Downloading update… " + Math.round(Updater.progress * 100) + "%");
                }
                if (Updater.state === "ready") return I18n.t("updater.sidebar.ready") || "Restart to update";
                if (Updater.state === "needs_system") return I18n.t("updater.sidebar.needs_system") || "Update needs your password";
                if (Updater.state === "error") return I18n.t("updater.sidebar.failed") || "Update failed";
                return I18n.t("guide.update_available") || "Update available";
            }
            buttonIcon: Updater.state === "error" ? "󰀨" : (Updater.state === "needs_system" ? "󰌋" : "󰚰")
            iconFontSize: popup.s(16)
            textFontSize: popup.s(13)
            accentColor: Updater.state === "error" ? ThemeBackend.red : (Updater.state === "needs_system" ? ThemeBackend.peach : (Updater.state === "downloading" ? ThemeBackend.mauve : ThemeBackend.green))
            textColor: ThemeBackend.crust
            onClicked: popup.gotoTab("about")
        }
    }
}
