pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

Item {
    id: root

    readonly property string i18nDir: {
        if (Caching.serpantinumDir && Caching.serpantinumDir.length > 0) {
            return Caching.serpantinumDir + "/assets/languages";
        }
        return Qt.resolvedUrl("../../../assets/languages").toString().replace(/^file:\/\//, "");
    }
    property string currentLang: systemLanguage()
    readonly property string qtLocaleName: currentLang === "ua" ? "uk_UA" : currentLang
    readonly property var languageCodes: ["en", "fr", "ua", "ru", "de", "es", "it", "hy", "vi", "ko", "pt", "az", "ar", "ja", "zh", "zh_tw", "pl", "tr", "id", "nl", "fa", "hi", "bg", "hr", "sr", "bn"]
    readonly property var languageNames: ["English", "Français", "Українська", "Русский", "Deutsch", "Español", "Italiano", "Հայերեն", "Tiếng Việt", "한국어", "Português", "Azərbaycanca", "العربية", "日本語", "简体中文", "繁體中文", "Polski", "Türkçe", "Bahasa Indonesia", "Nederlands", "فارسی", "हिन्दी", "Български", "Hrvatski", "Српски (ћирилица)", "বাংলা"]
    readonly property var rtlLanguages: ["ar", "fa", "ur", "he", "iw", "ps", "ug", "ckb", "yi"]
    readonly property bool rtl: rtlLanguages.indexOf(currentLang) !== -1
    readonly property bool isRtl: rtl
    readonly property bool isRTL: rtl
    readonly property int layoutDirection: rtl ? Qt.RightToLeft : Qt.LeftToRight
    readonly property int textAlignment: rtl ? Text.AlignRight : Text.AlignLeft
    readonly property int horizontalAlignment: rtl ? Qt.AlignRight : Qt.AlignLeft
    property var translations: ({})
    property bool isReady: false
    property var fallbackData: null
    property var langData: null
    property bool _langLoadFinished: currentLang === "en"
    property var _placeholderRegexCache: ({})

    signal languageChanged()

    Connections {
        target: Config
        function onSettingsLoaded() {
            let gen = Config.getSetting("general", {});
            let lang = (gen && gen.language) ? gen.language : root.systemLanguage();
            if (lang !== root.currentLang) {
                root.currentLang = lang;
            }
        }
    }

    FileView {
        id: fallbackFileView
        path: root.i18nDir + "/en.json"
        watchChanges: false
        onLoaded: {
            if (root.fallbackData) return;
            let txt = typeof text === "function" ? text() : text;
            if (txt && txt.trim().length > 0) {
                try {
                    root.fallbackData = JSON.parse(txt);
                    if (root.currentLang === "en" || root._langLoadFinished) {
                        root.updateTranslations();
                    }
                } catch (e) { console.warn("I18n: parsing fallback translations failed", e); }
            }
        }
    }

    FileView {
        id: langFileView
        path: root.currentLang !== "en" ? (root.i18nDir + "/" + root.currentLang + ".json") : ""
        watchChanges: false
        printErrors: false
        onLoaded: {
            let txt = typeof text === "function" ? text() : text;
            root._langLoadFinished = true;
            if (txt && txt.trim().length > 0) {
                try {
                    root.langData = JSON.parse(txt);
                    root.updateTranslations();
                } catch (e) { console.warn("I18n: parsing translations failed", e); }
            } else {
                root.updateTranslations();
            }
        }
        onLoadFailed: {
            root._langLoadFinished = true;
            root.updateTranslations();
        }
    }

    function updateTranslations() {
        if (!root.fallbackData && (root.currentLang === "en" || !root.langData)) {
            return;
        }

        let newTrans = Object.assign({}, root.translations);
        if (root.fallbackData) {
            newTrans["en"] = root.fallbackData;
        }
        if (root.currentLang !== "en" && root.langData) {
            newTrans[root.currentLang] = root.langData;
        }

        root.translations = newTrans;
        if (!root.isReady) {
            root.isReady = true;
        }
        root.languageChanged();
    }

    onCurrentLangChanged: {
        root.langData = null;
        if (root.currentLang !== "en") {
            root._langLoadFinished = false;
            langFileView.path = root.i18nDir + "/" + root.currentLang + ".json";
        } else {
            root._langLoadFinished = true;
            langFileView.path = "";
            if (root.fallbackData) root.updateTranslations();
        }
    }

    function systemLanguage() {
        let name = Qt.locale().name;
        let lang = name.split("_")[0].toLowerCase();
        if (lang === "zh" && /^zh_(TW|HK|MO)/i.test(name)) return "zh_tw";
        return lang === "uk" ? "ua" : lang;
    }

    function resolveKey(lang, key) {
        if (!root.translations || !root.translations[lang]) return null;

        let parts = key.split('.');
        let current = root.translations[lang];

        for (let i = 0; i < parts.length; i++) {
            if (current === null || current === undefined || current[parts[i]] === undefined) {
                return null;
            }
            current = current[parts[i]];
        }

        return typeof current === "string" ? current : null;
    }

    function t(key, args) {
        let fallback = typeof args === "string" ? args : key;
        if (!root.isReady) return fallback;

        let text = resolveKey(root.currentLang, key);
        if (text === null && root.currentLang !== "en") {
            text = resolveKey("en", key);
        }

        if (text === null) return fallback;

        if (args && typeof args === "object") {
            for (let k in args) {
                let re = root._placeholderRegexCache[k];
                if (!re) {
                    re = new RegExp("\\{" + k + "\\}", "g");
                    root._placeholderRegexCache[k] = re;
                }
                text = text.replace(re, () => args[k]);
            }
        }

        return text;
    }

    Component.onCompleted: {
        try {
            Object.defineProperty(root, "RTL", {
                get: () => root.rtl,
                configurable: true
            });
        } catch (e) { console.warn("I18n: defining RTL failed", e); }
        let gen = Config.getSetting("general", {});
        if (gen && gen.language && gen.language !== root.currentLang) {
            root.currentLang = gen.language;
        }
    }
}
