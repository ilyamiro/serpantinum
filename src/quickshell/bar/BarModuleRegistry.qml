pragma Singleton
import QtQuick
import Quickshell
import "../"

QtObject {
    id: registry

    function normalizeId(id) {
        if (!id) return "";
        let s = String(id).toLowerCase().trim();
        if (types[s]) return s;
        let keys = Object.keys(types);
        for (let i = 0; i < keys.length; i++) {
            let k = keys[i];
            let aliases = types[k] && types[k].aliases;
            if (Array.isArray(aliases) && aliases.indexOf(s) !== -1) return k;
        }
        return s;
    }

    property var pluginTypes: ({})
    property var pluginIds: []
    readonly property var builtinIds: Object.keys(builtinTypes)
    readonly property var types: pluginIds.length === 0 ? builtinTypes : Object.assign({}, builtinTypes, pluginTypes)

    property var builtinTypes: ({
        "left": {
            name: I18n.t("guide.bar.modules.actions", "Menu"),
            icon: "󰍜",
            defaultVariant: "button",
            styleKey: "menuStyle",
            z: 1,
            aliases: ["top"],
            groupable: true,
            defaultZone: "left",
            expandGroupCross: true,
            face: "faces/left/ActionsFace.qml",
            variants: {
                "button": {
                    id: "button",
                    name: I18n.t("guide.bar.menu.style.name.button", "Button"),
                    desc: I18n.t("guide.bar.menu.style.button", "Interactive icon buttons with background"),
                    icon: "󰍜",
                    face: "faces/left/ActionsFace.qml"
                },
                "icon": {
                    id: "icon",
                    name: I18n.t("guide.bar.menu.style.name.icon", "Icon"),
                    desc: I18n.t("guide.bar.menu.style.icon", "Clean icons without background"),
                    icon: "󰍜",
                    face: "faces/left/ActionsFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: I18n.t("guide.bar.menu.style.name.christmas", "Christmas"),
                    desc: I18n.t("guide.bar.menu.style.christmas", "Hanging ornament buttons with a Santa hat"),
                    icon: "󰍜",
                    face: "faces/left/ActionsFace.qml"
                }
            }
        },
        "workspaces": {
            name: I18n.t("guide.bar.modules.workspaces.name", "Workspaces"),
            icon: "󰮯",
            defaultVariant: "pills",
            styleKey: "workspacesStyle",
            accent: "mauve",
            z: 1,
            aliases: [],
            groupable: true,
            defaultZone: "left",
            expandGroupCross: true,
            face: "faces/workspaces/WorkspacesFace.qml",
            variants: {
                "pills": {
                    id: "pills",
                    name: I18n.t("guide.bar.modules.workspaces.style.name.pills", "Pills"),
                    desc: I18n.t("guide.bar.modules.workspaces.style.pills", "Minimal pill indicators"),
                    icon: "󰮯",
                    face: "faces/workspaces/PillsFace.qml"
                },
                "numbers": {
                    id: "numbers",
                    name: I18n.t("guide.bar.modules.workspaces.style.name.numbers", "Numbers"),
                    desc: I18n.t("guide.bar.modules.workspaces.style.numbers", "Numbered indices"),
                    icon: "󰎦",
                    face: "faces/workspaces/NumbersFace.qml"
                },
                "pacman": {
                    id: "pacman",
                    name: I18n.t("guide.bar.modules.workspaces.style.name.pacman", "Pacman"),
                    desc: I18n.t("guide.bar.modules.workspaces.style.pacman", "Animated arcade dots"),
                    icon: "󰮯",
                    face: "faces/workspaces/PacmanFace.qml"
                },
                "morph": {
                    id: "morph",
                    name: I18n.t("guide.bar.modules.workspaces.style.name.morph", "Morph"),
                    desc: I18n.t("guide.bar.modules.workspaces.style.morph", "Expressive morphing shapes"),
                    icon: "󰠱",
                    face: "faces/workspaces/MorphFace.qml"
                },
                "trace": {
                    id: "trace",
                    name: I18n.t("guide.bar.modules.workspaces.style.name.trace", "Trace"),
                    desc: I18n.t("guide.bar.modules.workspaces.style.trace", "Connected nodes with traveling pulse"),
                    icon: "󰌗",
                    face: "faces/workspaces/TraceFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: I18n.t("guide.bar.modules.workspaces.style.name.christmas", "Christmas"),
                    desc: I18n.t("guide.bar.modules.workspaces.style.christmas", "Garland of glowing Christmas bulbs"),
                    icon: "󰮯",
                    face: "faces/workspaces/ChristmasFace.qml"
                },
                "christmas-2": {
                    id: "christmas-2",
                    name: I18n.t("guide.bar.modules.workspaces.style.name.christmas_2", "Christmas gifts"),
                    desc: I18n.t("guide.bar.modules.workspaces.style.christmas_2", "Wrapped gifts that open on the active workspace"),
                    icon: "󰜝",
                    face: "faces/workspaces/ChristmasGiftsFace.qml"
                }
            }
        },
        "focus": {
            name: I18n.t("guide.bar.modules.focus", "Focus"),
            icon: "󰈈",
            defaultVariant: "default",
            styleKey: "focusStyle",
            accent: "teal",
            z: 1,
            aliases: [],
            groupable: true,
            defaultZone: "left",
            expandGroupCross: true,
            face: "faces/focus/FocusFace.qml",
            variants: {
                "default": {
                    id: "default",
                    name: I18n.t("guide.bar.focus.style.name.default", "Default"),
                    desc: I18n.t("guide.bar.focus.style.default", "Star icon button with the active window title"),
                    icon: "󰈈",
                    face: "faces/focus/FocusFace.qml"
                },
                "prism": {
                    id: "prism",
                    name: I18n.t("guide.bar.focus.style.name.prism", "Prism"),
                    desc: I18n.t("guide.bar.focus.style.prism", "Dichroic glass capsule with spectral caustics and a refraction sweep"),
                    icon: "󰆤",
                    face: "faces/focus/FocusFace.qml"
                }
            }
        },
        "dock": {
            name: I18n.t("guide.bar.modules.dock", "Dock"),
            icon: "󰀻",
            defaultVariant: "default",
            styleKey: "",
            accent: "mauve",
            z: 1,
            aliases: ["bardock", "bar-dock", "bar_dock"],
            groupable: true,
            defaultZone: "center",
            expandGroupCross: true,
            face: "faces/dock/BarDockFace.qml"
        },
        "media": {
            name: I18n.t("guide.bar.modules.media", "Media"),
            icon: "󰎈",
            defaultVariant: "classic",
            styleKey: "mediaStyle",
            accent: "mauve",
            z: 1,
            aliases: [],
            groupable: true,
            defaultZone: "center",
            expandGroupCross: false,
            face: "faces/media/MediaFace.qml",
            variants: {
                "classic": {
                    id: "classic",
                    name: I18n.t("guide.bar.media.style.name.classic", "Classic"),
                    desc: I18n.t("guide.bar.media.style.classic", "Album thumbnail on a plain background"),
                    icon: "󰎈",
                    face: "faces/media/MediaFace.qml"
                },
                "ambient": {
                    id: "ambient",
                    name: I18n.t("guide.bar.media.style.name.ambient", "Ambient"),
                    desc: I18n.t("guide.bar.media.style.ambient", "Blurred album art behind the controls"),
                    icon: "󰝚",
                    face: "faces/media/MediaFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: I18n.t("guide.bar.media.style.name.christmas", "Christmas"),
                    desc: I18n.t("guide.bar.media.style.christmas", "Snowy player with a garland and falling snow"),
                    icon: "󰎈",
                    face: "faces/media/MediaFace.qml"
                },
                "mini": {
                    id: "mini",
                    name: I18n.t("guide.bar.media.style.name.mini", "Mini"),
                    desc: I18n.t("guide.bar.media.style.mini", "Album art and playback time on an accent background"),
                    icon: "󰝚",
                    face: "faces/media/MediaFace.qml"
                }
            }
        },
        "vis": {
            name: I18n.t("guide.bar.modules.vis", "Visualizer"),
            icon: "󰝚",
            defaultVariant: "default",
            styleKey: "",
            accent: "mauve",
            z: 1,
            aliases: ["visualizer", "viswidget"],
            groupable: true,
            defaultZone: "center",
            expandGroupCross: true,
            face: "faces/vis/VisFace.qml"
        },
        "tray": {
            name: I18n.t("guide.bar.modules.tray", "System tray"),
            icon: "󱊞",
            defaultVariant: "default",
            styleKey: "trayStyle",
            accent: "mauve",
            z: 1,
            aliases: [],
            groupable: true,
            defaultZone: "right",
            expandGroupCross: true,
            face: "faces/tray/TrayFace.qml",
            variants: {
                "default": {
                    id: "default",
                    name: I18n.t("guide.bar.tray.style.name.default", "Default"),
                    desc: I18n.t("guide.bar.tray.style.default", "Plain tray icons"),
                    icon: "󱊞",
                    face: "faces/tray/TrayFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: I18n.t("guide.bar.tray.style.name.christmas", "Christmas"),
                    desc: I18n.t("guide.bar.tray.style.christmas", "Each app gets its own festive decoration"),
                    icon: "󰜝",
                    face: "faces/tray/TrayFace.qml"
                },
                "halloween": {
                    id: "halloween",
                    name: I18n.t("guide.bar.tray.style.name.halloween", "Halloween"),
                    desc: I18n.t("guide.bar.tray.style.halloween", "Pumpkins, bats, spiders and ghosts haunt your apps"),
                    icon: "󰮿",
                    face: "faces/tray/TrayFace.qml"
                }
            }
        },
        "timedate": {
            name: I18n.t("guide.bar.modules.timedate.name", "Time & date"),
            icon: "󰃰",
            defaultVariant: "classic",
            styleKey: "timeStyle",
            z: 10,
            aliases: ["time", "clock"],
            groupable: true,
            defaultZone: "center",
            expandGroupCross: false,
            face: "faces/timedate/TimeDateFace.qml",
            variants: {
                "classic": {
                    id: "classic",
                    name: I18n.t("guide.bar.modules.timedate.style.name.classic", "Classic"),
                    desc: I18n.t("guide.bar.modules.timedate.style.classic", "Clean stacked time and date"),
                    icon: "󰥔",
                    face: "faces/timedate/ClassicFace.qml"
                },
                "material": {
                    id: "material",
                    name: I18n.t("guide.bar.modules.timedate.style.name.material", "Material"),
                    desc: I18n.t("guide.bar.modules.timedate.style.material", "Diagonal bold accent numbers"),
                    icon: "󰸗",
                    face: "faces/timedate/MaterialFace.qml"
                },
                "badge": {
                    id: "badge",
                    name: I18n.t("guide.bar.modules.timedate.style.name.badge", "Badge"),
                    desc: I18n.t("guide.bar.modules.timedate.style.badge", "Pill-capsule segmented cards"),
                    icon: "󰃰",
                    face: "faces/timedate/BadgeFace.qml"
                },
                "pill": {
                    id: "pill",
                    name: I18n.t("guide.bar.modules.timedate.style.name.pill", "Pill"),
                    desc: I18n.t("guide.bar.modules.timedate.style.pill", "Compact colored time pill"),
                    icon: "󰔟",
                    face: "faces/timedate/PillFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: I18n.t("guide.bar.modules.timedate.style.name.christmas", "Christmas"),
                    desc: I18n.t("guide.bar.modules.timedate.style.christmas", "Festive clock with holly and snowfall"),
                    icon: "󰥔",
                    face: "faces/timedate/ChristmasFace.qml"
                }
            }
        },
        "info": {
            name: I18n.t("guide.bar.modules.info", "Info"),
            icon: "󰋼",
            defaultVariant: "default",
            styleKey: "",
            z: 10,
            aliases: ["indicator", "indicators", "record"],
            groupable: true,
            defaultZone: "center",
            expandGroupCross: false,
            face: "faces/info/InfoFace.qml"
        },
        "weather": {
            name: I18n.t("guide.bar.modules.weather", "Weather"),
            icon: "󰖐",
            defaultVariant: "default",
            styleKey: "weatherStyle",
            z: 10,
            aliases: [],
            groupable: true,
            defaultZone: "center",
            expandGroupCross: false,
            face: "faces/weather/WeatherFace.qml",
            variants: {
                "default": {
                    id: "default",
                    name: I18n.t("guide.bar.weather.style.name.default", "Default"),
                    desc: I18n.t("guide.bar.weather.style.default", "Weather icon with the current temperature"),
                    icon: "󰖐",
                    face: "faces/weather/WeatherFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: I18n.t("guide.bar.weather.style.name.christmas", "Christmas"),
                    desc: I18n.t("guide.bar.weather.style.christmas", "Frosted temperature with snowfall and a Santa hat"),
                    icon: "󰼶",
                    face: "faces/weather/WeatherFace.qml"
                }
            }
        },
        "prayer": {
            name: I18n.t("guide.bar.modules.prayer", "Prayer times"),
            icon: "󱠧",
            defaultVariant: "default",
            styleKey: "prayerStyle",
            accent: "teal",
            z: 11,
            aliases: [],
            groupable: true,
            defaultZone: "center",
            expandGroupCross: false,
            face: "faces/prayer/PrayerFace.qml",
            variants: {
                "default": {
                    id: "default",
                    name: I18n.t("guide.bar.prayer.style.name.default", "Default"),
                    desc: I18n.t("guide.bar.prayer.style.default", "Prayer icon with the next prayer name and countdown"),
                    icon: "󱠧",
                    face: "faces/prayer/PrayerFace.qml"
                },
                "minimal": {
                    id: "minimal",
                    name: I18n.t("guide.bar.prayer.style.name.minimal", "Minimal"),
                    desc: I18n.t("guide.bar.prayer.style.minimal", "Compact prayer icon with next prayer and countdown"),
                    icon: "󱠧",
                    face: "faces/prayer/PrayerFace.qml"
                }
            }
        },
        "sysmon": {
            name: I18n.t("guide.bar.modules.sysmon", "System monitor"),
            icon: "󰍛",
            defaultVariant: "wave",
            styleKey: "sysmonStyle",
            accent: "blue",
            z: 1,
            aliases: [],
            groupable: true,
            defaultZone: "right",
            expandGroupCross: true,
            face: "faces/sysmon/SysMonFace.qml",
            variants: {
                "wave": {
                    id: "wave",
                    name: I18n.t("guide.bar.sysmon.style.name.wave", "Wave"),
                    desc: I18n.t("guide.bar.sysmon.style.wave", "Rings filled with a liquid wave"),
                    icon: "󰍛",
                    face: "faces/sysmon/SysMonFace.qml"
                },
                "circle": {
                    id: "circle",
                    name: I18n.t("guide.bar.sysmon.style.name.circle", "Circle"),
                    desc: I18n.t("guide.bar.sysmon.style.circle", "Clean progress rings"),
                    icon: "󰍛",
                    face: "faces/sysmon/SysMonFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: I18n.t("guide.bar.sysmon.style.name.christmas", "Christmas"),
                    desc: I18n.t("guide.bar.sysmon.style.christmas", "Ornament rings with candy-cane progress"),
                    icon: "󰍛",
                    face: "faces/sysmon/SysMonFace.qml"
                }
            }
        },
        "wellbeing": {
            name: I18n.t("guide.bar.modules.wellbeing", "Wellbeing"),
            icon: "󰄉",
            defaultVariant: "pill",
            styleKey: "wellbeingStyle",
            accent: "teal",
            z: 1,
            aliases: [],
            groupable: true,
            defaultZone: "right",
            expandGroupCross: true,
            face: "faces/wellbeing/WellbeingFace.qml",
            variants: {
                "pill": {
                    id: "pill",
                    name: I18n.t("guide.bar.wellbeing.style.name.pill", "Pill"),
                    desc: I18n.t("guide.bar.wellbeing.style.pill", "Screen time with a progress line on a pill"),
                    icon: "󰄉",
                    face: "faces/wellbeing/WellbeingFace.qml"
                },
                "text": {
                    id: "text",
                    name: I18n.t("guide.bar.wellbeing.style.name.text", "Text"),
                    desc: I18n.t("guide.bar.wellbeing.style.text", "Screen time with a progress line, no background"),
                    icon: "󰄉",
                    face: "faces/wellbeing/WellbeingFace.qml"
                },
                "circle": {
                    id: "circle",
                    name: I18n.t("guide.bar.wellbeing.style.name.circle", "Circle"),
                    desc: I18n.t("guide.bar.wellbeing.style.circle", "Progress ring around the screen time icon"),
                    icon: "󰄉",
                    face: "faces/wellbeing/WellbeingFace.qml"
                },
                "wave": {
                    id: "wave",
                    name: I18n.t("guide.bar.wellbeing.style.name.wave", "Wave"),
                    desc: I18n.t("guide.bar.wellbeing.style.wave", "Wavy progress ring around the screen time icon"),
                    icon: "󰄉",
                    face: "faces/wellbeing/WellbeingFace.qml"
                }
            }
        },
        "kb": {
            name: I18n.t("guide.bar.modules.keyboard", "Keyboard"),
            icon: "󰌌",
            defaultVariant: "button",
            styleKey: "kbStyle",
            z: 1,
            aliases: [],
            groupable: true,
            defaultZone: "right",
            expandGroupCross: true,
            face: "faces/kb/KbFace.qml",
            variants: {
                "button": {
                    id: "button",
                    name: I18n.t("guide.bar.kb.style.name.button", "Button"),
                    desc: I18n.t("guide.bar.kb.style.button", "Interactive button pill with background"),
                    icon: "󰌌",
                    face: "faces/kb/KbFace.qml"
                },
                "text": {
                    id: "text",
                    name: I18n.t("guide.bar.kb.style.name.text", "Text"),
                    desc: I18n.t("guide.bar.kb.style.text", "Clean text and icon without background"),
                    icon: "󰌌",
                    face: "faces/kb/KbFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: I18n.t("guide.bar.kb.style.name.christmas", "Christmas"),
                    desc: I18n.t("guide.bar.kb.style.christmas", "Festive pill with a snow cap and holly"),
                    icon: "󰌌",
                    face: "faces/kb/KbFace.qml"
                }
            }
        },
        "wifi": {
            name: I18n.t("guide.bar.modules.network", "Network"),
            icon: "󰤨",
            defaultVariant: "button",
            styleKey: "wifiStyle",
            accent: "blue",
            z: 1,
            aliases: [],
            groupable: true,
            defaultZone: "right",
            expandGroupCross: true,
            face: "faces/wifi/WifiFace.qml",
            variants: {
                "button": {
                    id: "button",
                    name: I18n.t("guide.bar.wifi.style.name.button", "Button"),
                    desc: I18n.t("guide.bar.wifi.style.button", "Interactive button pill with background"),
                    icon: "󰤨",
                    face: "faces/wifi/WifiFace.qml"
                },
                "text": {
                    id: "text",
                    name: I18n.t("guide.bar.wifi.style.name.text", "Text"),
                    desc: I18n.t("guide.bar.wifi.style.text", "Clean text and icon without background"),
                    icon: "󰤨",
                    face: "faces/wifi/WifiFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: I18n.t("guide.bar.wifi.style.name.christmas", "Christmas"),
                    desc: I18n.t("guide.bar.wifi.style.christmas", "Festive pill with a snow cap and holly"),
                    icon: "󰤨",
                    face: "faces/wifi/WifiFace.qml"
                }
            }
        },
        "bt": {
            name: I18n.t("guide.bar.modules.bluetooth", "Bluetooth"),
            icon: "󰂲",
            defaultVariant: "button",
            styleKey: "btStyle",
            accent: "mauve",
            z: 1,
            aliases: [],
            groupable: true,
            defaultZone: "right",
            expandGroupCross: true,
            face: "faces/bt/BtFace.qml",
            variants: {
                "button": {
                    id: "button",
                    name: I18n.t("guide.bar.bt.style.name.button", "Button"),
                    desc: I18n.t("guide.bar.bt.style.button", "Interactive button pill with background"),
                    icon: "󰂲",
                    face: "faces/bt/BtFace.qml"
                },
                "text": {
                    id: "text",
                    name: I18n.t("guide.bar.bt.style.name.text", "Text"),
                    desc: I18n.t("guide.bar.bt.style.text", "Clean text and icon without background"),
                    icon: "󰂲",
                    face: "faces/bt/BtFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: I18n.t("guide.bar.bt.style.name.christmas", "Christmas"),
                    desc: I18n.t("guide.bar.bt.style.christmas", "Festive pill with a snow cap and holly"),
                    icon: "󰂲",
                    face: "faces/bt/BtFace.qml"
                }
            }
        },
        "vol": {
            name: I18n.t("guide.bar.modules.volume", "Volume"),
            icon: "󰕾",
            defaultVariant: "button",
            styleKey: "volStyle",
            accent: "mauve",
            z: 1,
            aliases: ["volume"],
            groupable: true,
            defaultZone: "right",
            expandGroupCross: true,
            face: "faces/vol/VolFace.qml",
            variants: {
                "button": {
                    id: "button",
                    name: I18n.t("guide.bar.vol.style.name.button", "Button"),
                    desc: I18n.t("guide.bar.vol.style.button", "Interactive button pill with background"),
                    icon: "󰕾",
                    face: "faces/vol/VolFace.qml"
                },
                "text": {
                    id: "text",
                    name: I18n.t("guide.bar.vol.style.name.text", "Text"),
                    desc: I18n.t("guide.bar.vol.style.text", "Clean text and icon without background"),
                    icon: "󰕾",
                    face: "faces/vol/VolFace.qml"
                },
                "circle": {
                    id: "circle",
                    name: I18n.t("guide.bar.vol.style.name.circle", "Circle"),
                    desc: I18n.t("guide.bar.vol.style.circle", "Progress ring around the speaker icon"),
                    icon: "󰕾",
                    face: "faces/vol/VolFace.qml"
                },
                "wave": {
                    id: "wave",
                    name: I18n.t("guide.bar.vol.style.name.wave", "Wave"),
                    desc: I18n.t("guide.bar.vol.style.wave", "Wavy progress ring around the speaker icon"),
                    icon: "󰕾",
                    face: "faces/vol/VolFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: I18n.t("guide.bar.vol.style.name.christmas", "Christmas"),
                    desc: I18n.t("guide.bar.vol.style.christmas", "Festive pill with a snow cap and holly"),
                    icon: "󰕾",
                    face: "faces/vol/VolFace.qml"
                }
            }
        },
        "mic": {
            name: I18n.t("guide.bar.modules.microphone", "Microphone"),
            icon: "󰍬",
            defaultVariant: "button",
            styleKey: "micStyle",
            accent: "mauve",
            z: 1,
            aliases: ["microphone"],
            groupable: true,
            defaultZone: "right",
            expandGroupCross: true,
            face: "faces/mic/MicFace.qml",
            variants: {
                "button": {
                    id: "button",
                    name: I18n.t("guide.bar.mic.style.name.button", "Button"),
                    desc: I18n.t("guide.bar.mic.style.button", "Interactive button pill with background"),
                    icon: "󰍬",
                    face: "faces/mic/MicFace.qml"
                },
                "text": {
                    id: "text",
                    name: I18n.t("guide.bar.mic.style.name.text", "Text"),
                    desc: I18n.t("guide.bar.mic.style.text", "Clean text and icon without background"),
                    icon: "󰍬",
                    face: "faces/mic/MicFace.qml"
                },
                "circle": {
                    id: "circle",
                    name: I18n.t("guide.bar.mic.style.name.circle", "Circle"),
                    desc: I18n.t("guide.bar.mic.style.circle", "Progress ring around the microphone icon"),
                    icon: "󰍬",
                    face: "faces/mic/MicFace.qml"
                },
                "wave": {
                    id: "wave",
                    name: I18n.t("guide.bar.mic.style.name.wave", "Wave"),
                    desc: I18n.t("guide.bar.mic.style.wave", "Wavy progress ring around the microphone icon"),
                    icon: "󰍬",
                    face: "faces/mic/MicFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: I18n.t("guide.bar.mic.style.name.christmas", "Christmas"),
                    desc: I18n.t("guide.bar.mic.style.christmas", "Festive pill with a snow cap and holly"),
                    icon: "󰍬",
                    face: "faces/mic/MicFace.qml"
                }
            }
        },
        "privacy": {
            name: I18n.t("guide.bar.modules.privacy", "Privacy indicator"),
            icon: "󰕧",
            defaultVariant: "icon",
            styleKey: "privacyStyle",
            accent: "green",
            z: 1,
            aliases: [],
            groupable: true,
            defaultZone: "right",
            expandGroupCross: true,
            face: "faces/privacy/PrivacyFace.qml",
            variants: {
                "icon": {
                    id: "icon",
                    name: I18n.t("guide.bar.privacy.style.name.icon", "Icon"),
                    desc: I18n.t("guide.bar.privacy.style.icon", "Plain icons without background"),
                    icon: "󰕧",
                    face: "faces/privacy/PrivacyFace.qml"
                },
                "button": {
                    id: "button",
                    name: I18n.t("guide.bar.privacy.style.name.button", "Button"),
                    desc: I18n.t("guide.bar.privacy.style.button", "Separate filled button for each device"),
                    icon: "󰍬",
                    face: "faces/privacy/PrivacyFace.qml"
                },
                "pill": {
                    id: "pill",
                    name: I18n.t("guide.bar.privacy.style.name.pill", "Pill"),
                    desc: I18n.t("guide.bar.privacy.style.pill", "Both icons in one filled pill"),
                    icon: "󰔟",
                    face: "faces/privacy/PrivacyFace.qml"
                }
            }
        },
        "bat": {
            name: I18n.t("guide.bar.modules.battery", "Battery"),
            icon: "󰁹",
            defaultVariant: "classic",
            styleKey: "batStyle",
            accent: "teal",
            z: 1,
            aliases: ["battery"],
            groupable: true,
            defaultZone: "right",
            expandGroupCross: true,
            face: "faces/bat/BatFace.qml",
            variants: {
                "classic": {
                    id: "classic",
                    name: I18n.t("guide.bar.bat.style.name.classic", "Classic"),
                    desc: I18n.t("guide.bar.bat.style.classic", "Pill with gradient wave fill"),
                    icon: "󰁹",
                    face: "faces/bat/BatFace.qml"
                },
                "minimal": {
                    id: "minimal",
                    name: I18n.t("guide.bar.bat.style.name.minimal", "Minimal"),
                    desc: I18n.t("guide.bar.bat.style.minimal", "iOS/Android capsule with cap"),
                    icon: "󰂄",
                    face: "faces/bat/BatFace.qml"
                },
                "text": {
                    id: "text",
                    name: I18n.t("guide.bar.bat.style.name.text", "Text"),
                    desc: I18n.t("guide.bar.bat.style.text", "Clean text and icon without background"),
                    icon: "󰁹",
                    face: "faces/bat/BatFace.qml"
                },
                "button": {
                    id: "button",
                    name: I18n.t("guide.bar.bat.style.name.button", "Button"),
                    desc: I18n.t("guide.bar.bat.style.button", "Interactive button pill with background"),
                    icon: "󰂄",
                    face: "faces/bat/BatFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: I18n.t("guide.bar.bat.style.name.christmas", "Christmas"),
                    desc: I18n.t("guide.bar.bat.style.christmas", "Candy-cane battery with a snow cap"),
                    icon: "󰁹",
                    face: "faces/bat/BatFace.qml"
                }
            }
        }
    })

    function styleKeyFor(moduleId) {
        let norm = normalizeId(moduleId);
        let t = types[norm];
        return (t && t.styleKey) ? t.styleKey : "";
    }

    function defaultAccent(moduleId) {
        let t = types[normalizeId(moduleId)];
        return (t && t.accent) ? t.accent : "";
    }

    function getModuleVariant(moduleId) {
        let norm = normalizeId(moduleId);
        let t = types[norm];
        let sk = styleKeyFor(norm);
        let bs = (Config.rawSettings && Config.rawSettings.bar) ? Config.rawSettings.bar : {};
        if (sk && bs[sk]) return bs[sk];
        if (t && t.pluginId) {
            let saved = bs.moduleStyles ? bs.moduleStyles[norm] : "";
            if (saved && t.variants && t.variants[saved]) return saved;
        }
        return t ? (t.defaultVariant || "default") : "default";
    }

    function faceFile(moduleId, variant) {
        let norm = normalizeId(moduleId);
        let t = types[norm];
        if (!t) return "";

        let vKey = (variant !== undefined && variant !== null && variant !== "") ? variant : getModuleVariant(norm);
        let v = (t.variants && t.variants[vKey]) ? t.variants[vKey] : null;

        let file = t.pluginId ? ((v && v.face) || t.face) : (t.face || (v ? v.face : ""));
        return file ? Qt.resolvedUrl(file) : "";
    }

    function variantFaceFile(moduleId, variant) {
        let norm = normalizeId(moduleId);
        let t = types[norm];
        if (!t || !t.variants) return faceFile(norm, variant);
        let vKey = variant || getModuleVariant(norm);
        let v = t.variants[vKey] || t.variants[t.defaultVariant];
        if (!v || !v.face) return "";
        return Qt.resolvedUrl(v.face);
    }

    function moduleIds() {
        return Object.keys(types);
    }

    function moduleList() {
        return Object.keys(types).map(k => Object.assign({ id: k }, types[k]));
    }

    function variantList(moduleId) {
        let norm = normalizeId(moduleId);
        let t = types[norm];
        if (!t || !t.variants) return [];
        return Object.keys(t.variants).map(k => Object.assign({ id: k }, t.variants[k]));
    }

    function defaultVariant(moduleId) {
        let norm = normalizeId(moduleId);
        let t = types[norm];
        return t ? (t.defaultVariant || "default") : "default";
    }

    function moduleZ(moduleId) {
        let norm = normalizeId(moduleId);
        let t = types[norm];
        return (t && t.z !== undefined) ? t.z : 1;
    }

    function registerModule(moduleId, def) {
        if (!moduleId || !def) return;
        let updated = Object.assign({}, pluginTypes);
        updated[moduleId] = def;
        pluginTypes = updated;
        if (pluginIds.indexOf(moduleId) === -1) pluginIds = pluginIds.concat([moduleId]);
    }

    function unregisterModule(moduleId) {
        if (!pluginTypes[moduleId]) return;
        pluginIds = pluginIds.filter(id => id !== moduleId);
        let updated = Object.assign({}, pluginTypes);
        delete updated[moduleId];
        pluginTypes = updated;
    }

    function isPluginModule(moduleId) {
        return String(moduleId).indexOf("p:") === 0;
    }

    function applyFace(loader, moduleId, url, props) {
        let pluginProps = PluginManager.faceProps(moduleId);
        if (!pluginProps || String(url) === "") {
            loader.source = "";
            return;
        }
        loader.setSource(url, Object.assign(pluginProps, props));
    }

    readonly property var menuItemIds: ["settings", "launcher", "nightlight", "caffeine", "shuffle", "colorpicker", "clipboard"]

    property var pluginMenuItems: ({})

    function registerMenuItem(key, def) {
        if (!key || !def) return;
        let updated = Object.assign({}, pluginMenuItems);
        updated[key] = def;
        pluginMenuItems = updated;
    }

    function unregisterMenuItem(key) {
        if (!pluginMenuItems[key]) return;
        let updated = Object.assign({}, pluginMenuItems);
        delete updated[key];
        pluginMenuItems = updated;
    }

    function pluginMenuItemList() {
        return Object.keys(pluginMenuItems).map(key => ({
            id: key,
            icon: pluginMenuItems[key].icon,
            label: pluginMenuItems[key].name + " (" + pluginMenuItems[key].pluginName + ")"
        }));
    }

    function menuItemIcon(id) {
        if (pluginMenuItems[id]) return pluginMenuItems[id].icon;
        if (id === "settings") return "󰒓";
        if (id === "launcher") return "󰍉";
        if (id === "nightlight") return "󰖔";
        if (id === "caffeine") return "󰅶";
        if (id === "shuffle") return "󰒝";
        if (id === "colorpicker") return "󰈋";
        if (id === "clipboard") return "󰆒";
        return "";
    }

    function menuItemsFromSettings(bs) {
        let res = [];
        if (bs && Array.isArray(bs.menuItems)) {
            res = bs.menuItems.filter((id, i, arr) => (menuItemIds.indexOf(id) !== -1 || pluginMenuItems[id] !== undefined) && arr.indexOf(id) === i);
        } else {
            if (!bs || bs.menuShowSettings !== false) res.push("settings");
            if (!bs || bs.menuShowLauncher !== false) res.push("launcher");
            if (bs && bs.menuShowNightLight === true) res.push("nightlight");
            if (bs && bs.menuShowCaffeine === true) res.push("caffeine");
        }
        return res.length > 0 ? res : ["settings"];
    }
}
