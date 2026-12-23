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

    property real minWidth: Scaler.s(280)
    property real maxWidth: Scaler.s(500)
    property real minHeight: Scaler.s(160)
    property real maxHeight: Scaler.s(280)
    property real fixedAspect: 0
    property real minAspect: 1.0
    property real maxAspect: 1.95
    property bool isRound: false

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode
    readonly property color accentColor: Festive.decorations ? Festive.green : ThemeBackend.green
    readonly property int ctrlHeight: Math.round(Scaler.s(30))
    readonly property int ctrlRadius: Math.round(ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(6)) : Scaler.s(6))

    property alias username: githubData.username
    property alias weeks: githubData.weeks
    property alias totalContributions: githubData.totalContributions
    property alias loading: githubData.loading
    property alias hasError: githubData.hasError

    property bool isEditingUser: false
    property bool wantsKeyboardFocus: !previewMode && isEditingUser

    readonly property var visibleWeeks: {
        let list = githubData.rawContributionsList || [];
        if (list.length === 0) return [];

        let lastParts = list[list.length - 1].date.split("-");
        if (lastParts.length !== 3) return [];
        let lastY = parseInt(lastParts[0]);
        let lastM = parseInt(lastParts[1]) - 1;
        let lastD = parseInt(lastParts[2]);
        let monthsBack = lastD <= 10 ? 3 : 2;
        let startDate = new Date(lastY, lastM - monthsBack, 1);
        let startKey = startDate.getFullYear() + "-" + String(startDate.getMonth() + 1).padStart(2, "0") + "-01";

        let sliced = [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].date >= startKey) sliced.push(list[i]);
        }
        if (sliced.length === 0) return [];

        let firstParts = sliced[0].date.split("-");
        let firstDate = new Date(parseInt(firstParts[0]), parseInt(firstParts[1]) - 1, parseInt(firstParts[2]));
        let firstDow = (firstDate.getDay() + 6) % 7;

        let weeksArr = [];
        let curWeek = [];
        let prevMonth = -1;

        for (let p = 0; p < firstDow; p++) curWeek.push(null);

        function pushWeek(weekDays) {
            let primaryMonth = -1;
            let midDay = weekDays[3];
            if (midDay && midDay.date) {
                primaryMonth = parseInt(midDay.date.split("-")[1]) - 1;
            } else {
                for (let d = 0; d < 7; d++) {
                    if (weekDays[d] && weekDays[d].date) {
                        primaryMonth = parseInt(weekDays[d].date.split("-")[1]) - 1;
                        break;
                    }
                }
            }
            let isMonthStart = (prevMonth !== -1 && primaryMonth !== -1 && primaryMonth !== prevMonth);
            if (primaryMonth !== -1) prevMonth = primaryMonth;
            weeksArr.push({ days: weekDays, isNewMonth: isMonthStart });
        }

        for (let i = 0; i < sliced.length; i++) {
            curWeek.push(sliced[i]);
            if (curWeek.length === 7) {
                pushWeek(curWeek);
                curWeek = [];
            }
        }

        if (curWeek.length > 0) {
            while (curWeek.length < 7) curWeek.push(null);
            pushWeek(curWeek);
        }

        return weeksArr;
    }

    readonly property real spacing: Math.max(2, Math.round(Scaler.s(4)))
    readonly property real monthGap: Math.max(6, Math.round(Scaler.s(10)))
    readonly property real availH: Math.max(10, heatmapContainer.height)
    property real cellSize: Math.max(Scaler.s(10), Math.floor((availH - (6 * spacing)) / 7))

    function scrollToLatest() {
        if (heatmapFlickable.contentWidth > heatmapFlickable.width) {
            heatmapFlickable.contentX = heatmapFlickable.contentWidth - heatmapFlickable.width;
        } else {
            heatmapFlickable.contentX = 0;
        }
    }

    Timer {
        id: resizeSettledTimer
        interval: 150
        repeat: false
        onTriggered: {
            let nextSize = Math.max(Scaler.s(10), Math.floor((root.availH - (6 * root.spacing)) / 7));
            if (Math.abs(root.cellSize - nextSize) >= 1) {
                root.cellSize = nextSize;
            }
            root.scrollToLatest();
        }
    }

    onWidthChanged: resizeSettledTimer.restart()
    onAvailHChanged: resizeSettledTimer.restart()

    function beginEditUser() {
        if (root.previewMode) return;
        usernameInput.text = githubData.username;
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

    function commitEditUser(rawText) {
        let clean = (rawText !== undefined ? rawText : usernameInput.text).trim();
        root.isEditingUser = false;
        if (clean !== githubData.username && clean !== "") {
            githubData.saveUsername(clean);
            githubData.loadUser(clean, false);
        }
    }

    property bool _destroyed: false
    Component.onDestruction: _destroyed = true

    GithubData {
        id: githubData
        previewMode: root.previewMode
        onContributionsProcessed: Qt.callLater(() => { if (!root._destroyed) root.scrollToLatest(); })
    }

    HoverHandler {
        enabled: !root.previewMode
        onHoveredChanged: if (hovered) githubData.refreshIfStale()
    }

    Rectangle {
        id: cardBg
        anchors.fill: parent
        color: Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * root.surfaceOpacity)
        radius: ThemeBackend.clampedBorderRadius !== undefined ? ThemeBackend.clampedBorderRadius : ThemeBackend.borderRadius
        clip: true

        WallpaperBlur {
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
            anchors.margins: Math.round(Scaler.s(8))
            spacing: Math.round(Scaler.s(6))

            RowLayout {
                id: headerRow
                Layout.fillWidth: true
                Layout.preferredHeight: root.ctrlHeight
                Layout.maximumHeight: root.ctrlHeight
                layoutDirection: I18n.layoutDirection
                spacing: Math.round(Scaler.s(6))

                ClickButton {
                    id: usernameButton
                    visible: !root.isEditingUser
                    enabled: !root.isEditingUser && !root.previewMode
                    Layout.fillWidth: true
                    Layout.minimumWidth: Math.round(Scaler.s(48))
                    Layout.preferredWidth: Math.ceil(usernameButton.implicitWidth)
                    Layout.maximumWidth: Math.ceil(usernameButton.implicitWidth)
                    Layout.preferredHeight: root.ctrlHeight
                    cornerRadius: root.ctrlRadius
                    horizontalPadding: Math.round(Scaler.s(8))
                    contentAlignment: Qt.AlignLeft
                    buttonIcon: String.fromCodePoint(0xF02A4)
                    iconFontSize: Math.round(Scaler.s(13))
                    textFontSize: Math.round(Scaler.s(11))
                    accentColor: ThemeBackend.surface1
                    bgOpacity: ThemeBackend.elementOpacity
                    textColor: ThemeBackend.text
                    buttonText: githubData.username !== "" ? githubData.username : I18n.t("widgets.github.set_user")

                    onClicked: root.beginEditUser()
                }

                Item {
                    visible: !root.isEditingUser
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 0
                }

                ClickButton {
                    id: statsButton
                    visible: !root.isEditingUser
                    enabled: !root.isEditingUser && !root.previewMode
                    Layout.minimumWidth: 0
                    Layout.maximumWidth: Math.max(Math.round(Scaler.s(60)), Math.round(headerRow.width - root.ctrlHeight - Scaler.s(66)))
                    Layout.preferredWidth: Math.min(Math.ceil(statsButton.implicitWidth), statsButton.Layout.maximumWidth)
                    Layout.preferredHeight: root.ctrlHeight
                    cornerRadius: root.ctrlRadius
                    horizontalPadding: Math.round(Scaler.s(8))
                    textFontSize: Math.round(Scaler.s(10))
                    accentColor: ThemeBackend.surface1
                    bgOpacity: ThemeBackend.elementOpacity
                    textColor: githubData.hasError ? ThemeBackend.red : (githubData.loading ? ThemeBackend.subtext0 : ThemeBackend.text)
                    buttonText: {
                        if (githubData.loading) return "...";
                        if (githubData.hasError) return I18n.t("widgets.github.error");
                        if (githubData.username === "") return "0 " + I18n.t("widgets.github.commits");
                        return githubData.totalContributions + " " + (githubData.totalContributions === 1 ? I18n.t("widgets.github.commit") : I18n.t("widgets.github.commits"));
                    }

                    onClicked: {
                        if (githubData.username !== "") {
                            AppMatcher.execDetached(["xdg-open", "https://github.com/" + githubData.username]);
                        }
                    }
                }

                Item {
                    visible: !root.isEditingUser
                    Layout.minimumWidth: root.ctrlHeight
                    Layout.maximumWidth: root.ctrlHeight
                    Layout.preferredWidth: root.ctrlHeight
                    Layout.preferredHeight: root.ctrlHeight

                    Loader {
                        active: Festive.decorations
                        anchors.fill: parent
                        z: -1
                        sourceComponent: WidgetControlGlow {
                            glowColor: Festive.red
                            activeGlow: githubData.loading
                            running: root.christmasRunning
                        }
                    }

                    IconButton {
                        anchors.fill: parent
                        enabled: !root.previewMode
                        size: root.ctrlHeight
                        cornerRadius: root.ctrlRadius
                        buttonIcon: "󰑓"
                        iconFontSize: Math.round(Scaler.s(14))
                        accentColor: Festive.decorations ? Qt.tint(ThemeBackend.surface1, Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.28)) : ThemeBackend.surface1
                        bgOpacity: ThemeBackend.elementOpacity
                        textColor: Festive.decorations ? Festive.gold : ThemeBackend.subtext0

                        onClicked: {
                            if (githubData.username !== "") {
                                githubData.fetchContributions(githubData.username, githubData.selectedYear);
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
                            seed: 547
                            running: root.christmasRunning
                            accentColor: Festive.red
                        }
                    }
                }

                Input {
                    id: usernameInput
                    visible: root.isEditingUser
                    enabled: root.isEditingUser
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.ctrlHeight
                    fontPixelSize: Math.round(Scaler.s(11))
                    horizontalPadding: Math.round(Scaler.s(8))
                    cornerRadius: root.ctrlRadius
                    baseColor: ThemeBackend.surface1
                    bgOpacity: ThemeBackend.elementOpacity
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    accentColor: root.accentColor
                    leadingIcon: ""
                    showClearButton: false
                    placeholderText: I18n.t("widgets.types.user")
                    isBusy: githubData.loading && !root.isEditingUser
                    hasError: false

                    Keys.onEscapePressed: {
                        usernameInput.text = githubData.username;
                        root.isEditingUser = false;
                    }

                    onAccepted: function(finalText) {
                        root.commitEditUser(finalText);
                    }
                }

                IconButton {
                    visible: root.isEditingUser
                    enabled: root.isEditingUser
                    Layout.minimumWidth: root.ctrlHeight
                    Layout.maximumWidth: root.ctrlHeight
                    Layout.preferredWidth: root.ctrlHeight
                    Layout.preferredHeight: root.ctrlHeight
                    size: root.ctrlHeight
                    cornerRadius: root.ctrlRadius
                    buttonIcon: "󰄬"
                    iconFontSize: Math.round(Scaler.s(14))
                    accentColor: root.accentColor
                    bgOpacity: ThemeBackend.elementOpacity
                    textColor: ThemeBackend.surface0

                    onClicked: root.commitEditUser(usernameInput.text)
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
                    contentWidth: Math.max(width, weeksRow.width)
                    contentHeight: parent.height
                    boundsBehavior: Flickable.StopAtBounds
                    flickableDirection: Flickable.HorizontalFlick
                    interactive: !root.previewMode
                    clip: true
                    visible: root.visibleWeeks.length > 0

                    WheelHandler {
                        target: null
                        enabled: !root.previewMode
                        onWheel: function(event) {
                            let delta = (event.pixelDelta.x !== 0 || event.pixelDelta.y !== 0)
                                ? (event.pixelDelta.x !== 0 ? event.pixelDelta.x : event.pixelDelta.y)
                                : (event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y);
                            let maxX = Math.max(0, heatmapFlickable.contentWidth - heatmapFlickable.width);
                            heatmapFlickable.contentX = Math.max(0, Math.min(maxX, heatmapFlickable.contentX - delta));
                            event.accepted = true;
                        }
                    }

                    Row {
                        id: weeksRow
                        x: weeksRow.width < heatmapFlickable.width ? Math.round((heatmapFlickable.width - weeksRow.width) / 2) : 0
                        spacing: 0
                        height: parent.height

                        onWidthChanged: Qt.callLater(root.scrollToLatest)

                        Repeater {
                            model: root.visibleWeeks

                            delegate: Row {
                                id: weekRow
                                required property var modelData
                                required property int index
                                spacing: 0
                                height: parent.height
                                readonly property var weekData: modelData

                                Item {
                                    width: (weekRow.weekData.isNewMonth && weekRow.index > 0) ? root.monthGap : 0
                                    height: 1
                                }

                                Column {
                                    spacing: root.spacing
                                    width: root.cellSize
                                    anchors.verticalCenter: parent.verticalCenter

                                    Repeater {
                                        model: weekRow.weekData.days

                                        delegate: Rectangle {
                                            id: cellBox
                                            required property var modelData
                                            readonly property var dayObj: modelData

                                            width: root.cellSize
                                            height: root.cellSize
                                            radius: Math.max(2, Math.min(Math.round(Scaler.s(4)), Math.round(root.cellSize * 0.22)))
                                            color: cellBox.dayObj === null ? "transparent" : githubData.getColorForLevel(cellBox.dayObj.level)
                                            border.width: (Festive.decorations && cellBox.dayObj && cellBox.dayObj.level >= 4) ? Math.max(1, Math.round(Scaler.s(1))) : 0
                                            border.color: Festive.decorations ? Qt.alpha(Festive.gold, 0.85) : "transparent"
                                        }
                                    }
                                }

                                Item {
                                    width: weekRow.index < root.visibleWeeks.length - 1 ? root.spacing : 0
                                    height: 1
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: Math.round(Scaler.s(8))
                    anchors.rightMargin: Math.round(Scaler.s(8))
                    spacing: Math.round(Scaler.s(4))
                    visible: githubData.weeks.length === 0

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: Math.round(Scaler.s(22))
                        color: githubData.hasError ? ThemeBackend.red : ThemeBackend.subtext0
                        text: githubData.hasError ? "󰅚" : (githubData.loading ? "󰑓" : "󰊤")
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Math.round(Scaler.s(10))
                        font.weight: Font.Medium
                        color: githubData.hasError ? ThemeBackend.red : ThemeBackend.subtext0
                        text: {
                            if (githubData.loading) return I18n.t("widgets.github.fetching");
                            if (githubData.hasError) return I18n.t("widgets.github.fetch_error", { user: githubData.username }).replace("{user}", githubData.username);
                            if (githubData.username === "") return I18n.t("widgets.github.enter_username");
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
