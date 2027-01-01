pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../reusables"

Item {
    id: root
    required property var host

    readonly property real sideMargin: host.s(220)
    readonly property real gap: host.s(10)
    readonly property bool snapping: host.isFilterAnimating || host.isModelChanging

    MouseArea {
        anchors.fill: parent
        onClicked: root.host.dismissRequested()
        onWheel: (wheel) => root.host.handleWheel(wheel, root.host.gridColumns)
    }

    MouseArea {
        anchors.fill: grid
        onWheel: (wheel) => root.host.handleWheel(wheel, root.host.gridColumns)
    }

    Binding {
        target: root.host
        property: "gridColumns"
        value: grid.columns
    }

    Binding {
        target: root.host
        property: "contentTop"
        value: grid.y
    }

    Connections {
        target: root.host
        function onSnapRequested(index) {
            scrollSettle.stop();
            grid.forceLayout();
            let totalRows = Math.ceil(grid.count / grid.columns);
            let row = Math.floor(Math.max(0, index) / grid.columns);
            let top = Math.max(0, Math.min(row - Math.floor(grid.rows / 2), totalRows - grid.rows));
            grid.contentY = grid.originY + top * grid.cellHeight;
        }
    }

    Loader {
        anchors.left: grid.left
        anchors.right: grid.right
        anchors.bottom: grid.top
        anchors.leftMargin: -root.host.s(16)
        anchors.rightMargin: -root.host.s(16)
        height: root.host.s(34)
        active: Festive.decorations
        sourceComponent: Component {
            WallpaperLightString {
                id: gridLights
                host: root.host
                readonly property int swags: Math.max(3, Math.round(width / root.host.s(260)))
                readonly property real sag: root.host.s(12)
                readonly property real hookY: root.host.s(6)
                function swagPoint(i, t) {
                    let span = width / swags;
                    return {
                        x: span * (i + t),
                        y: hookY + sag * 4 * t * (1 - t),
                        a: Math.atan2(sag * 4 * (1 - 2 * t), span) * 180 / Math.PI
                    };
                }
                wirePoints: {
                    let out = [];
                    for (let i = 0; i < swags; i++) {
                        for (let k = 0; k <= 24; k++) out.push(swagPoint(i, k / 24));
                    }
                    return out;
                }
                bulbPoints: {
                    let out = [];
                    for (let i = 0; i < swags; i++) {
                        let ts = [0.2, 0.4, 0.6, 0.8];
                        for (let k = 0; k < ts.length; k++) out.push(swagPoint(i, ts[k]));
                    }
                    return out;
                }
            }
        }
    }

    Item {
        id: sharedGridMask
        width: Math.max(0, grid.cellWidth - root.gap)
        height: Math.max(0, grid.cellHeight - root.gap)
        Rectangle { anchors.fill: parent; anchors.margins: 1; radius: ThemeBackend.borderRadius }
        visible: false
        layer.enabled: root.visible && width > 0 && height > 0
        layer.smooth: true
    }

    GridView {
        id: grid
        readonly property real areaTop: root.host.s(190)
        readonly property real areaHeight: parent.height - areaTop - root.host.s(110)
        readonly property real areaWidth: parent.width - root.sideMargin * 2
        readonly property int columns: Math.max(2, Math.round(areaWidth / root.host.s(330)))
        readonly property real naturalCellHeight: (Math.floor(areaWidth / columns) - root.gap) * 9 / 16 + root.gap
        readonly property int rows: Math.max(1, Math.floor(areaHeight / naturalCellHeight)) + 1
        x: (parent.width - width) / 2
        y: (parent.height - height + root.host.s(48) + root.host.toolbarGap) / 2
        width: columns * cellWidth
        height: rows * cellHeight
        clip: true

        cellHeight: Math.floor(areaHeight / rows)
        cellWidth: Math.round((cellHeight - root.gap) * 16 / 9 + root.gap)

        model: root.host.wallpaperModel
        currentIndex: scrollMouse.scrolling ? -1 : root.host.pickerView.currentIndex
        interactive: false
        keyNavigationEnabled: false
        cacheBuffer: Math.round(cellHeight * 0.5)
        reuseItems: true

        highlightRangeMode: GridView.ApplyRange
        preferredHighlightBegin: 0
        preferredHighlightEnd: height
        highlightFollowsCurrentItem: true
        highlightMoveDuration: root.snapping || scrollMouse.scrolling ? 0 : 320

        add: Transition {
            enabled: root.host.allowAddAnimation && !root.snapping
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 250; easing.type: Easing.OutCubic }
        }
        displaced: Transition {
            enabled: root.host.allowAddAnimation && !root.snapping
            NumberAnimation { properties: "x,y"; duration: 320; easing.type: Easing.OutCubic }
        }

        delegate: Item {
            id: cell
            required property int index
            required property var model
            width: grid.cellWidth
            height: grid.cellHeight
            z: wallCard.selected ? 10 : (wallCard.hovered ? 5 : 1)

            readonly property bool isSettled: !root.host.isScrollingBlocked && root.host.pickerView.settledIndex === index

            GridView.onPooled: wallCard.poolReset()
            GridView.onReused: wallCard.reuseReset()

            Item {
                anchors.fill: parent
                scale: wallCard.selected ? 1.04 : (wallCard.hovered ? 1.02 : 1.0)
                Behavior on scale { enabled: !wallCard.pooled; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                WallpaperStyleCard {
                    id: wallCard
                    host: root.host
                    anchors.centerIn: parent
                    width: grid.cellWidth - root.gap
                    height: grid.cellHeight - root.gap
                    sharedMask: sharedGridMask
                    itemIndex: cell.index
                    fileName: cell.model.fileName !== undefined ? String(cell.model.fileName) : ""
                    fileUrl: cell.model.fileUrl !== undefined ? String(cell.model.fileUrl) : ""
                    posterUrl: cell.model.posterUrl !== undefined ? String(cell.model.posterUrl) : ""
                    isVideo: !!cell.model.isVideo
                    bucket: cell.model.bucket !== undefined ? String(cell.model.bucket) : ""
                    selected: cell.isSettled
                    decorSelected: cell.isSettled && root.host.pickerView.decorSettledIndex === cell.index
                    restDim: 0.3
                    animateDim: true
                }
            }
        }
    }

    Rectangle {
        id: scrollTrack
        readonly property real ratio: grid.contentHeight > 0 ? Math.min(1, grid.height / grid.contentHeight) : 1
        visible: ratio < 0.999
        anchors.left: grid.right
        anchors.leftMargin: root.host.s(18)
        y: grid.y
        width: root.host.s(4)
        height: grid.height
        radius: width / 2
        color: Qt.alpha(ThemeBackend.surface1, 0.45)

        Rectangle {
            id: scrollHandle
            width: parent.width
            radius: width / 2
            height: Math.max(root.host.s(24), parent.height * scrollTrack.ratio)
            readonly property real travel: grid.contentHeight - grid.height
            y: travel > 0 ? (parent.height - height) * Math.max(0, Math.min(1, (grid.contentY - grid.originY) / travel)) : 0
            color: Festive.decorations ? Festive.gold : ThemeBackend.text
            opacity: 0.75
        }

        NumberAnimation {
            id: scrollSettle
            target: grid
            property: "contentY"
            duration: 180
            easing.type: Easing.OutCubic
            onStopped: scrollMouse.scrolling = false
        }

        MouseArea {
            id: scrollMouse
            anchors.fill: parent
            anchors.leftMargin: -root.host.s(14)
            anchors.rightMargin: -root.host.s(14)
            preventStealing: true
            cursorShape: blocked ? Qt.ArrowCursor : (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
            property real grabOffset: 0
            property int column: 0
            property bool scrolling: false
            readonly property bool blocked: root.host.isScrollingBlocked || root.host.isApplying

            function scrollTo(mouseY) {
                if (blocked) return;
                let space = scrollTrack.height - scrollHandle.height;
                if (space <= 0 || scrollHandle.travel <= 0) return;
                let ratio = Math.max(0, Math.min(1, (mouseY - grabOffset) / space));
                grid.contentY = grid.originY + ratio * scrollHandle.travel;
                selectVisibleRow();
            }

            function settle() {
                let top = Math.round((grid.contentY - grid.originY) / grid.cellHeight);
                scrollSettle.to = grid.originY + top * grid.cellHeight;
                scrollSettle.start();
            }

            function selectVisibleRow() {
                let cols = grid.columns;
                let cur = Math.max(0, root.host.pickerView.currentIndex);
                let top = Math.round((grid.contentY - grid.originY) / grid.cellHeight);
                let row = Math.max(top, Math.min(top + grid.rows - 1, Math.floor(cur / cols)));
                let next = Math.min(grid.count - 1, row * cols + column);
                if (next !== cur) root.host.stepToNextValidIndex(next - cur);
            }

            onPressed: (mouse) => {
                scrollSettle.stop();
                scrolling = true;
                column = Math.max(0, root.host.pickerView.currentIndex) % grid.columns;
                let onHandle = mouse.y >= scrollHandle.y && mouse.y <= scrollHandle.y + scrollHandle.height;
                grabOffset = onHandle ? mouse.y - scrollHandle.y : scrollHandle.height / 2;
                if (!onHandle) scrollTo(mouse.y);
            }
            onPositionChanged: (mouse) => scrollTo(mouse.y)
            onReleased: settle()
            onCanceled: settle()
            onWheel: (wheel) => root.host.handleWheel(wheel, root.host.gridColumns)
        }
    }
}
