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
    readonly property color idleColor: ThemeBackend.subtext1
    readonly property color hoverFill: Qt.alpha(ThemeBackend.text, 0.06)

    function itemRadius(h) {
        return ThemeBackend.liquidGlass ? ThemeBackend.glassControlRadius(ThemeBackend.borderRadius, h) : Math.min(h / 2, ThemeBackend.borderRadius);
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

        readonly property color fg: isCurrent ? (ThemeBackend.liquidGlass ? ThemeBackend.text : sidebar.activeColor) : (subMa.containsMouse ? ThemeBackend.text : sidebar.idleColor)
        color: (!isCurrent && subMa.containsMouse) ? (ThemeBackend.liquidGlass ? ThemeBackend.glassPlatterHover : sidebar.hoverFill) : "transparent"
        Behavior on color { ColorAnimation { duration: 90 } }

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
                text: I18n.t("guide.tabs." + (subRow.entry.key || subRow.entry.id).toLowerCase(), subRow.entry.name || subRow.entry.id)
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

    readonly property real insetPad: ThemeBackend.liquidGlass ? popup.s(10) : 0
    z: ThemeBackend.liquidGlass ? 2 : 0
    x: I18n.rtl ? (parent.width - width - insetPad) : insetPad
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    anchors.topMargin: insetPad
    anchors.bottomMargin: insetPad
    width: popup.compact ? popup.s(64) : popup.s(232)
    color: (ThemeBackend.liquidGlass && sidebarBlur.active) ? "transparent" : (ThemeBackend.liquidGlass ? ThemeBackend.glassPlatter : Qt.alpha(ThemeBackend.surface0, 0.4))

    readonly property real insetRadius: ThemeBackend.concentricRadius(parent ? parent.radius : ThemeBackend.clampedBorderRadius, insetPad)
    topLeftRadius: ThemeBackend.liquidGlass ? insetRadius : (!I18n.rtl ? ThemeBackend.clampedBorderRadius : 0)
    bottomLeftRadius: ThemeBackend.liquidGlass ? insetRadius : (!I18n.rtl ? ThemeBackend.clampedBorderRadius : 0)
    topRightRadius: ThemeBackend.liquidGlass ? insetRadius : (I18n.rtl ? ThemeBackend.clampedBorderRadius : 0)
    bottomRightRadius: ThemeBackend.liquidGlass ? insetRadius : (I18n.rtl ? ThemeBackend.clampedBorderRadius : 0)

    Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    opacity: popup.introSidebar
    transform: Translate {
        x: (I18n.rtl ? popup.s(30) : popup.s(-30)) * (1.0 - popup.introSidebar)
        onXChanged: if (ThemeBackend.liquidGlass && sidebarBlur.active) sidebarBlur.pokeTrack()
    }

    Item {
        id: sidebarVisual
        anchors.fill: parent
        z: 0

        WallpaperBlur {
            id: sidebarBlur
            z: -1
            anchors.fill: parent
            standalone: true
            surfaceEnabled: ThemeBackend.liquidGlass && popup.visible
            rim: 0.62
            tint: ThemeBackend.isLightTheme ? 0.30 : 0.28
            blurStrength: 1.35
            saturation: 0.72
            topLeftRadius: sidebar.topLeftRadius
            topRightRadius: sidebar.topRightRadius
            bottomLeftRadius: sidebar.bottomLeftRadius
            bottomRightRadius: sidebar.bottomRightRadius
        }

        ColumnLayout {
            id: sidebarCol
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

        Item {
            id: tabsViewport
            Layout.fillWidth: true
            Layout.fillHeight: true

            Flickable {
                id: tabsFlickable
                anchors.fill: parent
                contentHeight: tabsCol.implicitHeight + popup.s(8)
                contentWidth: width
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Rectangle {
                    id: activeHighlight
                    z: -1
                    radius: Math.min(width / 2, height / 2, sidebar.itemRadius(targetH))
                    color: activeGlass.active ? "transparent" : Qt.alpha(sidebar.activeColor, 0.16)
                    property bool ready: false
                    Timer { interval: 500; running: true; onTriggered: activeHighlight.ready = true }
                    Connections {
                        target: ThemeBackend
                        function onLiquidGlassChanged() {
                            activeHighlight.snapVert();
                        }
                    }

                    GlassFill {
                        id: activeGlass
                        anchors.fill: parent
                        radius: parent.radius
                        role: "elevated"
                        shadow: 0
                        rim: 0.42
                        tintColor: ThemeBackend.surface1
                        tintAmount: 0.26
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

                    property real actualTop: 0
                    property real actualBottom: sidebar.headerH
                    property real lastTargetCenterY: 0
                    property bool placed: false

                    function snapVert() {
                        topEdgeAnim.stop();
                        bottomEdgeAnim.stop();
                        actualTop = targetY;
                        actualBottom = targetY + targetH;
                        lastTargetCenterY = targetY + targetH * 0.5;
                    }

                    function syncVert() {
                        if (!activeRow) return;
                        if (!placed || !ready || !ThemeBackend.liquidGlass) {
                            snapVert();
                            placed = true;
                            return;
                        }
                        const cy = targetY + targetH * 0.5;
                        const goingDown = cy > lastTargetCenterY + 0.5;
                        const goingUp = cy < lastTargetCenterY - 0.5;
                        lastTargetCenterY = cy;
                        topEdgeAnim.stop();
                        topEdgeAnim.duration = goingUp ? 145 : 320;
                        topEdgeAnim.easing.type = goingUp ? Easing.OutCubic : Easing.OutBack;
                        topEdgeAnim.easing.overshoot = goingUp ? 0 : 0.65;
                        topEdgeAnim.to = targetY;
                        topEdgeAnim.start();
                        bottomEdgeAnim.stop();
                        bottomEdgeAnim.duration = goingDown ? 145 : 320;
                        bottomEdgeAnim.easing.type = goingDown ? Easing.OutCubic : Easing.OutBack;
                        bottomEdgeAnim.easing.overshoot = goingDown ? 0 : 0.65;
                        bottomEdgeAnim.to = targetY + targetH;
                        bottomEdgeAnim.start();
                    }

                    onTargetYChanged: syncVert()
                    onTargetHChanged: syncVert()
                    onActiveRowChanged: syncVert()
                    Component.onCompleted: syncVert()

                    NumberAnimation { id: topEdgeAnim; target: activeHighlight; property: "actualTop"; duration: 250; easing.type: Easing.OutQuint }
                    NumberAnimation { id: bottomEdgeAnim; target: activeHighlight; property: "actualBottom"; duration: 250; easing.type: Easing.OutQuint }

                    readonly property real currentH: Math.max(0, actualBottom - actualTop)
                    readonly property real stretchNorm: Math.min(1, Math.max(0, (currentH - targetH) / Math.max(24, targetH * 1.4)))
                    readonly property bool isMoving: Math.abs(actualTop - targetY) > 0.5 || Math.abs(actualBottom - (targetY + targetH)) > 0.5 || Math.abs(x - targetX) > 0.5 || Math.abs(width - targetW) > 0.5
                    property real lift: (ThemeBackend.liquidGlass && isMoving) ? 1.0 : 0.0
                    Behavior on lift { NumberAnimation { duration: 210; easing.type: Easing.OutCubic } }
                    opacity: popup.getTabOpacity(sidebar.curTab) * (ThemeBackend.liquidGlass ? (1.0 - 0.72 * lift) : 1.0)
                    transform: [
                        Scale {
                            origin.x: activeHighlight.width * 0.5
                            origin.y: activeHighlight.height * 0.5
                            xScale: 1.0 + 0.03 * activeHighlight.lift - 0.035 * activeHighlight.stretchNorm
                            yScale: 1.0 + 0.03 * activeHighlight.lift + 0.04 * activeHighlight.stretchNorm
                        },
                        Translate { x: (I18n.rtl ? popup.s(24) : popup.s(-24)) * (1.0 - popup.getTabProgress(sidebar.curTab)) }
                    ]

                    visible: activeRow !== null

                    x: targetX
                    y: ThemeBackend.liquidGlass ? actualTop : targetY
                    width: targetW
                    height: ThemeBackend.liquidGlass ? currentH : targetH

                    Behavior on x { enabled: activeHighlight.ready; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                    Behavior on y { enabled: activeHighlight.ready && !ThemeBackend.liquidGlass; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                    Behavior on width { enabled: activeHighlight.ready; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                    Behavior on height { enabled: activeHighlight.ready && !ThemeBackend.liquidGlass; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                }

            ColumnLayout {
                id: tabsCol
                width: tabsFlickable.width
                spacing: sidebar.gap

                Repeater {
                    id: tabsRepeater
                    model: popup.tabsModel
                    delegate: ColumnLayout {
                        id: tabDelegate
                        required property var modelData
                        required property int index

                        readonly property int tabIndex: index
                        opacity: popup.getTabOpacity(tabIndex)
                        transform: Translate { x: (I18n.rtl ? popup.s(24) : popup.s(-24)) * (1.0 - popup.getTabProgress(tabIndex)) }
                        readonly property bool hasSubtabs: Boolean(modelData.subtabs && modelData.subtabs.length > 0)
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
                            color: ThemeBackend.liquidGlass ? ThemeBackend.glassSubtleBorder : Qt.alpha(ThemeBackend.surface2, 0.4)
                        }

                        Rectangle {
                            id: header
                            Layout.fillWidth: true
                            Layout.preferredHeight: sidebar.headerH
                            radius: sidebar.itemRadius(height)
                            property bool active: false
                            Component.onCompleted: active = Qt.binding(() => tabDelegate.hasSubtabs ? (sidebar.curTab === tabDelegate.tabIndex && !tabDelegate.isExpanded) : (sidebar.curTab === tabDelegate.tabIndex))
                            readonly property color fg: active ? (ThemeBackend.liquidGlass ? ThemeBackend.text : sidebar.activeColor) : (headerMa.containsMouse ? ThemeBackend.text : sidebar.idleColor)
                            color: (!active && headerMa.containsMouse) ? (ThemeBackend.liquidGlass ? ThemeBackend.glassPlatterHover : sidebar.hoverFill) : "transparent"
                            Behavior on color { ColorAnimation { duration: 90 } }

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
                                    text: I18n.t("guide.tabs." + (tabDelegate.modelData.key || tabDelegate.modelData.id).toLowerCase(), tabDelegate.modelData.name || tabDelegate.modelData.id)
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

    LiquidLensOverlay {
        id: sidebarLens
        z: 5
        sourceItem: sidebarVisual
        x: sidebarCol.x + tabsViewport.x + activeHighlight.x
        y: sidebarCol.y + tabsViewport.y + activeHighlight.y - tabsFlickable.contentY
        width: activeHighlight.width
        height: activeHighlight.height
        radius: activeHighlight.radius
        activeAmount: activeHighlight.lift
        motion: activeHighlight.stretchNorm
        energy: activeHighlight.lift
        shadowAmt: 0.26
        transform: Scale {
            origin.x: sidebarLens.width * 0.5
            origin.y: sidebarLens.height * 0.5
            xScale: 1.0 + 0.025 * activeHighlight.lift - 0.025 * activeHighlight.stretchNorm
            yScale: 1.0 + 0.025 * activeHighlight.lift + 0.035 * activeHighlight.stretchNorm
        }
    }
}
