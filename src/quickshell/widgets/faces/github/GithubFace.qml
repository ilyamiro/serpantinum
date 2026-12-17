import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../reusables"
import "../../../"
import "../christmas"

Item {
    id: root
    anchors.fill: parent
    clip: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    property real minWidth: Scaler.s(520)
    property real maxWidth: Scaler.s(1200)
    property real minHeight: Scaler.s(140)
    property real maxHeight: Scaler.s(380)
    property real fixedAspect: 0
    property real minAspect: minWidth / maxHeight
    property real maxAspect: maxWidth / minHeight
    property bool isRound: false
    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode
    readonly property var levelColors: [
        githubData.getColorForLevel(0),
        githubData.getColorForLevel(1),
        githubData.getColorForLevel(2),
        githubData.getColorForLevel(3),
        githubData.getColorForLevel(4)
    ]
    readonly property real cellRadius: Math.max(2, Math.min(Scaler.s(4), Math.round(root.cellSize * 0.22)))
    readonly property real festiveBorderW: Festive.decorations ? Math.max(1, Scaler.s(1)) : 0
    readonly property color festiveBorderColor: Festive.decorations ? Qt.alpha(Festive.gold, 0.85) : "transparent"

    property alias username: githubData.username
    property alias rawContributionsList: githubData.rawContributionsList
    property alias weeks: githubData.weeks
    property alias totalContributions: githubData.totalContributions
    property alias loading: githubData.loading
    property alias hasError: githubData.hasError

    property alias selectedDay: githubData.selectedDay
    property bool isEditingUser: false
    property bool wantsKeyboardFocus: !previewMode && isEditingUser

    property alias currentYear: githubData.currentYear
    property alias selectedYear: githubData.selectedYear
    property alias minYear: githubData.minYear
    property alias maxYear: githubData.maxYear

    readonly property real spacing: Scaler.s(3)
    readonly property real monthGap: Scaler.s(8)
    readonly property real availH: Math.max(10, heatmapContainer.height)
    property real cellSize: Math.max(Scaler.s(10), Math.floor((availH - (6 * spacing)) / 7))
    property bool isResizing: false

    property bool _destroyed: false
    Component.onDestruction: _destroyed = true

    GithubData {
        id: githubData
        previewMode: root.previewMode
        onContributionsProcessed: Qt.callLater(() => { if (!root._destroyed) root.scrollToLatest(); })
    }

    Timer {
        id: resizeSettledTimer
        interval: 150
        repeat: false
        onTriggered: {
            root.isResizing = false;
            let nextSize = Math.max(Scaler.s(10), Math.floor((root.availH - (6 * root.spacing)) / 7));
            if (Math.abs(root.cellSize - nextSize) >= 1) {
                root.cellSize = nextSize;
            }
            root.scrollToLatest();
        }
    }

    onWidthChanged: {
        root.isResizing = true;
        resizeSettledTimer.restart();
    }

    onAvailHChanged: {
        root.isResizing = true;
        resizeSettledTimer.restart();
    }

    function scrollToLatest() {
        if (heatmapFlickable.contentWidth > heatmapFlickable.width) {
            heatmapFlickable.contentX = heatmapFlickable.contentWidth - heatmapFlickable.width;
        } else {
            heatmapFlickable.contentX = 0;
        }
    }

    function formatDate(dateStr) { return githubData.formatDate(dateStr); }
    function getColorForLevel(lvl) { return githubData.getColorForLevel(lvl); }
    function selectDefaultDate() { githubData.selectDefaultDate(); }
    function saveUsername(user) { githubData.saveUsername(user); }
    function loadUser(user, forceFetch) { githubData.loadUser(user, forceFetch); }
    function readCacheForYear(user, year) { githubData.readCacheForYear(user, year); }
    function fetchContributions(user, year) { githubData.fetchContributions(user, year); }

    TextMetrics {
        id: usernameTextMetrics
        font.family: ThemeBackend.fontFamily
        font.pixelSize: Scaler.s(11)
        font.weight: Font.Medium
        text: root.username !== "" ? root.username : I18n.t("widgets.github.set_user")
    }

    Rectangle {
        id: cardBg
        anchors.fill: parent
        color: (ThemeBackend.liquidGlass && widgetBgBlur.active) ? "transparent" : Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * root.surfaceOpacity)
        radius: ThemeBackend.clampedBorderRadius !== undefined ? ThemeBackend.clampedBorderRadius : ThemeBackend.borderRadius
        clip: true

        WallpaperBlur {
            id: widgetBgBlur
            z: -1
            opacity: root.surfaceOpacity
            anchors.fill: parent
            radius: parent.radius
        }

        Loader {
            active: Festive.decorations
            opacity: root.surfaceOpacity
            anchors.fill: parent
            z: 0
            sourceComponent: Rectangle {
                radius: cardBg.radius
                enabled: false
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.06) }
                    GradientStop { position: 1.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.05) }
                }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Scaler.s(8)
            spacing: Scaler.s(6)

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Scaler.s(30)
                spacing: Scaler.s(6)

                IconButton {
                    Layout.preferredWidth: Scaler.s(30)
                    Layout.preferredHeight: Scaler.s(30)
                    size: Scaler.s(30)
                    cornerRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(6)) : Scaler.s(6)
                    buttonIcon: root.isEditingUser ? "󰄬" : "󰏫"
                    iconFontSize: Scaler.s(14)
                    accentColor: root.isEditingUser ? ThemeBackend.green : ThemeBackend.surface1
                    bgOpacity: ThemeBackend.elementOpacity
                    textColor: root.isEditingUser ? ThemeBackend.surface0 : ThemeBackend.subtext0

                    onClicked: {
                        if (root.isEditingUser) {
                            let clean = usernameInput.text.trim();
                            root.isEditingUser = false;
                            if (clean !== root.username && clean !== "") {
                                root.saveUsername(clean);
                                root.loadUser(clean, false);
                            }
                        } else {
                            usernameInput.text = root.username;
                            root.isEditingUser = true;
                            Qt.callLater(function() {
                                if (usernameInput.forceInputFocus) {
                                    usernameInput.forceInputFocus();
                                } else if (usernameInput.forceActiveFocus) {
                                    usernameInput.forceActiveFocus();
                                }
                                if (usernameInput.selectAll) {
                                    usernameInput.selectAll();
                                }
                            });
                        }
                    }
                }

                Item {
                    id: usernameSlot
                    Layout.preferredWidth: root.isEditingUser ? Math.max(Scaler.s(100), usernameInput.implicitWidth) : Math.max(Scaler.s(44), usernameTextMetrics.width + Scaler.s(22))
                    Layout.fillWidth: root.isEditingUser
                    Layout.maximumWidth: root.isEditingUser ? Scaler.s(160) : -1
                    Layout.preferredHeight: Scaler.s(30)

                    ClickButton {
                        id: usernameDisplayButton
                        anchors.fill: parent
                        visible: !root.isEditingUser
                        enabled: !root.isEditingUser
                        cornerRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(6)) : Scaler.s(6)
                        horizontalPadding: Scaler.s(8)
                        textFontSize: Scaler.s(11)
                        accentColor: ThemeBackend.surface1
                        bgOpacity: ThemeBackend.elementOpacity
                        textColor: ThemeBackend.text
                        buttonText: root.username !== "" ? root.username : I18n.t("widgets.github.set_user")

                        onClicked: {
                            usernameInput.text = root.username;
                            root.isEditingUser = true;
                            Qt.callLater(function() {
                                if (usernameInput.forceInputFocus) {
                                    usernameInput.forceInputFocus();
                                } else if (usernameInput.forceActiveFocus) {
                                    usernameInput.forceActiveFocus();
                                }
                                if (usernameInput.selectAll) {
                                    usernameInput.selectAll();
                                }
                            });
                        }
                    }

                    Input {
                        id: usernameInput
                        anchors.fill: parent
                        visible: root.isEditingUser
                        enabled: root.isEditingUser
                        fontPixelSize: Scaler.s(11)
                        horizontalPadding: Scaler.s(8)
                        cornerRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(6)) : Scaler.s(6)
                        baseColor: ThemeBackend.surface1
                        bgOpacity: ThemeBackend.elementOpacity
                        textColor: ThemeBackend.text
                        subTextColor: ThemeBackend.subtext0
                        accentColor: ThemeBackend.green
                        leadingIcon: ""
                        showClearButton: false
                        placeholderText: I18n.t("widgets.types.user")
                        isBusy: root.loading && !root.isEditingUser
                        hasError: false

                        Keys.onEscapePressed: {
                            usernameInput.text = root.username;
                            root.isEditingUser = false;
                        }

                        onAccepted: function(finalText) {
                            let clean = (finalText !== undefined ? finalText : usernameInput.text).trim();
                            root.isEditingUser = false;
                            if (clean !== root.username && clean !== "") {
                                root.saveUsername(clean);
                                root.loadUser(clean, false);
                            }
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(6)) : Scaler.s(6)
                        color: "transparent"
                        visible: root.isEditingUser
                        z: 10
                    }
                }

                Item {
                    Layout.preferredWidth: Scaler.s(104)
                    Layout.preferredHeight: Scaler.s(30)

                    Loader {
                        active: Festive.decorations
                        anchors.fill: parent
                        z: -1
                        sourceComponent: WidgetControlGlow {
                            glowColor: Festive.green
                            activeGlow: false
                            running: root.christmasRunning
                        }
                    }

                    NumberSelector {
                        id: yearSelector
                        anchors.fill: parent
                        cornerRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(6)) : Scaler.s(6)
                        from: root.minYear
                        to: root.maxYear
                        stepSize: 1.0
                        decimals: 0
                        value: root.selectedYear
                        fontPixelSize: Scaler.s(11)
                        iconFontSize: Scaler.s(12)
                        baseColor: Qt.alpha(Festive.decorations ? Qt.tint(ThemeBackend.surface1, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.16)) : ThemeBackend.surface1, ThemeBackend.elementOpacity)
                        buttonColor: Qt.alpha(ThemeBackend.surface2 !== undefined ? ThemeBackend.surface2 : Qt.lighter(ThemeBackend.surface1, 1.1), ThemeBackend.elementOpacity)
                        textColor: ThemeBackend.text
                        accentColor: Festive.decorations ? Festive.green : ThemeBackend.green
                        buttonTextColor: ThemeBackend.subtext0

                        onValueChanged: {
                            let y = Math.round(value);
                            if (y !== root.selectedYear) {
                                root.selectedYear = y;
                                if (root.username !== "") {
                                    root.readCacheForYear(root.username, y);
                                }
                            }
                        }
                    }

                    Loader {
                        active: Festive.decorations
                        anchors.fill: parent
                        z: 10
                        sourceComponent: WidgetControlOver {
                            detailKind: "holly"
                            mirrored: I18n.rtl
                            seed: 521
                            running: root.christmasRunning
                            accentColor: Festive.red
                        }
                    }
                }

                ClickButton {
                    Layout.preferredHeight: Scaler.s(30)
                    Layout.minimumWidth: Scaler.s(60)
                    cornerRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(6)) : Scaler.s(6)
                    horizontalPadding: Scaler.s(10)
                    textFontSize: Scaler.s(11)
                    accentColor: ThemeBackend.surface1
                    bgOpacity: ThemeBackend.elementOpacity
                    textColor: root.hasError ? ThemeBackend.red : (root.loading ? ThemeBackend.subtext0 : ThemeBackend.text)
                    buttonText: {
                        if (root.loading) return "...";
                        if (root.hasError) return I18n.t("widgets.github.error");
                        if (root.username === "") return "0 " + I18n.t("widgets.github.commits");
                        return root.totalContributions + " " + (root.totalContributions === 1 ? I18n.t("widgets.github.commit") : I18n.t("widgets.github.commits"));
                    }

                    onClicked: {
                        if (root.username !== "") {
                            AppMatcher.execDetached(["xdg-open", "https://github.com/" + root.username]);
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                }

                ClickButton {
                    Layout.preferredWidth: Scaler.s(142)
                    Layout.minimumWidth: Scaler.s(90)
                    Layout.preferredHeight: Scaler.s(30)
                    cornerRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(6)) : Scaler.s(6)
                    horizontalPadding: Scaler.s(8)
                    textFontSize: Scaler.s(10)
                    accentColor: ThemeBackend.surface1
                    bgOpacity: ThemeBackend.elementOpacity
                    textColor: ThemeBackend.text
                    buttonText: {
                        if (root.selectedDay) {
                            let cnt = root.selectedDay.count || 0;
                            let commitLabel = cnt === 1 ? I18n.t("widgets.github.commit") : I18n.t("widgets.github.commits");
                            return cnt + " " + commitLabel + " • " + root.formatDate(root.selectedDay.date);
                        }
                        return I18n.t("widgets.github.no_day_selected");
                    }

                    onClicked: {
                        root.selectDefaultDate();
                    }
                }

                Item {
                    Layout.preferredWidth: Scaler.s(30)
                    Layout.preferredHeight: Scaler.s(30)

                    Loader {
                        active: Festive.decorations
                        anchors.fill: parent
                        z: -1
                        sourceComponent: WidgetControlGlow {
                            glowColor: Festive.red
                            activeGlow: root.loading
                            running: root.christmasRunning
                        }
                    }

                    IconButton {
                        anchors.fill: parent
                        size: Scaler.s(30)
                        cornerRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(6)) : Scaler.s(6)
                        buttonIcon: "󰑓"
                        iconFontSize: Scaler.s(14)
                        accentColor: Festive.decorations ? Qt.tint(ThemeBackend.surface1, Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.28)) : ThemeBackend.surface1
                        bgOpacity: ThemeBackend.elementOpacity
                        textColor: Festive.decorations ? Festive.gold : ThemeBackend.subtext0

                        onClicked: {
                            if (root.username !== "") {
                                root.fetchContributions(root.username, root.selectedYear);
                            }
                        }
                    }

                    Loader {
                        active: Festive.decorations
                        anchors.fill: parent
                        z: 10
                        sourceComponent: WidgetControlOver {
                            detailKind: "star"
                            mirrored: I18n.rtl
                            seed: 541
                            running: root.christmasRunning
                            accentColor: Festive.red
                        }
                    }
                }
            }

            Item {
                id: heatmapContainer
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                Flickable {
                    id: heatmapFlickable
                    anchors.fill: parent
                    contentWidth: weeksRow.width
                    contentHeight: parent.height
                    boundsBehavior: Flickable.StopAtBounds
                    flickableDirection: Flickable.HorizontalFlick
                    clip: true

                    WheelHandler {
                        target: heatmapFlickable
                        onWheel: function(event) {
                            let delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                            heatmapFlickable.contentX = Math.max(0, Math.min(heatmapFlickable.contentWidth - heatmapFlickable.width, heatmapFlickable.contentX - delta));
                        }
                    }

                    Item {
                        id: weeksHost
                        width: weeksRow.width
                        height: parent.height

                        Row {
                            id: weeksRow
                            spacing: 0
                            height: parent.height

                            Repeater {
                                id: weeksRepeater
                                model: root.weeks

                                delegate: Row {
                                    id: weekRow
                                    spacing: 0
                                    height: parent.height
                                    readonly property var weekData: modelData
                                    readonly property real monthOffset: (weekData.isNewMonth && index > 0) ? root.monthGap : 0

                                    Item {
                                        width: weekRow.monthOffset
                                        height: 1
                                    }

                                    Column {
                                        id: dayCol
                                        spacing: root.spacing
                                        width: root.cellSize
                                        anchors.verticalCenter: parent.verticalCenter

                                        Repeater {
                                            model: weekData.days

                                            delegate: Rectangle {
                                                readonly property var dayObj: modelData
                                                width: root.cellSize
                                                height: root.cellSize
                                                radius: root.cellRadius
                                                color: dayObj === null ? "transparent" : root.levelColors[Math.max(0, Math.min(4, dayObj.level || 0))]
                                                border.width: (Festive.decorations && dayObj && dayObj.level >= 4) ? root.festiveBorderW : 0
                                                border.color: (Festive.decorations && dayObj && dayObj.level >= 4) ? root.festiveBorderColor : "transparent"
                                            }
                                        }
                                    }

                                    Item {
                                        width: root.spacing
                                        height: 1
                                    }
                                }
                            }
                        }

                        Rectangle {
                            id: activeCellOverlay
                            property var dayObj: null
                            property real popScale: 1.0
                            property real flashOpacity: 0.0
                            property bool isHovered: false
                            property bool isPressed: false
                            readonly property color baseColor: dayObj ? root.levelColors[Math.max(0, Math.min(4, dayObj.level || 0))] : "transparent"

                            z: 5
                            visible: dayObj !== null && (isHovered || isPressed || popScale > 1.001 || flashOpacity > 0.001)
                            width: root.cellSize
                            height: root.cellSize
                            radius: root.cellRadius
                            color: dayObj === null ? "transparent" : (isPressed ? Qt.darker(baseColor, 1.12) : (isHovered ? Qt.lighter(baseColor, 1.12) : baseColor))
                            border.width: (Festive.decorations && dayObj && dayObj.level >= 4) ? root.festiveBorderW : 0
                            border.color: (Festive.decorations && dayObj && dayObj.level >= 4) ? root.festiveBorderColor : "transparent"
                            Behavior on color { enabled: activeCellOverlay.visible; ColorAnimation { duration: 150 } }

                            scale: (dayObj === null ? 1.0 : (isPressed ? 1.08 : (isHovered ? 1.04 : 1.0))) * popScale
                            Behavior on scale {
                                enabled: activeCellOverlay.visible
                                NumberAnimation {
                                    duration: 250
                                    easing.type: Easing.OutQuint
                                }
                            }

                            SequentialAnimation {
                                id: tilePopAnim
                                NumberAnimation {
                                    target: activeCellOverlay
                                    property: "popScale"
                                    to: 1.1
                                    duration: 110
                                    easing.type: Easing.OutQuad
                                }
                                NumberAnimation {
                                    target: activeCellOverlay
                                    property: "popScale"
                                    to: 1.0
                                    duration: 400
                                    easing.type: Easing.OutQuint
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: activeCellOverlay.radius
                                color: "#ffffff"
                                opacity: activeCellOverlay.flashOpacity
                                visible: opacity > 0.001
                                clip: true

                                NumberAnimation {
                                    id: tileFlashAnim
                                    target: activeCellOverlay
                                    property: "flashOpacity"
                                    to: 0
                                    duration: 400
                                    easing.type: Easing.OutExpo
                                }
                            }
                        }

                        MouseArea {
                            id: gridMa
                            anchors.fill: parent
                            enabled: !root.isResizing && !root.previewMode
                            hoverEnabled: true
                            cursorShape: activeCellOverlay.isHovered ? Qt.PointingHandCursor : Qt.ArrowCursor

                            function hitCell(mx, my) {
                                let count = weeksRepeater.count;
                                if (count <= 0) return null;
                                let colH = 7 * root.cellSize + 6 * root.spacing;
                                let topY = (weeksHost.height - colH) / 2;
                                let relY = my - topY;
                                if (relY < 0 || relY >= colH) return null;
                                let strideY = root.cellSize + root.spacing;
                                let dayIdx = Math.floor(relY / strideY);
                                if (dayIdx < 0 || dayIdx >= 7 || (relY - dayIdx * strideY) > root.cellSize) return null;

                                for (let i = 0; i < count; i++) {
                                    let wr = weeksRepeater.itemAt(i);
                                    if (!wr) continue;
                                    let cellX = wr.x + wr.monthOffset;
                                    if (mx >= cellX && mx <= cellX + root.cellSize) {
                                        let wd = wr.weekData;
                                        if (!wd || !wd.days || dayIdx >= wd.days.length) return null;
                                        let d = wd.days[dayIdx];
                                        if (!d) return null;
                                        return { day: d, x: cellX, y: topY + dayIdx * strideY };
                                    }
                                    if (mx < cellX) break;
                                }
                                return null;
                            }

                            function updateHover(mx, my) {
                                let hit = hitCell(mx, my);
                                if (hit) {
                                    activeCellOverlay.x = hit.x;
                                    activeCellOverlay.y = hit.y;
                                    activeCellOverlay.dayObj = hit.day;
                                    activeCellOverlay.isHovered = true;
                                } else {
                                    activeCellOverlay.isHovered = false;
                                }
                            }

                            onPositionChanged: (mouse) => updateHover(mouse.x, mouse.y)
                            onEntered: updateHover(mouseX, mouseY)
                            onExited: {
                                activeCellOverlay.isHovered = false;
                                activeCellOverlay.isPressed = false;
                            }
                            onPressed: (mouse) => {
                                updateHover(mouse.x, mouse.y);
                                activeCellOverlay.isPressed = activeCellOverlay.isHovered;
                            }
                            onReleased: activeCellOverlay.isPressed = false
                            onCanceled: activeCellOverlay.isPressed = false
                            onClicked: (mouse) => {
                                let hit = hitCell(mouse.x, mouse.y);
                                if (hit && hit.day) {
                                    activeCellOverlay.x = hit.x;
                                    activeCellOverlay.y = hit.y;
                                    activeCellOverlay.dayObj = hit.day;
                                    tilePopAnim.restart();
                                    activeCellOverlay.flashOpacity = 0.4;
                                    tileFlashAnim.restart();
                                    if (typeof Sounds !== "undefined") {
                                        Sounds.playSfx("reusables/iconbutton/click.wav");
                                    }
                                    root.selectedDay = hit.day;
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: Scaler.s(4)
                    visible: root.weeks.length === 0

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: Scaler.s(22)
                        color: root.hasError ? ThemeBackend.red : ThemeBackend.subtext0
                        text: root.hasError ? "󰅚" : (root.loading ? "󰑓" : "󰊤")
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Scaler.s(10)
                        font.weight: Font.Medium
                        color: root.hasError ? ThemeBackend.red : ThemeBackend.subtext0
                        text: {
                            if (root.loading) return I18n.t("widgets.github.fetching");
                            if (root.hasError) return I18n.t("widgets.github.fetch_error", { user: root.username }).replace("{user}", root.username);
                            if (root.username === "") return I18n.t("widgets.github.enter_username");
                            return I18n.t("widgets.github.no_contributions");
                        }
                    }
                }
            }
        }

        Loader {
            active: Festive.decorations
            anchors.fill: parent
            z: 20
            sourceComponent: GithubChristmasDecor {
                running: root.christmasRunning
                cardRadius: cardBg.radius
            }
        }
    }
}
