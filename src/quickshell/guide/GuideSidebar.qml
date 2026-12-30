import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../"
import "../reusables"
import "../reusables/buttons"

Rectangle {
    id: sidebar
    required property var popup
    property alias tabsView: tabsFlickable
    property alias tabsItems: tabsRepeater

    readonly property int curTab: popup ? popup.currentTab : -1
    readonly property int expTab: popup ? popup.expandedTab : -1
    readonly property int curSub: popup ? popup.currentSubTab : -1
    readonly property int expSub: popup ? popup.expandedSub : -1
    readonly property real headerH: popup.s(40)
    readonly property real subH: popup.s(36)
    readonly property real gap: popup.s(2)
    readonly property real subIndent: popup.compact ? 0 : popup.s(20)
    readonly property real iconBox: popup.s(24)
    readonly property color activeColor: ThemeBackend.mauve
    readonly property color activeInk: ThemeBackend.liquidGlass ? ThemeBackend.mauve : ThemeBackend.crust
    readonly property color idleColor: ThemeBackend.subtext1
    readonly property color hoverFill: Qt.alpha(ThemeBackend.text, 0.06)

    function itemRadius(h) {
        return Math.min(h / 2, ThemeBackend.borderRadius);
    }

    component SubRow: Rectangle {
        id: subRow
        property var entry
        property bool isCurrent: false
        property bool hasChildren: false
        property real chevronProgress: 0.0
        signal activated()

        Layout.fillWidth: true
        Layout.preferredHeight: sidebar.subH
        radius: sidebar.itemRadius(height)

        readonly property color fg: isCurrent ? sidebar.activeInk : (subMa.containsMouse ? ThemeBackend.text : sidebar.idleColor)
        color: (!isCurrent && subMa.containsMouse && !subHoverGlass.active) ? sidebar.hoverFill : "transparent"
        Behavior on color { ColorAnimation { duration: 90 } }

        GlassFill {
            id: subHoverGlass
            anchors.fill: parent
            radius: parent.radius
            allowed: subMa.containsMouse && !subRow.isCurrent
            tintColor: ThemeBackend.surface1
            tintAmount: 0.25
            press: subMa.pressed ? 0.8 : 0.2
        }

        RowLayout {
            layoutDirection: I18n.layoutDirection
            anchors.fill: parent
            anchors.leftMargin: popup.compact ? (subRow.width - sidebar.iconBox) / 2 : popup.s(14)
            anchors.rightMargin: popup.compact ? (subRow.width - sidebar.iconBox) / 2 : popup.s(14)
            spacing: popup.s(12)

            Text {
                Layout.preferredWidth: sidebar.iconBox
                Layout.alignment: Qt.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
                text: subRow.entry.icon || "󰒓"
                font.family: ThemeBackend.iconFont
                font.pixelSize: popup.s(16)
                color: subRow.fg
                Behavior on color { ColorAnimation { duration: 90 } }
            }

            Text {
                visible: !popup.compact
                text: popup.tabTitle(subRow.entry)
                font.family: ThemeBackend.fontFamily
                font.weight: Font.Medium
                font.pixelSize: popup.s(13)
                color: subRow.fg
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                horizontalAlignment: I18n.textAlignment
                elide: Text.ElideRight
                Behavior on color { ColorAnimation { duration: 90 } }
            }

            Text {
                visible: subRow.hasChildren && !popup.compact
                text: "󰅀"
                font.family: ThemeBackend.iconFont
                font.pixelSize: popup.s(12)
                color: subRow.fg
                Layout.alignment: Qt.AlignVCenter
                rotation: subRow.chevronProgress * 180
            }
        }

        MouseArea {
            id: subMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                popup.closeSearch();
                popup.forceActiveFocus();
                subRow.activated();
            }
        }
    }

    function posIn(item, ancestor) {
        let pos = { x: 0, y: 0 };
        let p = item;
        while (p && p !== ancestor) {
            pos.x += p.x;
            pos.y += p.y;
            p = p.parent;
        }
        return pos;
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
            contentHeight: tabsCol.implicitHeight + popup.s(8)
            contentWidth: width
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Rectangle {
                id: activeHighlight
                z: -1
                radius: sidebar.itemRadius(height)
                color: activeGlass.active ? "transparent" : sidebar.activeColor
                property bool ready: false
                Timer { interval: 500; running: true; onTriggered: activeHighlight.ready = true }

                GlassFill {
                    id: activeGlass
                    anchors.fill: parent
                    radius: parent.radius
                    tintColor: sidebar.activeColor
                    tintAmount: 0.22
                    press: 0.3 + 0.7 * activeHighlight.lift
                }

                readonly property Item activeRow: {
                    void tabsRepeater.count;
                    let td = sidebar.curTab >= 0 ? tabsRepeater.itemAt(sidebar.curTab) : null;
                    if (!td) return null;
                    return td.isExpanded ? (td.rowItem(sidebar.curSub, sidebar.expSub) || td.headerItem) : td.headerItem;
                }
                readonly property var activePos: activeRow ? sidebar.posIn(activeRow, tabsCol) : ({ x: 0, y: 0 })
                readonly property real targetX: activePos.x
                readonly property real targetY: activePos.y
                readonly property real targetW: activeRow ? activeRow.width : 0
                readonly property real targetH: activeRow ? activeRow.height : sidebar.headerH

                readonly property bool isMoving: Math.abs(morph.head - targetY) > 0.5 || Math.abs(morph.tail - targetY) > 0.5 || Math.abs(x - targetX) > 0.5 || Math.abs(width - targetW) > 0.5
                property real lift: (activeGlass.active && isMoving) ? 1.0 : 0.0
                Behavior on lift { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                scale: 1.0 + 0.04 * lift
                opacity: popup.getTabOpacity(sidebar.curTab)
                transform: Translate { x: (I18n.rtl ? popup.s(24) : popup.s(-24)) * (1.0 - popup.getTabProgress(sidebar.curTab)) }

                visible: activeRow !== null

                x: targetX
                y: Math.max(0, morph.start)
                width: targetW
                height: Math.max(0, morph.start + morph.stretch + rowHeight - y)

                property real rowHeight: targetH

                StretchSpring {
                    id: morph
                    target: activeHighlight.targetY
                    animated: activeHighlight.ready
                }

                Behavior on x { enabled: activeHighlight.ready; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                Behavior on width { enabled: activeHighlight.ready; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                Behavior on rowHeight { enabled: activeHighlight.ready; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
            }

            ColumnLayout {
                id: tabsCol
                width: tabsFlickable.width
                spacing: sidebar.gap

                Repeater {
                    id: tabsRepeater
                    model: popup.tabsDefinition.length
                    delegate: ColumnLayout {
                        id: tabDelegate
                        required property int index

                        readonly property var modelData: popup.tabsModel[index]
                        readonly property int tabIndex: index
                        opacity: popup.getTabOpacity(tabIndex)
                        transform: Translate { x: (I18n.rtl ? popup.s(24) : popup.s(-24)) * (1.0 - popup.getTabProgress(tabIndex)) }
                        readonly property bool hasSubtabs: Boolean(modelData.subtabs && modelData.subtabs.length > 1)
                        readonly property bool isExpanded: hasSubtabs && sidebar.expTab === tabIndex
                        readonly property var topSubs: hasSubtabs ? modelData.subtabs.filter(st => st.groupIndex < 0) : []
                        readonly property real fullSubtabsHeight: hasSubtabs ? subCol.implicitHeight + popup.s(8) : 0
                        readonly property int curGroup: (hasSubtabs && sidebar.curTab === tabIndex && modelData.subtabs[sidebar.curSub]) ? modelData.subtabs[sidebar.curSub].groupIndex : -1
                        property alias headerItem: header

                        function rowItem(flat, expanded) {
                            void subRepeater.count;
                            let entry = modelData.subtabs[flat];
                            if (!entry) return null;
                            let top = entry.groupIndex >= 0 ? entry.groupIndex : flat;
                            let block = null;
                            for (let i = 0; i < topSubs.length; i++) {
                                if (topSubs[i].flatIndex === top) block = subRepeater.itemAt(i);
                            }
                            if (!block) return null;
                            if (entry.groupIndex < 0 || expanded !== entry.groupIndex) return block.row;
                            void block.childRepeater.count;
                            return block.childRepeater.itemAt(flat - entry.groupIndex - 1);
                        }
                        readonly property real sepH: modelData.separatorBefore ? popup.s(14) + 1 : 0
                        property real expandProgress: isExpanded ? 1.0 : 0.0
                        Behavior on expandProgress { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                        Layout.fillWidth: true
                        spacing: 0

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.topMargin: popup.s(6)
                            Layout.bottomMargin: popup.s(8)
                            Layout.leftMargin: popup.s(10)
                            Layout.rightMargin: popup.s(10)
                            Layout.preferredHeight: 1
                            visible: !!tabDelegate.modelData.separatorBefore
                            color: Qt.alpha(ThemeBackend.surface2, 0.4)
                        }

                        Rectangle {
                            id: header
                            Layout.fillWidth: true
                            Layout.preferredHeight: sidebar.headerH
                            radius: sidebar.itemRadius(height)
                            property bool active: false
                            Component.onCompleted: active = Qt.binding(() => tabDelegate.hasSubtabs ? (sidebar.curTab === tabDelegate.tabIndex && !tabDelegate.isExpanded) : (sidebar.curTab === tabDelegate.tabIndex))
                            readonly property color fg: active ? sidebar.activeInk : (headerMa.containsMouse ? ThemeBackend.text : sidebar.idleColor)
                            color: (!active && headerMa.containsMouse && !headerHoverGlass.active) ? sidebar.hoverFill : "transparent"
                            Behavior on color { ColorAnimation { duration: 90 } }


                            GlassFill {
                                id: headerHoverGlass
                                anchors.fill: parent
                                radius: parent.radius
                                allowed: headerMa.containsMouse && !header.active
                                tintColor: ThemeBackend.surface1
                                tintAmount: 0.25
                                press: headerMa.pressed ? 0.8 : 0.2
                            }

                            RowLayout {
                                layoutDirection: I18n.layoutDirection
                                anchors.fill: parent
                                anchors.leftMargin: popup.compact ? (header.width - sidebar.iconBox) / 2 : popup.s(14)
                                anchors.rightMargin: popup.compact ? (header.width - sidebar.iconBox) / 2 : popup.s(14)
                                spacing: popup.s(12)

                                Text {
                                    Layout.preferredWidth: sidebar.iconBox
                                    Layout.alignment: Qt.AlignVCenter
                                    horizontalAlignment: Text.AlignHCenter
                                    text: tabDelegate.modelData.icon || "󰒓"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: popup.s(18)
                                    color: header.fg
                                    Behavior on color { ColorAnimation { duration: 90 } }
                                }

                                Text {
                                    visible: !popup.compact
                                    text: popup.tabTitle(tabDelegate.modelData)
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Medium
                                    font.pixelSize: popup.s(13)
                                    color: header.fg
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    horizontalAlignment: I18n.textAlignment
                                    elide: Text.ElideRight
                                    Behavior on color { ColorAnimation { duration: 90 } }
                                }

                                Text {
                                    visible: tabDelegate.hasSubtabs && !popup.compact
                                    text: "󰅀"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: popup.s(12)
                                    color: header.fg
                                    Layout.alignment: Qt.AlignVCenter
                                    rotation: tabDelegate.expandProgress * 180
                                }
                            }

                            MouseArea {
                                id: headerMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    popup.closeSearch();
                                    popup.forceActiveFocus();
                                    if (tabDelegate.hasSubtabs) {
                                        if (popup.expandedTab === tabDelegate.tabIndex) {
                                            popup.expandedTab = -1;
                                        } else {
                                            popup.expandedTab = tabDelegate.tabIndex;
                                            if (popup.currentTab !== tabDelegate.tabIndex) {
                                                popup.currentTab = tabDelegate.tabIndex;
                                                popup.selectSub(0);
                                            }
                                        }
                                    } else {
                                        popup.expandedTab = -1;
                                        popup.currentTab = tabDelegate.tabIndex;
                                        popup.selectSub(0);
                                    }
                                }
                            }
                        }

                        Item {
                            visible: tabDelegate.hasSubtabs && tabDelegate.expandProgress > 0.001
                            Layout.fillWidth: true
                            Layout.preferredHeight: tabDelegate.fullSubtabsHeight * tabDelegate.expandProgress
                            opacity: Math.max(0.0, (tabDelegate.expandProgress - 0.15) / 0.85)
                            clip: true

                            Rectangle {
                                anchors.fill: parent
                                anchors.topMargin: popup.s(2)
                                anchors.bottomMargin: popup.s(2)
                                radius: ThemeBackend.borderRadius
                                color: Qt.alpha(ThemeBackend.surface1, 0.45)
                                visible: popup.compact
                            }

                            ColumnLayout {
                                id: subCol
                                anchors.fill: parent
                                anchors.topMargin: popup.s(4)
                                anchors.bottomMargin: popup.s(4)
                                anchors.leftMargin: I18n.rtl ? 0 : sidebar.subIndent
                                anchors.rightMargin: I18n.rtl ? sidebar.subIndent : 0
                                spacing: sidebar.gap

                                Repeater {
                                    id: subRepeater
                                    model: tabDelegate.topSubs
                                    delegate: ColumnLayout {
                                        id: subBlock
                                        required property var modelData
                                        required property int index

                                        readonly property var entry: modelData
                                        readonly property bool isGroup: !!entry.isGroup
                                        readonly property bool groupExpanded: isGroup && sidebar.expSub === entry.flatIndex
                                        property real groupProgress: groupExpanded ? 1.0 : 0.0
                                        Behavior on groupProgress { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                        readonly property bool tabLive: sidebar.curTab === tabDelegate.tabIndex && sidebar.expTab === tabDelegate.tabIndex
                                        property alias row: mainRow
                                        property alias childRepeater: childRepeater

                                        Layout.fillWidth: true
                                        spacing: 0

                                        SubRow {
                                            id: mainRow
                                            entry: subBlock.entry
                                            hasChildren: subBlock.isGroup
                                            chevronProgress: subBlock.groupProgress
                                            isCurrent: subBlock.tabLive && (subBlock.isGroup ? (tabDelegate.curGroup === subBlock.entry.flatIndex && !subBlock.groupExpanded) : sidebar.curSub === subBlock.entry.flatIndex)
                                            onActivated: {
                                                popup.currentTab = tabDelegate.tabIndex;
                                                popup.expandedTab = tabDelegate.tabIndex;
                                                if (!subBlock.isGroup) {
                                                    popup.selectSub(subBlock.entry.flatIndex);
                                                } else if (subBlock.groupExpanded) {
                                                    popup.expandedSub = -1;
                                                } else if (tabDelegate.curGroup === subBlock.entry.flatIndex) {
                                                    popup.expandedSub = subBlock.entry.flatIndex;
                                                } else {
                                                    popup.selectSub(subBlock.entry.firstLeaf);
                                                }
                                            }
                                        }

                                        Item {
                                            visible: subBlock.isGroup && subBlock.groupProgress > 0.001
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: (childCol.implicitHeight + sidebar.gap) * subBlock.groupProgress
                                            opacity: Math.max(0.0, (subBlock.groupProgress - 0.15) / 0.85)
                                            clip: true

                                            ColumnLayout {
                                                id: childCol
                                                anchors.fill: parent
                                                anchors.topMargin: sidebar.gap
                                                anchors.leftMargin: I18n.rtl ? 0 : sidebar.subIndent
                                                anchors.rightMargin: I18n.rtl ? sidebar.subIndent : 0
                                                spacing: sidebar.gap

                                                Repeater {
                                                    id: childRepeater
                                                    model: subBlock.isGroup ? tabDelegate.modelData.subtabs.slice(subBlock.entry.firstLeaf, subBlock.entry.firstLeaf + subBlock.entry.childCount) : []
                                                    delegate: SubRow {
                                                        required property var modelData
                                                        entry: modelData
                                                        isCurrent: subBlock.tabLive && subBlock.groupExpanded && sidebar.curSub === modelData.flatIndex
                                                        onActivated: {
                                                            popup.currentTab = tabDelegate.tabIndex;
                                                            popup.expandedTab = tabDelegate.tabIndex;
                                                            popup.selectSub(modelData.flatIndex);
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
