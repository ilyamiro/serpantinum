import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../"
import "../../../reusables"
import "../../../reusables/guide"

BarModuleCard {
    id: card
    title: I18n.t("guide.bar.modules.media", "Media")
    moduleId: "media"
    previewSideHeight: 160
    variantPreviewSideHeight: 160
    styles: card.tab.mediaStyles
    currentStyle: card.tab.mediaStyle
    styleSettingId: "bar_media_style"
    styleKeywords: "media song track style look visual classic ambient album art blur background christmas festive snow mini small compact"
    styleIcon: "󰝚"
    styleTitle: I18n.t("guide.bar.media.style.title", "Media style")
    styleDescription: I18n.t("guide.bar.media.style.desc", "Choose the visual appearance of the media module")
    onStyleSelected: id => card.tab.setMediaStyle(id)
    showAccent: isMini

    readonly property bool isMini: card.tab.mediaStyle === "mini"

    widgetComponent: Component {
        BarPreviewWidget {
            property string mediaStyle: variantId !== "" ? variantId : tab.mediaStyle
            property string mediaInfoMode: tab.mediaInfoMode
            property int mediaWidth: tab.mediaWidth
            property bool mediaShowIcon: tab.mediaShowIcon
            property bool mediaShowControls: tab.mediaShowControls
            property string mediaTimeMode: tab.mediaTimeMode
            property bool mediaShowTime: tab.mediaShowTime
            property string mediaAccent: tab.accentFor("media")
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_media_info_mode"
        searchKeywords: "media song track duration time position length author artist"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰥔"
        title: I18n.t("guide.bar.media.info_mode.title", "Secondary info")
        description: I18n.t("guide.bar.media.info_mode.desc", "Choose whether to show the song duration or its author")
        visible: !card.tab.isSideBar && !card.isMini
        searchable: !card.tab.isSideBar && !card.isMini
        hiddenByConfig: card.tab.isSideBar || card.isMini

        Switch {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: rootObj.s(200)
            implicitHeight: rootObj.s(32)
            cornerRadius: ThemeBackend.borderRadius
            fontPixelSize: rootObj.s(11)
            options: [
                I18n.t("guide.bar.media.info_mode.duration", "Duration"),
                I18n.t("guide.bar.media.info_mode.author", "Author")
            ]
            currentIndex: card.tab.mediaInfoMode === "author" ? 1 : 0
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface0
            textColor: ThemeBackend.text
            activeTextColor: ThemeBackend.crust
            onToggled: function(idx) {
                card.tab.setMediaInfoMode(idx === 1 ? "author" : "duration");
            }
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_media_width"
        searchKeywords: "media song track size width length resize"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰩨"
        title: I18n.t("guide.bar.media.width.title", "Width")
        description: I18n.t("guide.bar.media.width.desc", "Width of the song title area")
        visible: !card.tab.isSideBar && !card.isMini
        searchable: !card.tab.isSideBar && !card.isMini
        hiddenByConfig: card.tab.isSideBar || card.isMini

        SliderValue { slider: mediaSizeSlider }

        Draggable {
            id: mediaSizeSlider
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            Layout.rightMargin: rootObj.s(8)
            implicitWidth: rootObj.s(220)
            implicitHeight: rootObj.s(18)
            from: 80
            to: 300
            stepSize: 1
            defaultValue: 120
            showValueBubble: true
            valueFormatter: function(v) { return Math.round(v) + "px" }
            value: card.tab.mediaWidth
            backgroundColor: ThemeBackend.surface0
            accentColor: ThemeBackend.mauve
            handleColor: ThemeBackend.text
            handleBorderColor: ThemeBackend.mantle
            onMoved: function(val) {
                card.tab.setBarPropDebounced("mediaWidth", Math.round(val));
            }
            onDragFinished: {
                card.tab.setMediaWidth(Math.round(mediaSizeSlider.value));
            }
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_media_show_icon"
        searchKeywords: "media song track icon album art cover thumbnail"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰎈"
        title: I18n.t("guide.bar.media.show_icon.title", "Show icon")
        description: I18n.t("guide.bar.media.show_icon.desc", "Display the album art or music icon")

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: card.tab.mediaShowIcon
            enabled: !card.isMini || !checked || card.tab.mediaShowTime
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                if (card.isMini) card.tab.setPairedToggle("mediaShowIcon", "mediaShowTime", c);
                else card.tab.setMediaShowIcon(c);
            }
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_media_show_time"
        searchKeywords: "media song track time elapsed remaining position duration clock"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰥔"
        title: I18n.t("guide.bar.media.show_time.title", "Show time")
        description: I18n.t("guide.bar.media.show_time.desc", "Display the playback time next to the album art")
        visible: card.isMini
        searchable: card.isMini
        hiddenByConfig: !card.isMini

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: card.tab.mediaShowTime
            enabled: !checked || card.tab.mediaShowIcon
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                card.tab.setPairedToggle("mediaShowTime", "mediaShowIcon", c);
            }
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_media_show_controls"
        searchKeywords: "media song track controls buttons play pause previous next"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰐊"
        title: I18n.t("guide.bar.media.show_controls.title", "Show controls")
        description: I18n.t("guide.bar.media.show_controls.desc", "Display the previous, play and next buttons")
        visible: !card.isMini
        searchable: !card.isMini
        hiddenByConfig: card.isMini

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: card.tab.mediaShowControls
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                card.tab.setMediaShowControls(c);
            }
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_media_time_mode"
        searchKeywords: "media song track time elapsed passed remaining left countdown duration position"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰔟"
        title: I18n.t("guide.bar.media.time_mode.title", "Time display")
        description: I18n.t("guide.bar.media.time_mode.desc", "Show how much of the song has passed or how much is left")
        visible: card.isMini && card.tab.mediaShowTime
        searchable: card.isMini && card.tab.mediaShowTime
        hiddenByConfig: !card.isMini || !card.tab.mediaShowTime

        Switch {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: rootObj.s(200)
            implicitHeight: rootObj.s(32)
            cornerRadius: ThemeBackend.borderRadius
            fontPixelSize: rootObj.s(11)
            options: [
                I18n.t("guide.bar.media.time_mode.elapsed", "Time passed"),
                I18n.t("guide.bar.media.time_mode.remaining", "Time left")
            ]
            currentIndex: card.tab.mediaTimeMode === "remaining" ? 1 : 0
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface0
            textColor: ThemeBackend.text
            activeTextColor: ThemeBackend.crust
            onToggled: function(idx) {
                card.tab.setMediaTimeMode(idx === 1 ? "remaining" : "elapsed");
            }
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_media_hide_when_idle"
        searchKeywords: "media song track hide idle nothing playing empty stopped auto"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰝛"
        title: I18n.t("guide.bar.media.hide_when_idle.title", "Hide when nothing is playing")
        description: I18n.t("guide.bar.media.hide_when_idle.desc", "Hide the widget from the bar while no media is active")

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: card.tab.mediaHideWhenIdle
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                card.tab.setMediaHideWhenIdle(c);
            }
        }
    }
}
