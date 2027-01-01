import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"
import "../../"
import "../../reusables"
import "../../reusables/guide"
import "../plugins"
import "OcrLanguages.js" as OcrLanguages

GuideTab {
    id: screenshotTabRoot

    readonly property string scriptPath: Caching.serpantinumDir + "/scripts/ocr_langs.sh"
    primaryFlickable: languageList

    ConfigSection {
        id: generalCfg
        section: "general"
        defaults: ({ "screenshotCaptureOnRelease": false })
    }

    ConfigSection {
        id: rootCfg
        section: ""
        defaults: ({ "screenshotDir": "", "screenshotSubfolder": "" })
    }

    readonly property bool captureOnRelease: Boolean(generalCfg.values.screenshotCaptureOnRelease)
    property var allLanguages: []
    property bool online: true
    property bool loaded: false
    property bool failed: false
    property real lastLoadMs: 0
    property string busyCode: ""
    property string busyAction: ""
    property string search: ""
    readonly property string defaultScreenshotDir: Caching.xdgPicturesDir + "/Screenshots"
    readonly property string currentScreenshotDir: {
        let dir = String(rootCfg.values.screenshotDir || "");
        return dir !== "" ? dir : defaultScreenshotDir;
    }
    property var availableScreenshotDirs: [defaultScreenshotDir]

    property bool _dirsScanned: false
    ListModel { id: languageModel }

    Timer {
        id: searchDebounce
        interval: 80
        repeat: false
        onTriggered: screenshotTabRoot.rebuildModel()
    }

    onSearchChanged: searchDebounce.restart()

    function rebuildModel() {
        let q = screenshotTabRoot.search.trim().toLowerCase();
        languageModel.clear();
        let items = screenshotTabRoot.allLanguages;
        let rows = [];
        for (let i = 0; i < items.length; i++) {
            let l = items[i];
            if (q === "" || l.name.toLowerCase().indexOf(q) !== -1 || l.code.indexOf(q) !== -1) {
                rows.push({ code: l.code, name: l.name, size: l.size, installed: l.installed });
            }
        }
        if (rows.length > 0) languageModel.append(rows);
    }

    function syncInstalled() {
        let byCode = {};
        for (let i = 0; i < screenshotTabRoot.allLanguages.length; i++) {
            byCode[screenshotTabRoot.allLanguages[i].code] = screenshotTabRoot.allLanguages[i];
        }
        for (let j = 0; j < languageModel.count; j++) {
            let row = languageModel.get(j);
            let l = byCode[row.code];
            if (l && row.installed !== l.installed) languageModel.setProperty(j, "installed", l.installed);
        }
    }

    function applyList(list) {
        let sorted = list.map(l => ({
            code: l.code,
            size: l.size,
            installed: l.installed,
            name: OcrLanguages.name(l.code)
        }));
        sorted.sort((a, b) => a.name.localeCompare(b.name));
        let current = screenshotTabRoot.allLanguages;
        let same = sorted.length === current.length && sorted.every((l, i) => l.code === current[i].code);
        screenshotTabRoot.allLanguages = sorted;
        if (same) screenshotTabRoot.syncInstalled();
        else screenshotTabRoot.rebuildModel();
    }

    function markInstalled(code, value) {
        let items = screenshotTabRoot.allLanguages.slice();
        for (let i = 0; i < items.length; i++) {
            if (items[i].code === code || (value && items[i].code === "eng")) {
                items[i] = Object.assign({}, items[i], { installed: value });
            }
        }
        screenshotTabRoot.allLanguages = items;
        screenshotTabRoot.syncInstalled();
    }

    function listCurrentScreenshotDir() {
        let cur = screenshotTabRoot.currentScreenshotDir;
        if (cur && screenshotTabRoot.availableScreenshotDirs.indexOf(cur) === -1) {
            screenshotTabRoot.availableScreenshotDirs = [cur].concat(screenshotTabRoot.availableScreenshotDirs);
        }
    }

    onCurrentScreenshotDirChanged: listCurrentScreenshotDir()

    function updateScreenshotDir(value) {
        if (!Config.dataReady) return;
        rootCfg.set("screenshotDir", value);
    }

    function updateScreenshotSubfolder(value) {
        if (!Config.dataReady) return;
        rootCfg.set("screenshotSubfolder", value);
    }

    function scanScreenshotDirs() {
        screenshotDirScanner.running = false;
        screenshotDirScanner.running = true;
    }

    function updateCaptureOnRelease(value) {
        if (!Config.dataReady) return;
        generalCfg.set("screenshotCaptureOnRelease", value);
    }

    function loadLanguages() {
        if (listProc.running) return;
        listProc.running = true;
    }

    function runAction(action, code) {
        if (opProc.running) return;
        screenshotTabRoot.failed = false;
        screenshotTabRoot.busyCode = code;
        screenshotTabRoot.busyAction = action;
        opProc.command = ["bash", screenshotTabRoot.scriptPath, action, code];
        opProc.running = true;
    }

    function formatSize(bytes) {
        return (bytes / 1048576).toFixed(1) + " MB";
    }

    Process {
        id: screenshotDirScanner
        command: [
            "bash", "-c",
            "for d in \"$@\"; do [ -d \"$d\" ] && printf '%s\\n' \"$d\"; done",
            "_",
            Caching.xdgPicturesDir,
            Caching.xdgPicturesDir + "/Screenshots",
            Caching.home + "/Screenshots",
            Caching.xdgUserDir("DESKTOP", "Desktop"),
            Caching.xdgUserDir("DOCUMENTS", "Documents"),
            Caching.xdgUserDir("DOWNLOAD", "Downloads")
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = this.text.trim().split("\n").map(s => s.trim()).filter(s => s.length > 0);
                let cur = screenshotTabRoot.currentScreenshotDir;
                if (cur && lines.indexOf(cur) === -1) lines.unshift(cur);
                screenshotTabRoot.availableScreenshotDirs = lines;
                screenshotTabRoot._dirsScanned = true;
            }
        }
    }

    Process {
        id: listProc
        command: ["bash", screenshotTabRoot.scriptPath, "list"]
        stdout: SplitParser {
            onRead: function(line) {
                try {
                    let data = JSON.parse(line);
                    screenshotTabRoot.applyList(data.languages || []);
                    screenshotTabRoot.online = data.online === true;
                    if (data.pending !== true || data.online === true) screenshotTabRoot.loaded = true;
                } catch (e) {
                    screenshotTabRoot.online = false;
                }
            }
        }
        onExited: {
            screenshotTabRoot.loaded = true;
            screenshotTabRoot.lastLoadMs = Date.now();
        }
    }

    Process {
        id: opProc
        onExited: function(exitCode) {
            let code = screenshotTabRoot.busyCode;
            let action = screenshotTabRoot.busyAction;
            screenshotTabRoot.failed = exitCode !== 0;
            screenshotTabRoot.busyCode = "";
            screenshotTabRoot.busyAction = "";
            if (exitCode === 0) screenshotTabRoot.markInstalled(code, action === "install");
        }
    }

    onVisibleChanged: {
        if (visible) {
            listCurrentScreenshotDir();
            if (!_dirsScanned) scanScreenshotDirs();
            if (!screenshotTabRoot.loaded || Date.now() - screenshotTabRoot.lastLoadMs > 60000) loadLanguages();
        }
    }

    Component.onCompleted: {
        listCurrentScreenshotDir();
        if (isCurrent) {
            scanScreenshotDirs();
            loadLanguages();
        }
    }

    Flickable {
        id: page
        anchors.fill: parent
        contentWidth: width
        contentHeight: Math.max(height, pageColumn.implicitHeight + rootObj.s(16))
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        clip: interactive

        ColumnLayout {
            id: pageColumn
            x: (page.width - width) / 2
            y: rootObj.s(8)
            width: rootObj.pageWidth(page.width - rootObj.s(16), false)
            height: page.contentHeight - rootObj.s(16)
            spacing: rootObj.s(6)

            SettingsBlob {
                SettingsRow {
                    rootObj: screenshotTabRoot.rootObj
                    settingId: "screenshot_capture_on_release"
                    searchKeywords: "screenshot capture release mouse region shutter"
                    icon: "󰹑"
                    title: I18n.t("guide.general.screenshot_on_release.title", "Capture region on mouse release")
                    description: I18n.t("guide.general.screenshot_on_release.desc", "Take the screenshot as soon as you finish dragging, without clicking the shutter")

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: screenshotTabRoot.captureOnRelease
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(c) { screenshotTabRoot.updateCaptureOnRelease(c); }
                    }
                }
            }

            SettingsBlob {
                SettingsRow {
                    rootObj: screenshotTabRoot.rootObj
                    settingId: "screenshot_directory"
                    searchKeywords: "screenshot directory folder path save pictures location"
                    icon: "󰉋"
                    title: I18n.t("guide.screenshot.directory.title", "Screenshot directory")
                    description: I18n.t("guide.screenshot.directory.desc", "Folder where screenshots are saved")

                    IconButton {
                        Layout.preferredWidth: rootObj.s(32)
                        Layout.preferredHeight: rootObj.s(32)
                        Layout.alignment: Qt.AlignVCenter
                        cornerRadius: rootObj.s(6)
                        buttonIcon: "󰉋"
                        iconFontSize: rootObj.s(14)
                        accentColor: ThemeBackend.surface0
                        textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2
                        onClicked: {
                            if (screenshotTabRoot.currentScreenshotDir !== "") {
                                AppMatcher.execDetached(["bash", "-c", "mkdir -p \"$1\" && xdg-open \"$1\"", "_", screenshotTabRoot.currentScreenshotDir]);
                            }
                        }
                    }

                    PathDropdown {
                        Layout.preferredWidth: rootObj.s(260)
                        Layout.preferredHeight: rootObj.s(32)
                        Layout.alignment: Qt.AlignVCenter
                        options: screenshotTabRoot.availableScreenshotDirs
                        fuzzySearch: true
                        currentIndex: options.indexOf(screenshotTabRoot.currentScreenshotDir) >= 0 ? options.indexOf(screenshotTabRoot.currentScreenshotDir) : 0
                        placeholderText: I18n.t("guide.screenshot.directory.select_dir", "Select directory...")
                        fontFamily: ThemeBackend.fontFamily
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface0
                        hoverColor: ThemeBackend.surface1
                        dropdownColor: ThemeBackend.surface0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        textColor: ThemeBackend.text
                        activeTextColor: ThemeBackend.crust
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: rootObj.s(11)
                        onValueChanged: function(index, value) { screenshotTabRoot.updateScreenshotDir(value); }
                        onSelected: function(index, value) { screenshotTabRoot.updateScreenshotDir(value); }
                        onClicked: screenshotTabRoot.scanScreenshotDirs()
                    }
                }
            }

            SettingsBlob {
                SettingsRow {
                    rootObj: screenshotTabRoot.rootObj
                    settingId: "screenshot_subfolder"
                    searchKeywords: "screenshot subfolder date month year day organize pattern"
                    icon: "󰃭"
                    title: I18n.t("guide.screenshot.subfolder.title", "Dated subfolders")
                    description: I18n.t("guide.screenshot.subfolder.desc", "Date pattern such as %Y-%m or %Y/%m-%d. Leave empty to turn off")

                    Input {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(140)
                        implicitHeight: rootObj.s(32)
                        text: String(rootCfg.values.screenshotSubfolder || "")
                        placeholderText: "%Y-%m"
                        baseColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.text
                        subTextColor: ThemeBackend.subtext0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: rootObj.s(11)
                        onTextEdited: function(newText) { screenshotTabRoot.updateScreenshotSubfolder(newText); }
                        onAccepted: function(finalText) { screenshotTabRoot.updateScreenshotSubfolder(finalText); }
                    }
                }
            }

            PluginCards { page: "screenshot"; tab: screenshotTabRoot }

            SettingsBlob {
                SettingsRow {
                    rootObj: screenshotTabRoot.rootObj
                    settingId: "screenshot_ocr_languages"
                    searchKeywords: "ocr text recognition language tesseract download install"
                    icon: "󱄽"
                    title: I18n.t("guide.screenshot.ocr.title", "OCR languages")
                    description: I18n.t("guide.screenshot.ocr.desc", "Text recognition detects the language automatically from the ones you install")

                    Input {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(220)
                        implicitHeight: rootObj.s(32)
                        text: screenshotTabRoot.search
                        placeholderText: I18n.t("guide.screenshot.ocr.search", "Search languages...")
                        showClearButton: true
                        baseColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.text
                        subTextColor: ThemeBackend.subtext0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: rootObj.s(11)
                        onTextEdited: function(newText) { screenshotTabRoot.search = newText; }
                        onCleared: screenshotTabRoot.search = ""
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.margins: rootObj.s(12)
                    visible: !screenshotTabRoot.loaded || !screenshotTabRoot.online || screenshotTabRoot.failed
                    wrapMode: Text.WordWrap
                    color: (screenshotTabRoot.failed || (screenshotTabRoot.loaded && !screenshotTabRoot.online)) ? ThemeBackend.red : ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(11)
                    text: screenshotTabRoot.failed
                        ? I18n.t("guide.screenshot.ocr.failed", "Download failed. Check your connection.")
                        : (screenshotTabRoot.loaded
                            ? I18n.t("guide.screenshot.ocr.offline", "Can't reach the language list. Showing installed languages only.")
                            : I18n.t("guide.screenshot.ocr.loading", "Loading languages..."))
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: rootObj.s(200)
                radius: ThemeBackend.borderRadius
                color: Qt.alpha(ThemeBackend.surface0, 0.4)
                clip: true

                ListView {
                    id: languageList
                    anchors.fill: parent
                    anchors.margins: rootObj.s(6)
                    spacing: rootObj.s(4)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    cacheBuffer: rootObj.s(200)
                    model: languageModel

                    HoverHandler {
                        id: listHover
                    }

                    ScrollBar.vertical: StyledScrollBar {
                        policy: ScrollBar.AlwaysOff
                        rootObj: screenshotTabRoot.rootObj
                        hoveredActive: listHover.hovered
                    }

                    delegate: Rectangle {
                        id: languageRow
                        required property string code
                        required property string name
                        required property real size
                        required property bool installed

                        readonly property bool isBusy: screenshotTabRoot.busyCode === languageRow.code
                        readonly property bool isBase: languageRow.code === "eng" && languageRow.installed

                        width: languageList.width
                        height: rootObj.s(48)
                        radius: ThemeBackend.borderRadius
                        color: Qt.alpha(ThemeBackend.surface1, 0.35)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: rootObj.s(12)
                            anchors.rightMargin: rootObj.s(10)
                            spacing: rootObj.s(10)

                            Text {
                                text: languageRow.installed ? "󰄬" : "󰗊"
                                color: languageRow.installed ? ThemeBackend.green : ThemeBackend.subtext0
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: rootObj.s(16)
                                Layout.alignment: Qt.AlignVCenter
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 0

                                Text {
                                    Layout.fillWidth: true
                                    text: languageRow.name
                                    elide: Text.ElideRight
                                    color: ThemeBackend.text
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: rootObj.s(12)
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: languageRow.code + " · " + screenshotTabRoot.formatSize(languageRow.size)
                                    elide: Text.ElideRight
                                    color: ThemeBackend.subtext0
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: rootObj.s(10)
                                }
                            }

                            Text {
                                visible: languageRow.isBase
                                text: I18n.t("guide.screenshot.ocr.installed", "Installed")
                                color: ThemeBackend.subtext0
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: rootObj.s(11)
                                Layout.alignment: Qt.AlignVCenter
                            }

                            ClickButton {
                                visible: !languageRow.isBase
                                enabled: screenshotTabRoot.busyCode === ""
                                Layout.alignment: Qt.AlignVCenter
                                implicitHeight: rootObj.s(30)
                                implicitWidth: rootObj.s(120)
                                cornerRadius: ThemeBackend.borderRadius
                                textFontSize: rootObj.s(11)
                                iconFontSize: rootObj.s(13)
                                opacity: enabled || languageRow.isBusy ? 1.0 : 0.5
                                buttonIcon: languageRow.isBusy ? "󰦖" : (languageRow.installed ? "󰆴" : "󰇚")
                                buttonText: languageRow.isBusy
                                    ? (screenshotTabRoot.busyAction === "install" ? I18n.t("guide.screenshot.ocr.installing", "Installing...") : I18n.t("guide.screenshot.ocr.removing", "Removing..."))
                                    : (languageRow.installed ? I18n.t("guide.screenshot.ocr.remove", "Remove") : I18n.t("guide.screenshot.ocr.install", "Install"))
                                accentColor: languageRow.installed ? ThemeBackend.surface0 : ThemeBackend.mauve
                                textColor: languageRow.installed ? ThemeBackend.text : ThemeBackend.crust
                                onClicked: screenshotTabRoot.runAction(languageRow.installed ? "remove" : "install", languageRow.code)
                            }
                        }
                    }
                }
            }
        }
    }
}
