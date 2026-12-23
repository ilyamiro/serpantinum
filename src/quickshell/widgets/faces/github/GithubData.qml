import QtQuick
import Quickshell
import Quickshell.Io
import "../../../reusables"
import "../../../"

Item {
    id: dataRoot
    visible: false
    width: 0
    height: 0

    property bool previewMode: false
    property bool _destroyed: false
    property var _activeXhr: null
    property real _fetchedAt: 0
    property real _lastAttempt: 0
    property string _defaultDate: ""

    Component.onDestruction: {
        _destroyed = true;
        abortActive();
    }

    function abortActive() {
        let xhr = dataRoot._activeXhr;
        dataRoot._activeXhr = null;
        if (xhr) xhr.abort();
    }

    SubscriptionGate {
        target: Compositor
        wanted: !dataRoot.previewMode
    }

    Connections {
        target: dataRoot.previewMode ? null : Compositor
        function onWorkspacesRevisionChanged() {
            if (dataRoot.isDesktopShown()) dataRoot.refreshIfStale();
        }
    }

    function isDesktopShown() {
        let win = dataRoot.QsWindow.window;
        if (!win || !win.visible || !win.screen) return false;
        let output = win.screen.name;
        return !Compositor.isWorkspaceOccupied(output, Compositor.activeWorkspaceIndexFor(output));
    }

    function isStale() {
        if (dataRoot.hasError) return true;
        if (dataRoot.selectedYear < dataRoot.currentYear) {
            return dataRoot._fetchedAt < new Date(dataRoot.selectedYear + 1, 0, 1).getTime();
        }
        return Date.now() - dataRoot._fetchedAt >= 3600000;
    }

    function syncCurrentYear() {
        let year = new Date().getFullYear();
        if (year === dataRoot.currentYear) return;
        let followsCurrent = dataRoot.selectedYear === dataRoot.currentYear;
        dataRoot.maxYear = Math.max(dataRoot.maxYear, year);
        dataRoot.currentYear = year;
        if (followsCurrent) dataRoot.selectedYear = year;
    }

    function refreshIfStale() {
        if (dataRoot.previewMode || dataRoot.username === "" || dataRoot._activeXhr) return;
        if (Date.now() - dataRoot._lastAttempt < 60000) return;
        dataRoot.syncCurrentYear();
        if (!dataRoot.isStale()) return;
        dataRoot.requestContributions(dataRoot.username, dataRoot.selectedYear, !dataRoot.hasError && dataRoot.weeks.length > 0, false);
    }

    property string username: ""
    property var rawContributionsList: []
    property var weeks: []
    property int totalContributions: 0
    property bool loading: false
    property bool hasError: false

    property var selectedDay: null

    property int currentYear: new Date().getFullYear()
    property int selectedYear: new Date().getFullYear()
    property int minYear: 2008
    property int maxYear: new Date().getFullYear()

    signal contributionsProcessed()

    function formatDate(dateStr) {
        if (!dateStr) return "";
        let parts = dateStr.split("-");
        if (parts.length !== 3) return dateStr;
        let monthKeys = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"];
        let m = parseInt(parts[1]) - 1;
        let d = parseInt(parts[2]);
        let monthStr = (m >= 0 && m < 12) ? I18n.t("weather.months." + monthKeys[m]) : parts[1];
        return monthStr + " " + d;
    }

    function getColorForLevel(lvl) {
        let accent = Festive.decorations
            ? Festive.green
            : (ThemeBackend.green ? ThemeBackend.green : Qt.color("#a6e3a1"));
        let baseSurface = ThemeBackend.surface1 ? ThemeBackend.surface1 : Qt.color("#313244");
        if (lvl <= 0) return Qt.alpha(baseSurface, ThemeBackend.elementOpacity);
        if (lvl === 1) return Qt.rgba(accent.r, accent.g, accent.b, 0.35);
        if (lvl === 2) return Qt.rgba(accent.r, accent.g, accent.b, 0.58);
        if (lvl === 3) return Qt.rgba(accent.r, accent.g, accent.b, 0.80);
        return accent;
    }

    function selectDefaultDate() {
        dataRoot.selectLatestDay();
        dataRoot._defaultDate = dataRoot.selectedDay ? dataRoot.selectedDay.date : "";
    }

    function selectLatestDay() {
        if (!dataRoot.rawContributionsList || dataRoot.rawContributionsList.length === 0) {
            dataRoot.selectedDay = null;
            return;
        }

        let now = new Date();
        let yyyy = now.getFullYear();
        let mm = String(now.getMonth() + 1).padStart(2, "0");
        let dd = String(now.getDate()).padStart(2, "0");
        let todayStr = yyyy + "-" + mm + "-" + dd;

        for (let i = dataRoot.rawContributionsList.length - 1; i >= 0; i--) {
            if (dataRoot.rawContributionsList[i].date === todayStr) {
                dataRoot.selectedDay = dataRoot.rawContributionsList[i];
                return;
            }
        }
        dataRoot.selectedDay = dataRoot.rawContributionsList[dataRoot.rawContributionsList.length - 1];
    }

    function processContributions(list, totalCount) {
        if (!list || list.length === 0) {
            dataRoot.rawContributionsList = [];
            dataRoot.weeks = [];
            dataRoot.totalContributions = 0;
            dataRoot.selectedDay = null;
            dataRoot.loading = false;
            return;
        }

        list.sort(function(a, b) {
            return a.date.localeCompare(b.date);
        });

        dataRoot.rawContributionsList = list;

        let weeksArr = [];
        let curWeek = [];
        let prevMonth = -1;

        let firstDateParts = list[0].date.split("-");
        let firstDate = new Date(parseInt(firstDateParts[0]), parseInt(firstDateParts[1]) - 1, parseInt(firstDateParts[2]));
        let firstDayOfWeek = (firstDate.getDay() + 6) % 7;

        for (let p = 0; p < firstDayOfWeek; p++) {
            curWeek.push(null);
        }

        let calculatedTotal = 0;
        for (let i = 0; i < list.length; i++) {
            let item = list[i];
            calculatedTotal += (item.count || 0);
            curWeek.push(item);
            if (curWeek.length === 7) {
                let primaryMonth = -1;
                for (let d = 0; d < 7; d++) {
                    if (curWeek[d] && curWeek[d].date) {
                        let m = parseInt(curWeek[d].date.split("-")[1]) - 1;
                        if (primaryMonth === -1 || d >= 3) {
                            primaryMonth = m;
                        }
                    }
                }
                let isMonthStart = (prevMonth !== -1 && primaryMonth !== -1 && primaryMonth !== prevMonth);
                if (primaryMonth !== -1) prevMonth = primaryMonth;

                weeksArr.push({ days: curWeek, isNewMonth: isMonthStart });
                curWeek = [];
            }
        }

        if (curWeek.length > 0) {
            while (curWeek.length < 7) {
                curWeek.push(null);
            }
            let primaryMonth = -1;
            for (let d = 0; d < 7; d++) {
                if (curWeek[d] && curWeek[d].date) {
                    let m = parseInt(curWeek[d].date.split("-")[1]) - 1;
                    if (primaryMonth === -1 || d >= 3) {
                        primaryMonth = m;
                    }
                }
            }
            let isMonthStart = (prevMonth !== -1 && primaryMonth !== -1 && primaryMonth !== prevMonth);
            weeksArr.push({ days: curWeek, isNewMonth: isMonthStart });
        }

        dataRoot.weeks = weeksArr;
        dataRoot.totalContributions = (totalCount !== undefined && totalCount !== null) ? totalCount : calculatedTotal;
        dataRoot.hasError = false;
        dataRoot.loading = false;
        dataRoot.selectDefaultDate();
        dataRoot.contributionsProcessed();
    }

    function applyFetched(user, year, list, total, fetchedAt, quiet) {
        dataRoot._fetchedAt = fetchedAt;
        let unchanged = quiet && total === dataRoot.totalContributions
            && JSON.stringify(list) === JSON.stringify(dataRoot.rawContributionsList);
        if (!unchanged) {
            let picked = quiet && dataRoot.selectedDay && dataRoot.selectedDay.date !== dataRoot._defaultDate ? dataRoot.selectedDay.date : "";
            dataRoot.processContributions(list, total);
            let day = picked !== "" ? list.find(d => d.date === picked) : null;
            if (day) dataRoot.selectedDay = day;
        }
        dataRoot.saveCachedData(user, year, list, total, fetchedAt);
    }

    function clearData() {
        dataRoot.rawContributionsList = [];
        dataRoot.weeks = [];
        dataRoot.totalContributions = 0;
        dataRoot.selectedDay = null;
        dataRoot.hasError = false;
        dataRoot.loading = false;
    }

    function saveUsername(user) {
        userFile.setText(user);
    }

    function loadUser(user, forceFetch) {
        if (!user || user.trim() === "") {
            clearData();
            return;
        }
        let clean = user.trim();
        dataRoot.username = clean;
        dataRoot.selectedDay = null;
        if (forceFetch) {
            fetchContributions(clean, dataRoot.selectedYear);
            return;
        }
        readCacheForYear(clean, dataRoot.selectedYear);
    }

    function readCacheForYear(user, year) {
        cacheReadProcess.targetUser = user;
        cacheReadProcess.targetYear = year;
        let cacheFile = dataRoot.cacheFilePath(user, year);
        if (cacheReadProcess.path === cacheFile) cacheReadProcess.reload();
        else cacheReadProcess.path = cacheFile;
    }

    function saveCachedData(user, year, list, totalVal, fetchedAt) {
        try {
            let obj = {
                user: user,
                year: year,
                total: totalVal,
                fetchedAt: fetchedAt,
                contributions: list
            };
            cacheSaveProcess.path = dataRoot.cacheFilePath(user, year);
            cacheSaveProcess.setText(JSON.stringify(obj));
        } catch (e) { console.warn("GithubData: saving cache failed", e); }
    }

    function fetchContributions(user, year) {
        dataRoot.requestContributions(user, year, false, true);
    }

    function requestContributions(user, year, quiet, bypassCache) {
        if (!user || user.trim() === "" || dataRoot.previewMode || dataRoot._destroyed) {
            dataRoot.loading = false;
            return;
        }
        let cleanUser = user.trim();
        dataRoot.abortActive();
        dataRoot._lastAttempt = Date.now();
        dataRoot.loading = !quiet;
        dataRoot.hasError = false;

        let queryParam = (year === dataRoot.currentYear) ? "y=last" : ("y=" + year);
        let url = "https://github-contributions-api.jogruber.de/v4/" + encodeURIComponent(cleanUser) + "?" + queryParam;
        let xhr = new XMLHttpRequest();
        dataRoot._activeXhr = xhr;
        xhr.open("GET", url);
        if (bypassCache) xhr.setRequestHeader("Cache-Control", "no-cache");
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE || dataRoot._activeXhr !== xhr) return;
            dataRoot._activeXhr = null;
            if (dataRoot._destroyed || cleanUser !== dataRoot.username || year !== dataRoot.selectedYear) return;
            if (xhr.status === 200) {
                try {
                    let resp = JSON.parse(xhr.responseText);
                    if (resp && resp.years && resp.years.length > 0) {
                        let numericYears = resp.years.map(function(item) {
                            return typeof item === "object" ? parseInt(item.year) : parseInt(item);
                        }).filter(function(y) { return !isNaN(y); });
                        if (numericYears.length > 0) {
                            dataRoot.minYear = Math.min(...numericYears);
                            dataRoot.maxYear = Math.max(...numericYears);
                        }
                    }

                    if (resp && resp.contributions && resp.contributions.length > 0) {
                        let tot = null;
                        if (resp.total) {
                            if (year === dataRoot.currentYear && resp.total.lastYear !== undefined) {
                                tot = resp.total.lastYear;
                            } else if (resp.total[year.toString()] !== undefined) {
                                tot = resp.total[year.toString()];
                            } else if (resp.total[year] !== undefined) {
                                tot = resp.total[year];
                            }
                        }
                        let age = parseInt(xhr.getResponseHeader("age")) || 0;
                        dataRoot.applyFetched(cleanUser, year, resp.contributions, tot, Date.now() - age * 1000, quiet);
                        return;
                    }
                } catch (e) { console.warn("GithubData: parsing API response failed", e); }
            }
            if (!quiet) fetchGithubHtml(cleanUser, year);
        };
        xhr.send();
    }

    function fetchGithubHtml(cleanUser, year) {
        if (dataRoot.previewMode || dataRoot._destroyed) {
            dataRoot.loading = false;
            return;
        }
        let fromDate = year + "-01-01";
        let toDate = year + "-12-31";
        let url = "https://github.com/users/" + encodeURIComponent(cleanUser) + "/contributions?from=" + fromDate + "&to=" + toDate;
        let xhr = new XMLHttpRequest();
        dataRoot._activeXhr = xhr;
        xhr.open("GET", url);
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE || dataRoot._activeXhr !== xhr) return;
            dataRoot._activeXhr = null;
            if (dataRoot._destroyed || cleanUser !== dataRoot.username || year !== dataRoot.selectedYear) return;
            if (xhr.status === 200) {
                try {
                    let html = xhr.responseText;
                    let yearRegex = /id="year-link-(\d{4})"/g;
                    let yMatch;
                    let parsedYears = [];
                    while ((yMatch = yearRegex.exec(html)) !== null) {
                        let yr = parseInt(yMatch[1]);
                        if (!isNaN(yr)) parsedYears.push(yr);
                    }
                    if (parsedYears.length > 0) {
                        dataRoot.minYear = Math.min(...parsedYears);
                        dataRoot.maxYear = Math.max(...parsedYears);
                    }

                    let dayRegex = /data-date="(\d{4}-\d{2}-\d{2})"[^>]*data-level="(\d+)"/g;
                    let match;
                    let list = [];
                    while ((match = dayRegex.exec(html)) !== null) {
                        let dateStr = match[1];
                        let lvl = parseInt(match[2]);
                        let cnt = lvl === 0 ? 0 : (lvl === 1 ? 1 : (lvl === 2 ? 3 : (lvl === 3 ? 6 : 10)));
                        list.push({ date: dateStr, level: lvl, count: cnt });
                    }

                    if (list.length === 0) {
                        let altRegex = /data-level="(\d+)"[^>]*data-date="(\d{4}-\d{2}-\d{2})"/g;
                        while ((match = altRegex.exec(html)) !== null) {
                            let lvl = parseInt(match[1]);
                            let dateStr = match[2];
                            let cnt = lvl === 0 ? 0 : (lvl === 1 ? 1 : (lvl === 2 ? 3 : (lvl === 3 ? 6 : 10)));
                            list.push({ date: dateStr, level: lvl, count: cnt });
                        }
                    }

                    if (list.length > 0) {
                        let totalVal = null;
                        let totMatch = html.match(/([0-9,]+)\s+contributions?\s+in/i);
                        if (totMatch) {
                            totalVal = parseInt(totMatch[1].replace(/,/g, ""));
                        }
                        dataRoot.applyFetched(cleanUser, year, list, totalVal, Date.now(), false);
                        return;
                    }
                } catch (e) { console.warn("GithubData: parsing contributions page failed", e); }
            }
            dataRoot.loading = false;
            dataRoot.hasError = true;
        };
        xhr.send();
    }

    FileView {
        id: userFile
        printErrors: false
        watchChanges: !dataRoot.previewMode
        property bool restored: false

        function restore(raw) {
            let u = raw.trim();
            if (!restored) {
                restored = true;
                if (u !== "") {
                    dataRoot.loadUser(u, false);
                } else if (SystemInfo.username !== "") {
                    dataRoot.loadUser(SystemInfo.username, false);
                }
                return;
            }
            if (u !== "" && u !== dataRoot.username) {
                dataRoot.loadUser(u, false);
            }
        }

        onFileChanged: reload()
        onLoaded: restore(text())
        onLoadFailed: restore("")
    }

    FileView {
        id: cacheReadProcess
        printErrors: false
        property string targetUser: ""
        property int targetYear: dataRoot.currentYear

        function handleRead(raw) {
            let content = raw.trim();
            let u = cacheReadProcess.targetUser;
            let yr = cacheReadProcess.targetYear;
            if (u !== dataRoot.username || yr !== dataRoot.selectedYear) return;

            if (content !== "") {
                try {
                    let parsed = JSON.parse(content);
                    if (parsed && parsed.contributions && parsed.contributions.length > 0) {
                        dataRoot.abortActive();
                        dataRoot._fetchedAt = parsed.fetchedAt || 0;
                        dataRoot.processContributions(parsed.contributions, parsed.total);
                        if (dataRoot.isStale()) dataRoot.requestContributions(u, yr, true, false);
                        return;
                    }
                } catch (e) { console.warn("GithubData: parsing cached data failed", e); }
            }
            dataRoot._fetchedAt = 0;
            dataRoot.requestContributions(u, yr, false, false);
        }

        onLoaded: handleRead(text())
        onLoadFailed: handleRead("")
    }

    FileView {
        id: cacheSaveProcess
        printErrors: false
        preload: false
    }

    function cacheDirPath() {
        return Caching.getCacheDir("github");
    }

    function cacheFilePath(user, year) {
        return dataRoot.cacheDirPath() + "/" + String(user).replace(/[^A-Za-z0-9_.-]/g, "_") + "_" + year + ".json";
    }

    Component.onCompleted: {
        userFile.path = dataRoot.cacheDirPath() + "/user.txt";
    }
}
