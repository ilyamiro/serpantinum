import QtQuick
import QtQuick.Window
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"
import "../reusables/buttons"
import "GuideSearch.js" as GuideSearch

Item {
    id: root
    visible: false
    focus: true

    readonly property bool isGuidePopup: true
    property int openModalCount: 0
    readonly property bool handlesEscape: searchActive || openModalCount > 0 || focusInContent()
    readonly property bool compact: width < s(780)

    signal requestLoad(int order)
    signal releaseTab(int order)
    signal dismissRequested()

    property int settledSlot: -1
    property var slotLoaded: ({})
    property var slotPruneQueue: []
    property var pendingReleaseSlots: []
    property bool crawlingSearch: false
    readonly property int currentSlot: tabLoadOrder(currentTab, hasSubTabs ? currentSubTab : -1)

    onCurrentSlotChanged: {
        if (visible) settleTab();
    }

    function queueRelease(order) {
        if (order < 0 || order === currentSlot) return;
        if (pendingReleaseSlots.indexOf(order) === -1) {
            pendingReleaseSlots.push(order);
        }
        tabReleaseTimer.restart();
    }

    function flushPendingReleases(forceCurrent) {
        tabReleaseTimer.stop();
        let list = pendingReleaseSlots;
        pendingReleaseSlots = [];
        for (let i = 0; i < list.length; i++) {
            if (forceCurrent || list[i] !== currentSlot) {
                releaseTab(list[i]);
            }
        }
    }

    function settleTab() {
        if (!visible) return;
        let previous = settledSlot;
        settledSlot = currentSlot;
        requestLoad(currentSlot);
        if (previous >= 0 && previous !== currentSlot) {
            queueRelease(previous);
        }
    }

    function setSlotLoaded(order, loaded) {
        slotLoaded[order] = loaded;
        if (loaded) {
            slotPruneQueue.push(order);
            searchPruneTimer.restart();
            return;
        }
        for (let k in searchIndexMap) {
            let item = searchIndexMap[k];
            if (item.tabIndex >= 0 && tabLoadOrder(item.tabIndex, item.subIndex) === order) {
                item.target = null;
                item.onSelected = null;
            }
        }
    }

    property int activationCounter: 0
    property var appPaths: Caching
    property int currentTab: 0
    property int currentSubTab: 0
    property int expandedTab: -1
    property int expandedSub: -1

    property real introBase: 0.0
    property real introSidebar: 0.0
    property real introContent: 0.0
    property real introTabs: 0.0

    property bool searchActive: false
    property string searchQuery: ""
    property int searchSelectedIndex: -1
    property string highlightedSettingId: ""
    property string highlightedSettingSection: ""
    property int highlightToken: 0
    property var pendingHighlightItem: null

    property var searchIndexMap: ({})
    property var searchIndex: []
    property int searchLoadCursor: 0
    property bool searchIndexReady: false
    property string searchCacheSaved: ""
    readonly property string searchCacheStamp: Updater.packageVersion + "|" + I18n.currentLang + "|v2"

    onSearchCacheStampChanged: {
        if (!searchIndexReady && searchCacheFile.loaded) loadSearchCache(searchCacheFile.text());
    }

    readonly property int totalTabSlots: {
        let n = 0;
        for (let i = 0; i < tabsModel.length; i++) {
            let st = tabsModel[i].subtabs;
            n += st && st.length > 0 ? st.length : 1;
        }
        return n;
    }

    function tabLoadOrder(tab, sub) {
        let n = 0;
        for (let i = 0; i < tab && i < tabsModel.length; i++) {
            let st = tabsModel[i].subtabs;
            n += st && st.length > 0 ? st.length : 1;
        }
        return n + Math.max(0, sub);
    }

    function preparedSearchEntry(item) {
        if (item._search === undefined) {
            item._search = GuideSearch.prepareEntry(
                resolveI18nText(item.title),
                resolveI18nText(item.desc),
                resolveI18nText(item.section),
                resolveTabTitle(item.tab),
                resolveSubtabTitle(item.tab, item.subtab),
                item.keywords,
                item.tab,
                item.subtab,
                item.id
            );
        }
        return item._search;
    }

    readonly property var preparedQuery: GuideSearch.prepareQuery(searchQuery)

    function highlightSearchText(text, isSelected) {
        if (isSelected) return GuideSearch.escapeHtml(text);
        return GuideSearch.highlightMatch(text, preparedQuery.highlightTokens, ThemeBackend.mauve);
    }

    function searchItemTitle(item) {
        let title = resolveI18nText(item.title);
        return item.section ? resolveI18nText(item.section) + " › " + title : title;
    }

    function clearSearchHaystacks() {
        for (let k in searchIndexMap) {
            delete searchIndexMap[k]._search;
        }
    }

    function resolveI18nText(text) {
        if (!text) return "";
        let s = String(text).trim();
        if (s === "") return "";
        if (s.indexOf(".") === -1 || s.indexOf(" ") !== -1) return s;
        let res = I18n.t(s);
        return res ? res : s;
    }

    function cleanTabKey(key) {
        return String(key || "").trim().toLowerCase().replace(/^guide\.tabs\./, "");
    }

    function matchesTabKey(model, clean) {
        return !!model && ((!!model.key && model.key.toLowerCase() === clean) ||
            (!!model.id && model.id.toLowerCase() === clean) ||
            (!!model.name && model.name.toLowerCase() === clean));
    }

    function findTabIndex(clean) {
        return tabsModel.findIndex(t => matchesTabKey(t, clean));
    }

    function leafIndex(tabModel, idx) {
        let st = tabModel && tabModel.subtabs ? tabModel.subtabs[idx] : null;
        return st && st.isGroup ? st.firstLeaf : idx;
    }

    function findSubIndex(tabModel, clean) {
        return tabModel && tabModel.subtabs ? leafIndex(tabModel, tabModel.subtabs.findIndex(st => matchesTabKey(st, clean))) : -1;
    }

    function selectSub(idx) {
        currentSubTab = idx;
        let st = currentTabModel && currentTabModel.subtabs ? currentTabModel.subtabs[idx] : null;
        expandedSub = st && st.groupIndex >= 0 ? st.groupIndex : -1;
    }

    function stepSub(tabModel, from, dir) {
        let st = tabModel.subtabs;
        let i = from;
        let cur = st[from];
        if (cur && cur.groupIndex >= 0 && expandedSub !== cur.groupIndex) {
            i = dir > 0 ? cur.groupIndex + st[cur.groupIndex].childCount : cur.groupIndex;
        }
        i += dir;
        while (i >= 0 && i < st.length) {
            if (!st[i].isGroup) return i;
            i += dir;
        }
        return -1;
    }

    function tabTitle(model) {
        return I18n.t("guide.tabs." + (model.key || model.id).toLowerCase());
    }

    function subTitle(tabModel, idx) {
        let st = tabModel.subtabs[idx];
        if (st.groupIndex >= 0) return tabTitle(tabModel.subtabs[st.groupIndex]) + " › " + tabTitle(st);
        return tabTitle(st);
    }

    function resolveTabTitle(tabKey) {
        if (!tabKey) return "";
        let i = findTabIndex(cleanTabKey(tabKey));
        return i >= 0 ? tabTitle(tabsModel[i]) : resolveI18nText(tabKey);
    }

    function resolveSubtabTitle(tabKey, subtabKey) {
        if (!subtabKey) return "";
        let cleanTab = cleanTabKey(tabKey);
        let cleanSub = cleanTabKey(subtabKey);
        for (let i = 0; i < tabsModel.length; i++) {
            let t = tabsModel[i];
            if (cleanTab !== "" && !matchesTabKey(t, cleanTab)) continue;
            let sIdx = findSubIndex(t, cleanSub);
            if (sIdx >= 0) return subTitle(t, sIdx);
        }
        return resolveI18nText(subtabKey);
    }

    function resolveIndices(tabKey, subKey) {
        if (!tabKey) return { tabIndex: -1, subIndex: -1 };
        let clean = cleanTabKey(tabKey);
        for (let i = 0; i < tabsModel.length; i++) {
            let t = tabsModel[i];
            if (matchesTabKey(t, clean)) {
                let sIdx = -1;
                if (subKey !== undefined && subKey !== null && subKey !== "") {
                    let sNum = parseInt(subKey);
                    if (!isNaN(sNum) && t.subtabs && sNum >= 0 && sNum < t.subtabs.length) sIdx = leafIndex(t, sNum);
                    else sIdx = findSubIndex(t, cleanTabKey(subKey));
                }
                return { tabIndex: i, subIndex: sIdx };
            }
            let sIdx = findSubIndex(t, clean);
            if (sIdx !== -1) return { tabIndex: i, subIndex: sIdx };
        }
        return { tabIndex: -1, subIndex: -1 };
    }

    function canonicalLocation(tab, subtab) {
        let loc = { tab: cleanTabKey(tab), subtab: cleanTabKey(subtab), tabIndex: -1, subIndex: -1 };
        let r = resolveIndices(tab, subtab);
        if (r.tabIndex < 0) return loc;
        let t = tabsModel[r.tabIndex];
        loc.tab = cleanTabKey(t.key || t.id);
        loc.tabIndex = r.tabIndex;
        if (r.subIndex >= 0 && t.subtabs && r.subIndex < t.subtabs.length) {
            let st = t.subtabs[r.subIndex];
            loc.subtab = cleanTabKey(st.key || st.id);
            loc.subIndex = r.subIndex;
        }
        return loc;
    }

    function resolveTargetLocation(target) {
        let tabIdx = -1;
        let subIdx = -1;
        if (!target) return { tabIndex: tabIdx, subIndex: subIdx };
        try {
            let p = target.parent;
            while (p) {
                if (subIdx === -1 && p.subTabIndex !== undefined && p.subTabIndex !== null && p.subTabIndex >= 0) {
                    subIdx = p.subTabIndex;
                }
                if (tabIdx === -1 && p.tabIndex !== undefined && p.tabIndex !== null && p.tabIndex >= 0) {
                    tabIdx = p.tabIndex;
                }
                p = p.parent;
            }
        } catch(e) {
            return { tabIndex: -1, subIndex: -1 };
        }
        if (tabIdx >= tabsModel.length) tabIdx = -1;
        return { tabIndex: tabIdx, subIndex: subIdx };
    }

    function normalizeSearchEntry(entry) {
        if (!entry) return null;
        let id = String(entry.id || entry.settingId || entry.title || "").trim();
        if (!id) return null;
        let loc = canonicalLocation(String(entry.tab || entry.searchTab || "").trim(),
                                    String(entry.subtab || entry.searchSubTab || "").trim());
        return {
            key: loc.tab + "|" + loc.subtab + "|" + id.toLowerCase(),
            id: id,
            title: String(entry.title || "").trim(),
            desc: String(entry.desc || "").trim(),
            section: String(entry.section || "").trim(),
            tab: loc.tab,
            subtab: loc.subtab,
            tabIndex: loc.tabIndex,
            subIndex: loc.subIndex,
            icon: String(entry.icon || "󰒓").trim(),
            keywords: entry.keywords || entry.searchKeywords || "",
            target: entry.target || null,
            onSelected: entry.onSelected || null
        };
    }

    function registerSearchItem(entry) {
        let item = normalizeSearchEntry(entry);
        if (!item) return;
        let prev = searchIndexMap[item.key];
        if (prev && prev.id === item.id && prev.title === item.title && prev.desc === item.desc
                && prev.section === item.section && prev.icon === item.icon && prev.keywords === item.keywords
                && prev.target === item.target && prev.tabIndex === item.tabIndex && prev.subIndex === item.subIndex) {
            return;
        }
        searchIndexMap[item.key] = item;
        scheduleSearchRebuild();
    }

    function detachSearchTarget(key, target) {
        if (!key) return;
        let item = searchIndexMap[key];
        if (!item) return;
        if (!target || item.target === target) {
            item.target = null;
            item.onSelected = null;
        }
    }

    function unregisterSearchItem(idOrKey) {
        if (!idOrKey) return;
        let key = String(idOrKey).trim();
        let parts = key.split("|");
        if (!searchIndexMap[key] && parts.length === 3) {
            let loc = canonicalLocation(parts[0], parts[1]);
            key = loc.tab + "|" + loc.subtab + "|" + parts[2].trim().toLowerCase();
        }
        if (!searchIndexMap[key]) {
            let lower = String(idOrKey).trim().toLowerCase();
            key = Object.keys(searchIndexMap).find(k => searchIndexMap[k].id.toLowerCase() === lower);
        }
        if (key && searchIndexMap[key]) {
            let item = searchIndexMap[key];
            if (item.tabIndex >= 0 && !slotLoaded[tabLoadOrder(item.tabIndex, item.subIndex)]) return;
            delete searchIndexMap[key];
            scheduleSearchRebuild();
        }
    }

    function scheduleSearchRebuild() {
        if (searchIndexReady || searchActive) searchRebuildTimer.restart();
    }

    function rebuildSearchIndex() {
        let list = [];
        for (let k in searchIndexMap) {
            list.push(searchIndexMap[k]);
        }
        searchIndex = list;
        if (searchIndexReady) searchSaveTimer.restart();
    }

    function pruneSearchSlots() {
        let orders = slotPruneQueue.filter(function(o) {
            if (!slotLoaded[o]) return false;
            let tabItem = contentArea ? contentArea.slotItemAtOrder(o) : null;
            if (tabItem && typeof tabItem.crawlStep === "function") return false;
            return true;
        });
        slotPruneQueue = [];
        if (orders.length === 0) return;
        let changed = false;
        for (let k in searchIndexMap) {
            let item = searchIndexMap[k];
            if (item.target || item.tabIndex < 0) continue;
            if (orders.indexOf(tabLoadOrder(item.tabIndex, item.subIndex)) === -1) continue;
            delete searchIndexMap[k];
            changed = true;
        }
        if (changed) scheduleSearchRebuild();
    }

    function loadSearchCache(raw) {
        let data = null;
        try { if (raw && String(raw).trim() !== "") data = JSON.parse(raw); } catch (e) { console.warn("GuidePopup: parsing search cache failed", e); }
        if (!data || data.stamp !== searchCacheStamp || !Array.isArray(data.items)) return;
        for (let i = 0; i < data.items.length; i++) {
            let item = normalizeSearchEntry(data.items[i]);
            if (item && !searchIndexMap[item.key]) searchIndexMap[item.key] = item;
        }
        searchCacheSaved = raw.trim();
        searchLoadTimer.stop();
        searchIndexReady = true;
        rebuildSearchIndex();
    }

    function saveSearchCache() {
        let items = [];
        for (let k in searchIndexMap) {
            let e = searchIndexMap[k];
            items.push({ id: e.id, title: e.title, desc: e.desc, section: e.section, tab: e.tab, subtab: e.subtab, icon: e.icon, keywords: e.keywords });
        }
        items.sort((a, b) => (a.tab + "|" + a.subtab + "|" + a.id) < (b.tab + "|" + b.subtab + "|" + b.id) ? -1 : 1);
        let raw = JSON.stringify({ stamp: searchCacheStamp, items: items });
        if (raw === searchCacheSaved) return;
        searchCacheSaved = raw;
        searchCacheFile.setText(raw + "\n");
    }

    function resetSearchIndex() {
        searchLoadTimer.stop();
        searchSaveTimer.stop();
        crawlingSearch = false;
        for (let k in searchIndexMap) {
            if (!searchIndexMap[k].target) delete searchIndexMap[k];
        }
        searchLoadCursor = 0;
        searchIndexReady = false;
        rebuildSearchIndex();
        if (visible && searchActive) crawlSearchStep();
    }

    function crawlSearchStep() {
        if (searchLoadCursor > 0) {
            let prevOrder = searchLoadCursor - 1;
            let prevItem = contentArea ? contentArea.slotItemAtOrder(prevOrder) : null;
            if (prevItem && typeof prevItem.crawlStep === "function" && prevItem.crawlStep()) {
                searchLoadTimer.restart();
                return;
            }
            releaseTab(prevOrder);
        }
        if (searchLoadCursor >= totalTabSlots) {
            crawlingSearch = false;
            searchIndexReady = true;
            rebuildSearchIndex();
            Qt.callLater(gc);
            return;
        }
        crawlingSearch = true;
        requestLoad(searchLoadCursor++);
        searchLoadTimer.restart();
    }

    readonly property var filteredSearchResults: {
        let pq = preparedQuery;
        if (pq.tokens.length === 0) return [];
        let hits = [];
        for (let i = 0; i < searchIndex.length; i++) {
            let item = searchIndex[i];
            let score = GuideSearch.scoreEntry(preparedSearchEntry(item), pq.norm, pq.tokens, pq.norm, pq.compact);
            if (score < 0) continue;
            hits.push({ item: item, score: score });
        }
        hits.sort((a, b) => b.score - a.score);
        if (hits.length > 60) hits = hits.slice(0, 60);
        return hits;
    }

    function sortScoredItems(hits) {
        return hits
            .slice()
            .sort((a, b) => b.score - a.score)
            .map(h => h.item);
    }

    readonly property var groupedSearchResults: {
        let results = filteredSearchResults;
        if (results.length === 0) return [];

        let tabGroupsMap = {};

        for (let i = 0; i < results.length; i++) {
            let hit = results[i];
            let item = hit.item;
            let tIdx = item.tabIndex >= 0 ? item.tabIndex : 9999;
            let tModel = item.tabIndex >= 0 ? tabsModel[item.tabIndex] : null;

            if (!tabGroupsMap[tIdx]) {
                tabGroupsMap[tIdx] = {
                    tabKey: tModel ? (tModel.key || tModel.id) : item.tab,
                    tabIndex: tIdx,
                    title: tModel ? tabTitle(tModel) : I18n.t("guide.tabs.general"),
                    icon: tModel ? (tModel.icon || "󰒓") : "󰒓",
                    bestScore: hit.score,
                    directHits: [],
                    subgroupsMap: {}
                };
            }

            let tg = tabGroupsMap[tIdx];
            if (hit.score > tg.bestScore) tg.bestScore = hit.score;
            let sIdx = item.subIndex;
            if (tModel && sIdx >= 0) {
                let stModel = tModel.subtabs[sIdx];
                if (!tg.subgroupsMap[sIdx]) {
                    tg.subgroupsMap[sIdx] = {
                        subKey: stModel.key || stModel.id,
                        subIndex: sIdx,
                        title: subTitle(tModel, sIdx),
                        icon: stModel.icon || "󰒓",
                        bestScore: hit.score,
                        hits: []
                    };
                }
                if (hit.score > tg.subgroupsMap[sIdx].bestScore) tg.subgroupsMap[sIdx].bestScore = hit.score;
                tg.subgroupsMap[sIdx].hits.push(hit);
            } else {
                tg.directHits.push(hit);
            }
        }

        let sortedGroups = Object.values(tabGroupsMap).map(tg => {
            let subList = Object.values(tg.subgroupsMap);
            subList.sort((a, b) => (b.bestScore - a.bestScore) || (a.subIndex - b.subIndex));
            let subgroups = subList.map(sg => ({
                subKey: sg.subKey,
                subIndex: sg.subIndex,
                title: sg.title,
                icon: sg.icon,
                items: sortScoredItems(sg.hits)
            }));
            return {
                tabKey: tg.tabKey,
                tabIndex: tg.tabIndex,
                title: tg.title,
                icon: tg.icon,
                bestScore: tg.bestScore,
                directItems: sortScoredItems(tg.directHits),
                subgroups: subgroups
            };
        });

        sortedGroups.sort((a, b) => (b.bestScore - a.bestScore) || (a.tabIndex - b.tabIndex));
        return sortedGroups;
    }

    onFlatSearchResultsChanged: {
        if (!searchActive) return;
        if (flatSearchResults.length === 0) searchSelectedIndex = -1;
        else if (searchSelectedIndex < 0 || searchSelectedIndex >= flatSearchResults.length) searchSelectedIndex = 0;
    }

    readonly property var flatSearchResults: {
        let groups = groupedSearchResults;
        if (!groups || groups.length === 0) return [];
        let list = [];
        for (let i = 0; i < groups.length; i++) {
            let tg = groups[i];
            if (tg.directItems && tg.directItems.length > 0) {
                for (let d = 0; d < tg.directItems.length; d++) {
                    list.push(tg.directItems[d]);
                }
            }
            if (tg.subgroups && tg.subgroups.length > 0) {
                for (let s = 0; s < tg.subgroups.length; s++) {
                    let sg = tg.subgroups[s];
                    if (sg.items && sg.items.length > 0) {
                        for (let k = 0; k < sg.items.length; k++) {
                            list.push(sg.items[k]);
                        }
                    }
                }
            }
        }
        return list;
    }

    function navigateSearch(dir) {
        let count = flatSearchResults.length;
        if (count === 0) return;
        searchSelectedIndex = Math.max(0, Math.min(count - 1, searchSelectedIndex + dir));
    }

    function activateSelectedSearch() {
        let count = flatSearchResults.length;
        if (count === 0) return;
        let item = (searchSelectedIndex >= 0 && searchSelectedIndex < count)
            ? flatSearchResults[searchSelectedIndex]
            : flatSearchResults[0];
        if (item) {
            selectSearchResult(item);
        }
    }

    function ensureSearchItemVisible(itemObj) {
        if (!itemObj || !contentArea.searchResults) return;
        let mapped = itemObj.mapToItem(contentArea.searchResults.column, 0, 0);
        let itemY = mapped.y;
        let itemH = itemObj.height;
        let viewTop = contentArea.searchResults.contentY;
        let viewHeight = contentArea.searchResults.height;
        let viewBottom = viewTop + viewHeight;

        if (itemY < viewTop) {
            contentArea.searchResults.contentY = Math.max(0, itemY - root.s(8));
        } else if (itemY + itemH > viewBottom) {
            let maxScroll = Math.max(0, contentArea.searchResults.contentHeight - viewHeight);
            contentArea.searchResults.contentY = Math.min(maxScroll, itemY + itemH - viewHeight + root.s(8));
        }
    }

    function ensureTabVisible(idx) {
        if (!sidebar.tabsView || idx < 0 || !sidebar.tabsItems || idx >= sidebar.tabsItems.count) return;
        let item = sidebar.tabsItems.itemAt(idx);
        if (!item) return;
        let view = sidebar.tabsView;
        if (item.y < view.contentY) {
            view.contentY = Math.max(0, item.y - s(8));
        } else if (item.y + item.height > view.contentY + view.height) {
            view.contentY = Math.min(Math.max(0, view.contentHeight - view.height), item.y + item.height - view.height + s(8));
        }
    }

    function triggerHighlight(settingId, section) {
        highlightedSettingSection = section || "";
        highlightedSettingId = settingId;
        highlightToken++;
    }

    function openSearch() {
        searchRebuildTimer.stop();
        rebuildSearchIndex();
        searchClearTimer.stop();
        searchActive = true;
        searchSelectedIndex = 0;
        searchFocusTimer.restart();
        if (!searchIndexReady && !searchLoadTimer.running) {
            crawlSearchStep();
        }
    }

    function closeSearch() {
        if (!searchActive) return;
        searchActive = false;
        searchSelectedIndex = -1;
        root.forceActiveFocus();
        searchClearTimer.restart();
    }

    function selectSearchResult(item) {
        if (!item) return;

        let loc = resolveTargetLocation(item.target);
        if (loc.tabIndex >= 0) {
            gotoTab(String(loc.tabIndex), loc.subIndex >= 0 ? String(loc.subIndex) : "");
        } else {
            gotoTab(item.tab, item.subtab);
        }

        settleTab();
        pendingHighlightItem = item;
        highlightTimer.restart();

        if (typeof item.onSelected === "function") {
            try { item.onSelected(); } catch (e) { console.warn("GuidePopup: search item onSelected failed", e); }
        }
        closeSearch();
    }

    function runPendingHighlight() {
        let item = pendingHighlightItem;
        pendingHighlightItem = null;
        if (!item) return;

        let handled = false;
        if (item.target) {
            try {
                if (typeof item.target.triggerHighlightAnimation === "function") {
                    item.target.triggerHighlightAnimation();
                    handled = true;
                }
            } catch(e) {
                handled = false;
            }
        }
        if (!handled) {
            triggerHighlight(item.id, item.section || "");
        }
    }

    readonly property var tabsModel: tabsDefinition.map(t => t.subtabs ? Object.assign({}, t, { subtabs: flattenSubtabs(t.subtabs) }) : t)

    function flattenSubtabs(list) {
        let out = [];
        for (let i = 0; i < list.length; i++) {
            let st = list[i];
            let children = st.subtabs;
            let group = out.length;
            let entry = Object.assign({}, st, { flatIndex: group, groupIndex: -1, isGroup: !!(children && children.length > 0) });
            delete entry.subtabs;
            if (entry.isGroup) {
                entry.firstLeaf = group + 1;
                entry.childCount = children.length;
            }
            out.push(entry);
            for (let c = 0; entry.isGroup && c < children.length; c++) {
                out.push(Object.assign({}, children[c], { flatIndex: out.length, groupIndex: group, isGroup: false }));
            }
        }
        return out;
    }

    readonly property var tabsDefinition: [
        { id: "Welcome", key: "welcome", name: "Welcome", icon: "󰋜", file: "WelcomeTab.qml" },
        {
            id: "General",
            key: "general",
            name: "General",
            icon: "󰒓",
            file: "general/GeneralTab.qml",
            subtabs: [
                { id: "GeneralMain", key: "general_main", name: "General", icon: "󰒓", file: "general/GeneralTab.qml" },
                {
                    id: "GeneralPresets",
                    key: "general_presets",
                    name: "Presets",
                    icon: "󰆓",
                    subtabs: [
                        { id: "GeneralPresetsPersonal", key: "general_presets_personal", name: "Personal", icon: "󰀄", file: "general/GeneralPresetsTab.qml" },
                        { id: "GeneralPresetsCommunity", key: "general_presets_community", name: "Community", icon: "󰡉", file: "general/CommunityPresetsTab.qml" }
                    ]
                },
                { id: "GeneralWeather", key: "general_weather", name: "Weather", icon: "󰖕", file: "general/GeneralWeatherTab.qml" }
            ]
        },
        {
            id: "Display",
            key: "display",
            name: "Display",
            icon: "󰃠",
            file: "display/DisplayMainTab.qml",
            subtabs: [
                { id: "DisplayGeneral", key: "display_general", name: "Display", icon: "󰍹", file: "display/DisplayMainTab.qml" },
                { id: "DisplayWidgets", key: "display_widgets", name: "Widgets", icon: "󰕰", file: "display/DisplayWidgetsTab.qml" },
                { id: "DisplayLockscreen", key: "display_lockscreen", name: "Lock screen", icon: "󰌾", file: "display/DisplayLockscreenTab.qml" }
            ]
        },
        {
            id: "Theme",
            key: "theme",
            name: "Theme",
            icon: "󰏘",
            file: "theme/ThemeTab.qml",
            subtabs: [
                { id: "ThemeAppearance", key: "theme_appearance", name: "Appearance", icon: "󰏘", file: "theme/ThemeTab.qml" },
                { id: "ThemeWallpapers", key: "theme_wallpapers", name: "Wallpapers", icon: "󰸉", file: "wallpaper/WallpaperTab.qml" },
                { id: "ThemeApps", key: "theme_apps", name: "App theming", icon: "󰏗", file: "theme/ThemeAppsTab.qml" }
            ]
        },
        {
            id: "Bar",
            key: "bar",
            name: "Bar",
            icon: "󰖲",
            separatorBefore: true,
            file: "bar/BarGeneralTab.qml",
            subtabs: [
                { id: "BarGeneral", key: "bar_general", name: "General", icon: "󰍜", file: "bar/BarGeneralTab.qml" },
                { id: "BarModules", key: "bar_modules", name: "Modules", icon: "󰐱", file: "bar/BarModulesTab.qml" }
            ]
        },
        { id: "Dock", key: "dock", name: "Dock", icon: "󰮯", file: "DockTab.qml" },
        { id: "Launcher", key: "launcher", name: "Launcher", icon: "󰵆", file: "LauncherTab.qml" },
        { id: "On-Screen Display", key: "osd", name: "On-Screen Display", icon: "󰕾", file: "OnScreenDisplayTab.qml" },
        {
            id: "Notifications",
            key: "notifications",
            name: "Notifications",
            icon: "󰂚",
            file: "notifications/NotificationsTab.qml",
            subtabs: [
                { id: "NotificationsMain", key: "notifications_main", name: "Notifications", icon: "󰂚", file: "notifications/NotificationsTab.qml" },
                { id: "NotificationsStyles", key: "notifications_styles", name: "Styles", icon: "󰏘", file: "notifications/NotificationsStylesTab.qml" }
            ]
        },
        { id: "Screenshot", key: "screenshot", name: "Screenshot", icon: "󰹑", file: "screenshot/ScreenshotTab.qml" },
        { id: "Wellbeing", key: "wellbeing", name: "Wellbeing", icon: "󰄉", separatorBefore: true, file: "wellbeing/DigitalWellbeingTab.qml" },
        { id: "Idle", key: "idle", name: "Idle", icon: "󰒲", file: "IdleTab.qml" },
        { id: "About", key: "about", name: "About", icon: "󰋽", separatorBefore: true, file: "AboutTab.qml" }
    ]

    // Optional companion-extension provider. Data only: no remote URLs, no scripts,
    // bounded size and count, built-in tabs always win on key collisions.
    function applyProviderTabs(rawText) {
        if (typeof rawText !== "string" || rawText.length === 0 || rawText.length > 32768)
            return;
        let data;
        try {
            data = JSON.parse(rawText);
        } catch (e) {
            return;
        }
        if (!data || data.version !== 1 || !Array.isArray(data.tabs))
            return;

        // Collect every key, including subtabs, so duplicates are rejected globally.
        let seen = ({});
        let model = tabsModel.slice();
        for (let i = 0; i < model.length; i++) {
            seen[model[i].key] = true;
            let subs = model[i].subtabs || [];
            for (let s = 0; s < subs.length; s++) seen[subs[s].key] = true;
        }

        let top = [];
        let nested = [];
        let limit = Math.min(data.tabs.length, 16);
        for (let j = 0; j < limit; j++) {
            let candidate = data.tabs[j];
            if (!candidate || typeof candidate.id !== "string" || typeof candidate.key !== "string"
                    || typeof candidate.name !== "string")
                continue;
            if (!/^[A-Za-z][A-Za-z0-9_-]{0,31}$/.test(candidate.id)
                    || !/^[A-Za-z][A-Za-z0-9_-]{0,31}$/.test(candidate.key))
                continue;
            if (candidate.name.length < 1 || candidate.name.length > 64
                    || candidate.name.indexOf("\n") !== -1 || candidate.name.indexOf("\r") !== -1)
                continue;
            if (typeof candidate.file !== "string" || candidate.file.indexOf("file:///") !== 0)
                continue;
            if (candidate.parent !== undefined
                    && (typeof candidate.parent !== "string" || candidate.parent.length > 32))
                continue;
            if (seen[candidate.key])
                continue;
            seen[candidate.key] = true;
            let entry = {
                id: candidate.id,
                key: candidate.key,
                name: candidate.name,
                icon: typeof candidate.icon === "string" ? candidate.icon.substr(0, 8) : "",
                file: candidate.file
            };
            if (typeof candidate.parent === "string" && candidate.parent !== "") {
                nested.push({ parent: candidate.parent, entry: entry });
            } else {
                top.push(entry);
            }
        }

        // A parent must be an existing built-in tab with subtabs. Unknown parents are skipped.
        for (let n = 0; n < nested.length; n++) {
            let target = nested[n];
            let index = -1;
            for (let m = 0; m < model.length; m++) {
                if (model[m].key === target.parent && Array.isArray(model[m].subtabs)) {
                    index = m;
                    break;
                }
            }
            if (index === -1)
                continue;
            let parentTab = model[index];
            model[index] = Object.assign({}, parentTab, {
                subtabs: parentTab.subtabs.concat([target.entry])
            });
        }

        if (top.length > 0 || nested.length > 0)
            tabsModel = model.concat(top);
    }

    FileView {
        id: providerFile
        path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/serpantinum/guide-tabs.json"
        onLoaded: root.applyProviderTabs(text())
    }

    readonly property var currentTabModel: tabsModel[currentTab] || null
    readonly property bool hasSubTabs: !!(currentTabModel && currentTabModel.subtabs && currentTabModel.subtabs.length > 0)

    StackView.onStatusChanged: {
        if (StackView.status === StackView.Active) {
            activationCounter++;
        }
    }

    property var exitCallback: null

    function startExit(onFinished) {
        exitCallback = onFinished;
        closePopup();
    }

    function closePopup() {
        closeSearch();
        closeSequence.restart();
    }

    function dismissHost() {
        root.dismissRequested();
        if (typeof masterWindow !== "undefined" && masterWindow.switchWidget) {
            masterWindow.switchWidget("hidden", "");
        } else if (typeof ShellRouter.close === "function") {
            ShellRouter.close("guide");
        }
    }

    property bool lastTabRestored: false
    property string pendingTabTarget: ""
    property int tabTargetToken: 0

    function activate(arg) {
        if (arg !== undefined && arg !== null && String(arg) !== "") {
            lastTabRestored = true;
            gotoTab(arg);
        }
    }

    function handleEscape() {
        if (root.openModalCount > 0) {
            return true;
        }
        if (root.searchActive) {
            if (root.searchQuery !== "") {
                root.searchQuery = "";
                if (contentArea.searchInput) contentArea.searchInput.text = "";
            } else {
                root.closeSearch();
            }
            return true;
        }
        if (root.focusInContent()) {
            root.forceActiveFocus();
            return true;
        }
        return false;
    }

    function s(val) {
        return Scaler.s(val);
    }

    function gotoTab(tabName, subTabName) {
        if (tabName === undefined || tabName === null || tabName === "") return;
        tabName = String(tabName);
        let extraTarget = "";
        if (!subTabName && tabName.indexOf(":") !== -1) {
            let parts = tabName.split(":");
            tabName = parts[0];
            subTabName = parts[1];
            if (parts.length > 2) extraTarget = parts.slice(2).join(":");
        }
        let r = resolveIndices(tabName, subTabName);
        let num = parseInt(tabName);
        if (r.tabIndex < 0 && !isNaN(num) && num >= 0 && num < tabsModel.length) {
            let t = tabsModel[num];
            let sNum = parseInt(subTabName);
            r = { tabIndex: num, subIndex: (!isNaN(sNum) && t.subtabs && sNum >= 0 && sNum < t.subtabs.length) ? leafIndex(t, sNum) : 0 };
        }
        if (r.tabIndex < 0) return;
        currentTab = r.tabIndex;
        let t = tabsModel[r.tabIndex];
        expandedTab = (t.subtabs && t.subtabs.length > 0) ? r.tabIndex : -1;
        selectSub(Math.max(0, r.subIndex));
        if (extraTarget !== "") {
            pendingTabTarget = extraTarget;
            tabTargetToken++;
        }
    }

    function getTabProgress(idx) {
        if (introTabs >= 1.0) return 1.0;
        if (introTabs <= 0.0) return 0.0;
        let start = idx * 0.04;
        let p = Math.min(1.0, Math.max(0.0, (introTabs - start) / 0.42));
        if (p <= 0.0) return 0.0;
        if (p >= 1.0) return 1.0;
        let c1 = 0.85;
        let c3 = c1 + 1;
        return 1 + c3 * Math.pow(p - 1, 3) + c1 * Math.pow(p - 1, 2);
    }

    function getTabOpacity(idx) {
        if (introTabs >= 1.0) return 1.0;
        if (introTabs <= 0.0) return 0.0;
        let start = idx * 0.04;
        return Math.min(1.0, Math.max(0.0, (introTabs - start) / 0.28));
    }

    function resetAndPlayIntro() {
        introBase = 0.0;
        introSidebar = 0.0;
        introContent = 0.0;
        introTabs = 0.0;
        shellStartupSequence.restart();
        Updater.checkUpdate();
    }

    function nextTab() {
        let parentTab = tabsModel[currentTab];
        if (parentTab && parentTab.subtabs && parentTab.subtabs.length > 0 && expandedTab === currentTab) {
            let n = stepSub(parentTab, currentSubTab, 1);
            if (n >= 0) {
                selectSub(n);
                return;
            }
        }
        currentTab = (currentTab + 1) % tabsModel.length;
        let nextParent = tabsModel[currentTab];
        expandedTab = (nextParent && nextParent.subtabs && nextParent.subtabs.length > 0) ? currentTab : -1;
        selectSub(0);
    }

    function prevTab() {
        let parentTab = tabsModel[currentTab];
        if (parentTab && parentTab.subtabs && parentTab.subtabs.length > 0 && expandedTab === currentTab) {
            let n = stepSub(parentTab, currentSubTab, -1);
            if (n >= 0) {
                selectSub(n);
                return;
            }
        }
        currentTab = (currentTab - 1 + tabsModel.length) % tabsModel.length;
        let prevParent = tabsModel[currentTab];
        if (prevParent && prevParent.subtabs && prevParent.subtabs.length > 0) {
            expandedTab = currentTab;
            selectSub(prevParent.subtabs.length - 1);
        } else {
            expandedTab = -1;
            selectSub(0);
        }
    }

    function focusInContent() {
        let f = root.Window.window ? root.Window.window.activeFocusItem : null;
        if (!f || f === root) return false;
        let p = f.parent;
        while (p) {
            if (p === root) return true;
            p = p.parent;
        }
        return false;
    }

    function moveFocus(forward) {
        let next = root.Window.window.activeFocusItem.nextItemInFocusChain(forward);
        if (next && next !== root) next.forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason);
    }

    function scrollIntoView(item) {
        if (!item) return;
        let p = item.parent;
        while (p) {
            if (p.contentY !== undefined && p.contentItem !== undefined && p.contentHeight !== undefined) {
                let y = item.mapToItem(p.contentItem, 0, 0).y;
                let margin = s(24);
                if (y < p.contentY + margin) {
                    p.contentY = Math.max(0, y - margin);
                } else if (y + item.height > p.contentY + p.height - margin) {
                    p.contentY = Math.min(Math.max(0, p.contentHeight - p.height), y + item.height - p.height + margin);
                }
                return;
            }
            p = p.parent;
        }
    }

    function activeFlickable() {
        let tab = activeTabItem();
        return (tab && tab.primaryFlickable) ? tab.primaryFlickable : null;
    }

    function activeTabItem() {
        return contentArea ? contentArea.currentActiveItem() : null;
    }

    function scrollPage(kind) {
        let f = activeFlickable();
        if (!f) return;
        let maxY = Math.max(0, f.contentHeight - f.height);
        let y = f.contentY;
        if (kind === "down") y += f.height * 0.9;
        else if (kind === "up") y -= f.height * 0.9;
        else if (kind === "home") y = 0;
        else if (kind === "end") y = maxY;
        f.contentY = Math.max(0, Math.min(maxY, y));
    }

    Timer {
        id: focusTimer
        interval: 50
        repeat: false
        onTriggered: root.forceActiveFocus()
    }

    Timer {
        id: searchFocusTimer
        interval: 40
        repeat: false
        onTriggered: {
            if (contentArea.searchInput) {
                contentArea.searchInput.forceInputFocus();
            }
        }
    }

    Timer {
        id: highlightTimer
        interval: 160
        repeat: false
        onTriggered: root.runPendingHighlight()
    }

    Timer {
        id: searchClearTimer
        interval: 900
        repeat: false
        onTriggered: {
            searchQuery = "";
            if (contentArea.searchInput) contentArea.searchInput.text = "";
        }
    }

    Timer {
        id: tabReleaseTimer
        interval: 160
        repeat: false
        onTriggered: root.flushPendingReleases(false)
    }

    Timer {
        id: searchLoadTimer
        interval: 30
        repeat: false
        onTriggered: {
            if (closeSequence.running) restart();
            else root.crawlSearchStep();
        }
    }

    Timer {
        id: searchPruneTimer
        interval: 500
        repeat: false
        onTriggered: root.pruneSearchSlots()
    }

    Timer {
        id: searchSaveTimer
        interval: 2000
        repeat: false
        onTriggered: root.saveSearchCache()
    }

    FileView {
        id: searchCacheFile
        path: Caching.getCacheDir("guide") + "/search_index.json"
        printErrors: false
        onLoaded: root.loadSearchCache(text())
    }

    Connections {
        target: I18n
        function onLanguageChanged() { root.resetSearchIndex(); }
    }

    Timer {
        id: searchRebuildTimer
        interval: 30
        repeat: false
        onTriggered: root.rebuildSearchIndex()
    }

    onVisibleChanged: {
        if (visible) {
            settleTab();
            forceActiveFocus();
            focusTimer.restart();
            resetAndPlayIntro();
        } else {
            closeSequence.stop();
            shellStartupSequence.stop();
            tabReleaseTimer.stop();
            searchLoadTimer.stop();
            highlightTimer.stop();
            searchClearTimer.stop();
            searchRebuildTimer.stop();
            crawlingSearch = false;
            if (searchLoadCursor > 0) releaseTab(searchLoadCursor - 1);
            flushPendingReleases(true);
            if (settledSlot >= 0) {
                let prev = settledSlot;
                settledSlot = -1;
                releaseTab(prev);
            }
            clearSearchHaystacks();
            pendingHighlightItem = null;
            pendingTabTarget = "";
            introBase = 0.0;
            introSidebar = 0.0;
            introContent = 0.0;
            introTabs = 0.0;
            searchActive = false;
            openModalCount = 0;
            searchQuery = "";
            searchSelectedIndex = -1;
            if (contentArea.searchInput) contentArea.searchInput.text = "";
            Qt.callLater(gc);
        }
    }

    Component.onCompleted: {
        if (visible) {
            settleTab();
            forceActiveFocus();
            focusTimer.restart();
            resetAndPlayIntro();
        }
    }

    Shortcut {
        sequences: [StandardKey.Find, "Ctrl+K"]
        onActivated: root.openSearch()
    }

    Shortcut {
        sequences: ["Ctrl+PgDown", "Ctrl+Tab"]
        onActivated: root.nextTab()
    }

    Shortcut {
        sequences: ["Ctrl+PgUp", "Ctrl+Shift+Tab"]
        onActivated: root.prevTab()
    }

    Shortcut {
        sequences: [StandardKey.Close, "Ctrl+Q"]
        onActivated: root.closePopup()
    }

    Connections {
        target: root.Window.window
        function onActiveFocusItemChanged() {
            let f = root.Window.window.activeFocusItem;
            if (f && f !== root) root.scrollIntoView(f);
        }
    }

    Keys.onPressed: (event) => {
        let plain = !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier));
        if (event.key === Qt.Key_Escape) {
            if (!root.handleEscape()) {
                root.dismissHost();
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
            let dir = event.key === Qt.Key_Down ? 1 : -1;
            if (root.searchActive) root.navigateSearch(dir);
            else if (root.focusInContent()) root.moveFocus(dir > 0);
            else if (dir > 0) root.nextTab();
            else root.prevTab();
            event.accepted = true;
        } else if ((event.key === Qt.Key_Left || event.key === Qt.Key_Right) && plain) {
            let dir = (event.key === Qt.Key_Right) !== I18n.rtl ? 1 : -1;
            if (!root.searchActive && !root.focusInContent()) {
                let tab = root.activeTabItem();
                if (tab && typeof tab.handleHorizontalKey === "function") tab.handleHorizontalKey(dir);
            }
            event.accepted = !root.searchActive;
        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.searchActive) {
            root.activateSelectedSearch();
            event.accepted = true;
        } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            let forward = event.key === Qt.Key_Tab;
            if (root.searchActive) root.navigateSearch(forward ? 1 : -1);
            else if (forward) root.nextTab();
            else root.prevTab();
            event.accepted = true;
        } else if (!root.searchActive && !root.focusInContent()) {
            if (event.key === Qt.Key_PageDown || event.key === Qt.Key_Space) root.scrollPage("down");
            else if (event.key === Qt.Key_PageUp) root.scrollPage("up");
            else if (event.key === Qt.Key_Home) root.scrollPage("home");
            else if (event.key === Qt.Key_End) root.scrollPage("end");
            else if (event.key === Qt.Key_Slash || (plain && event.text.length === 1 && event.text >= " " && event.text !== " ")) {
                root.openSearch();
                if (event.key !== Qt.Key_Slash && contentArea.searchInput) {
                    contentArea.searchInput.text = event.text;
                    root.searchQuery = event.text;
                }
            } else return;
            event.accepted = true;
        }
    }

    property string _lastSavedTab: ""

    Timer {
        id: saveTabDebounceTimer
        interval: 350
        repeat: false
        onTriggered: {
            let t = root.currentTabModel;
            let st = root.hasSubTabs ? root.currentTabModel.subtabs[root.currentSubTab] : null;
            let val = t ? (t.key + (st ? ":" + st.key : "")) : "";
            if (val !== "" && val !== root._lastSavedTab) {
                root._lastSavedTab = val;
                lastTabWatcher.setText(val + "\n");
            }
        }
    }

    function saveLastTab() {
        saveTabDebounceTimer.restart();
    }

    onCurrentTabChanged: {
        saveLastTab();
        ensureTabVisible(currentTab);
    }
    onCurrentSubTabChanged: saveLastTab()

    FileView {
        id: lastTabWatcher
        path: Caching.getCacheDir("guide") + "/last_tab.txt"
        printErrors: false
        onLoaded: {
            if (root.lastTabRestored) return;
            root.lastTabRestored = true;
            try {
                let val = text().trim();
                if (val !== "") {
                    root._lastSavedTab = val;
                    if (val.indexOf(":") !== -1) {
                        let parts = val.split(":");
                        root.gotoTab(parts[0], parts[1]);
                    } else {
                        root.gotoTab(val);
                    }
                }
            } catch (e) { console.warn("GuidePopup: restoring the last tab failed", e); }
        }
    }

    ParallelAnimation {
        id: shellStartupSequence
        NumberAnimation {
            target: root
            property: "introBase"
            from: 0.0
            to: 1.0
            duration: 380
            easing.type: Easing.OutExpo
        }
        SequentialAnimation {
            PauseAnimation { duration: 30 }
            NumberAnimation {
                target: root
                property: "introSidebar"
                from: 0.0
                to: 1.0
                duration: 250
                easing.type: Easing.OutCubic
            }
        }
        SequentialAnimation {
            PauseAnimation { duration: 50 }
            NumberAnimation {
                target: root
                property: "introTabs"
                from: 0.0
                to: 1.0
                duration: 250
                easing.type: Easing.Linear
            }
        }
        SequentialAnimation {
            PauseAnimation { duration: 90 }
            NumberAnimation {
                target: root
                property: "introContent"
                from: 0.0
                to: 1.0
                duration: 360
                easing.type: Easing.OutCubic
            }
        }
    }

    SequentialAnimation {
        id: closeSequence
        ScriptAction {
            script: root.closeSearch()
        }
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "introContent"
                to: 0.0
                duration: 100
                easing.type: Easing.InExpo
            }
            NumberAnimation {
                target: root
                property: "introSidebar"
                to: 0.0
                duration: 100
                easing.type: Easing.InExpo
            }
            NumberAnimation {
                target: root
                property: "introTabs"
                to: 0.0
                duration: 80
                easing.type: Easing.InQuad
            }
        }
        NumberAnimation {
            target: root
            property: "introBase"
            to: 0.0
            duration: 130
            easing.type: Easing.InQuart
        }
        ScriptAction {
            script: {
                if (root.exitCallback) {
                    let cb = root.exitCallback;
                    root.exitCallback = null;
                    cb();
                } else {
                    root.dismissHost();
                }
            }
        }
    }

    Item {
        anchors.fill: parent
        opacity: introBase
        scale: 0.95 + (0.05 * introBase)

        Rectangle {
            anchors.fill: parent
            radius: ThemeBackend.clampedBorderRadius
            color: Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity)
            property Item glassBackdropItem: mainBgBlur

            WallpaperBlur {
                id: mainBgBlur
                z: -1
                anchors.fill: parent
                topLeftRadius: parent.topLeftRadius
                topRightRadius: parent.topRightRadius
                bottomLeftRadius: parent.bottomLeftRadius
                bottomRightRadius: parent.bottomRightRadius
            }

            GuideSidebar {
                id: sidebar
                popup: root
            }

            GuideContent {
                id: contentArea
                popup: root
                x: I18n.rtl ? 0 : sidebar.width
                width: Math.max(0, parent.width - sidebar.width)
                height: parent.height
            }
        }
    }
}
