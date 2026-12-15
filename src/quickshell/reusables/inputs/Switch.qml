import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../"
import "../../"

Item {
    id: root
    implicitWidth: Math.max(120, (root.maxNeededWidth > 0 ? root.maxNeededWidth : 28) * (root.options ? root.options.length : 1))
    implicitHeight: 32

    property var options: ["x", "y"]
    property int currentIndex: 0

    property color accentColor: ThemeBackend.blue
    property color baseColor: "#1affffff"
    property color textColor: ThemeBackend.text
    property color activeTextColor: ThemeBackend.crust

    property int cornerRadius: 8
    property int smallRadius: 2
    property int fontPixelSize: 11
    property int minFontPixelSize: 7
    property real horizontalPadding: 10
    property bool enabled: true
    property string switchSound: "reusables/switch/sfx.wav"

    signal valueChanged(int index, string value)
    signal toggled(int index)
    signal clicked()

    property real flashOpacity: 0.0
    property real popScale: 1.0
    readonly property bool glassActive: baseGlass.active

    property int itemsRevision: 0
    property real maxNeededWidth: 0
    property real totalNeededWidth: 0
    property var allocatedWidths: []

    function recalculateLayout() {
        var count = root.options ? root.options.length : 0;
        if (count === 0) {
            root.allocatedWidths = [];
            return;
        }

        var needs = [];
        var totalNeeded = 0;
        var maxNeeded = 0;

        for (var i = 0; i < count; i++) {
            var it = tabsRepeater.itemAt(i);
            var req = it ? it.fitWidth : 28;
            needs.push(req);
            totalNeeded += req;
            if (req > maxNeeded) {
                maxNeeded = req;
            }
        }

        root.maxNeededWidth = maxNeeded;
        root.totalNeededWidth = totalNeeded;

        var availableW = root.width;
        if (availableW <= 0) {
            availableW = Math.max(120, maxNeeded * count);
        }

        var equalW = availableW / count;
        var widths = [];

        if (maxNeeded <= equalW) {
            for (var i = 0; i < count; i++) {
                widths.push(equalW);
            }
        } else if (availableW >= totalNeeded) {
            var totalDeficit = 0;
            var totalSurplus = 0;

            for (var i = 0; i < count; i++) {
                if (needs[i] > equalW) {
                    totalDeficit += (needs[i] - equalW);
                } else {
                    totalSurplus += (equalW - needs[i]);
                }
            }

            var f = totalSurplus > 0 ? (totalDeficit / totalSurplus) : 0;
            if (f > 1.0) f = 1.0;

            for (var i = 0; i < count; i++) {
                if (needs[i] > equalW) {
                    widths.push(needs[i]);
                } else {
                    widths.push(equalW - f * (equalW - needs[i]));
                }
            }
        } else {
            for (var i = 0; i < count; i++) {
                widths.push(totalNeeded > 0 ? (availableW * (needs[i] / totalNeeded)) : equalW);
            }
        }

        root.allocatedWidths = widths;
    }

    property int highlightIndex: currentIndex

    onWidthChanged: recalculateLayout()
    onOptionsChanged: recalculateLayout()
    onFontPixelSizeChanged: recalculateLayout()

    property real bgOpacity: 1.0
    function withBgOpacity(c) { return Qt.rgba(c.r, c.g, c.b, c.a * root.bgOpacity); }

    Rectangle {
        id: bgShape
        anchors.fill: parent
        radius: root.cornerRadius
        color: ThemeBackend.liquidGlass ? "transparent" : root.withBgOpacity(root.baseColor)
        clip: !baseGlass.active && !bgShape.lensGlassActive
        opacity: root.enabled ? 1.0 : 0.5

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on opacity { NumberAnimation { duration: 150 } }

        scale: root.popScale
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

        GlassFill {
            id: baseGlass
            anchors.fill: parent
            allowed: root.bgOpacity > 0.01
            role: "well"
            radius: root.cornerRadius
            tintColor: root.baseColor
            tintAmount: 0.22 * (ThemeBackend.liquidGlass ? (root.bgOpacity > 0.01 ? 1.0 : 0.0) : root.bgOpacity)
        }

        readonly property Item currentTabItem: (root.itemsRevision >= 0 && tabsRepeater && root.options && root.currentIndex >= 0 && root.currentIndex < tabsRepeater.count)
            ? tabsRepeater.itemAt(root.currentIndex)
            : null
        readonly property real hlTopLeftRadius: (!I18n.rtl ? root.currentIndex === 0 : root.currentIndex === root.options.length - 1) ? root.cornerRadius : root.smallRadius
        readonly property real hlBottomLeftRadius: (!I18n.rtl ? root.currentIndex === 0 : root.currentIndex === root.options.length - 1) ? root.cornerRadius : root.smallRadius
        readonly property real hlTopRightRadius: (!I18n.rtl ? root.currentIndex === root.options.length - 1 : root.currentIndex === 0) ? root.cornerRadius : root.smallRadius
        readonly property real hlBottomRightRadius: (!I18n.rtl ? root.currentIndex === root.options.length - 1 : root.currentIndex === 0) ? root.cornerRadius : root.smallRadius

        readonly property bool lensGlassActive: activeTabHighlightLoader.item !== null && activeTabHighlightLoader.item.glassActive

        Rectangle {
            id: solidHighlight
            visible: !bgShape.lensGlassActive && bgShape.currentTabItem !== null
            y: 0
            height: bgShape.height
            x: bgShape.currentTabItem ? bgShape.currentTabItem.x : 0
            width: bgShape.currentTabItem ? bgShape.currentTabItem.width : 0
            z: 0
            color: root.accentColor
            topLeftRadius: bgShape.hlTopLeftRadius
            bottomLeftRadius: bgShape.hlBottomLeftRadius
            topRightRadius: bgShape.hlTopRightRadius
            bottomRightRadius: bgShape.hlBottomRightRadius

            Behavior on x { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
            Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
            Behavior on color { ColorAnimation { duration: 150 } }
            Behavior on topLeftRadius { NumberAnimation { duration: 150 } }
            Behavior on bottomLeftRadius { NumberAnimation { duration: 150 } }
            Behavior on topRightRadius { NumberAnimation { duration: 150 } }
            Behavior on bottomRightRadius { NumberAnimation { duration: 150 } }
        }

        Loader {
            id: activeTabHighlightLoader
            z: bgShape.lensGlassActive ? 2 : 0
            active: ThemeBackend.liquidGlass
            sourceComponent: Component {
                GlassLens {
                    readonly property real inset: Math.min(3, Math.max(2, Math.round(bgShape.height * 0.08)))
                    shown: bgShape.currentTabItem !== null
                    targetX: bgShape.currentTabItem ? (bgShape.currentTabItem.x + inset) : 0
                    targetY: inset
                    targetWidth: bgShape.currentTabItem ? Math.max(0, bgShape.currentTabItem.width - inset * 2) : 0
                    targetHeight: Math.max(0, bgShape.height - inset * 2)
                    topLeftRadius: bgShape.hlTopLeftRadius <= 0 ? 0 : Math.min(bgShape.hlTopLeftRadius, Math.max(2, bgShape.hlTopLeftRadius - inset))
                    bottomLeftRadius: bgShape.hlBottomLeftRadius <= 0 ? 0 : Math.min(bgShape.hlBottomLeftRadius, Math.max(2, bgShape.hlBottomLeftRadius - inset))
                    topRightRadius: bgShape.hlTopRightRadius <= 0 ? 0 : Math.min(bgShape.hlTopRightRadius, Math.max(2, bgShape.hlTopRightRadius - inset))
                    bottomRightRadius: bgShape.hlBottomRightRadius <= 0 ? 0 : Math.min(bgShape.hlBottomRightRadius, Math.max(2, bgShape.hlBottomRightRadius - inset))
                    tintColor: root.accentColor
                    tintAmount: 0.4
                    shadow: 1
                    restPress: 0.35
                    pulse: Math.min(1, root.flashOpacity * 2.5)
                    magnify: 1000
                    maxMagnify: 0.16
                    fastDuration: 200
                    slowDuration: 350
                    liftDuration: 250
                }
            }
        }

        Row {
            id: tabsRow
            layoutDirection: I18n.layoutDirection
            anchors.fill: parent
            spacing: 0
            z: bgShape.lensGlassActive ? 3 : 1

            Repeater {
                id: tabsRepeater
                model: root.options
                onCountChanged: if (typeof root !== "undefined" && root) root.recalculateLayout()
                onItemAdded: if (typeof root !== "undefined" && root) root.itemsRevision++
                onItemRemoved: if (typeof root !== "undefined" && root) root.itemsRevision++

                Item {
                    id: optionItem
                    required property string modelData
                    required property int index

                    readonly property real fitWidth: Math.max(28, Math.ceil(optMetrics.width) + root.horizontalPadding * 2)

                    width: (root.allocatedWidths && root.allocatedWidths.length > optionItem.index)
                        ? root.allocatedWidths[optionItem.index]
                        : (root.options && root.options.length > 0 ? (parent.width / root.options.length) : 0)
                    height: parent.height

                    Component.onCompleted: if (typeof root !== "undefined" && root) root.recalculateLayout()

                    TextMetrics {
                        id: optMetrics
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.DemiBold
                        font.pixelSize: (typeof root !== "undefined" && root) ? root.fontPixelSize : 11
                        text: optionItem.modelData
                        onWidthChanged: if (typeof root !== "undefined" && root) root.recalculateLayout()
                    }

                    Rectangle {
                        anchors.fill: parent
                        topLeftRadius: optionItem.index === 0 ? root.cornerRadius : root.smallRadius
                        bottomLeftRadius: optionItem.index === 0 ? root.cornerRadius : root.smallRadius
                        topRightRadius: optionItem.index === root.options.length - 1 ? root.cornerRadius : root.smallRadius
                        bottomRightRadius: optionItem.index === root.options.length - 1 ? root.cornerRadius : root.smallRadius
                        color: root.currentIndex === optionItem.index ? "transparent" : (optionMa.containsMouse ? (ThemeBackend.liquidGlass ? ThemeBackend.glassPlatter : "#1affffff") : "transparent")
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: root.horizontalPadding
                        anchors.rightMargin: root.horizontalPadding
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: optionItem.modelData
                        font.family: ThemeBackend.fontFamily
                        font.weight: root.currentIndex === optionItem.index ? Font.DemiBold : Font.Normal
                        font.pixelSize: root.fontPixelSize
                        fontSizeMode: Text.Fit
                        minimumPixelSize: root.minFontPixelSize
                        color: {
                            if (root.currentIndex !== optionItem.index) return root.textColor;
                            if (!ThemeBackend.liquidGlass) return root.activeTextColor;
                            return !ThemeBackend.isNeutralColor(root.accentColor) ? ThemeBackend.glassContrastText(root.accentColor) : ThemeBackend.text;
                        }
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    MouseArea {
                        id: optionMa
                        anchors.fill: parent
                        enabled: root.enabled
                        hoverEnabled: true
                        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

                        onClicked: {
                            if (!root.enabled) return;
                            if (root.currentIndex !== optionItem.index) {
                                root.currentIndex = optionItem.index;
                                root.valueChanged(optionItem.index, optionItem.modelData);
                                root.toggled(optionItem.index);
                            }
                            btnPopAnim.start();
                            root.flashOpacity = 0.2;
                            btnFlashAnim.start();
                            if (typeof Sounds !== "undefined") {
                                Sounds.playSfx(root.switchSound);
                            }
                            root.clicked();
                        }
                    }
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: root.cornerRadius
            color: "#ffffff"
            opacity: root.flashOpacity
            visible: !baseGlass.active && root.flashOpacity > 0.001
            z: 2
        }

        NumberAnimation {
            id: btnFlashAnim
            target: root
            property: "flashOpacity"
            to: 0
            duration: 400
            easing.type: Easing.OutExpo
        }
    }

    SequentialAnimation {
        id: btnPopAnim
        NumberAnimation { target: root; property: "popScale"; to: 1.04; duration: 100; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
    }
}
