import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../reusables"
import "../../../"
import "../calendar"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent
    clip: true
    LayoutMirroring.enabled: I18n.rtl
    LayoutMirroring.childrenInherit: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    property real minWidth: 320
    property real minHeight: 210
    property real maxWidth: 760
    property real maxHeight: 480
    property real minAspect: 1.5
    property real maxAspect: 2.4

    readonly property real k: Math.max(0.6, Math.min(1.8, Math.min(root.width / 400, root.height / 260)))
    function u(v) { return v * root.k; }

    property var weatherData: Weather.data
    property bool isLoading: Weather.isLoading || !Weather.isReady

    readonly property var todayData: root.weatherData && Array.isArray(root.weatherData.forecast) && root.weatherData.forecast.length > 0 ? root.weatherData.forecast[0] : null
    readonly property color accentColor: ThemeBackend.mauve
    readonly property real chipRadius: Math.min(root.u(12), Math.max(root.u(5), ThemeBackend.borderRadius))
    readonly property real cardRadius: ThemeBackend.borderRadius

    readonly property string place: {
        if (root.previewMode) return "";
        if (Location.city && Location.city !== "") return Location.city;
        if (root.weatherData && root.weatherData.city) return root.weatherData.city;
        return "";
    }

    property var hourlyList: []
    readonly property int slotCount: Math.max(3, Math.min(root.hourlyList.length + 1, Math.floor((root.width / root.k - 28) / 58)))

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode
    readonly property real christmasU: Math.max(0.55, Math.min(root.width, root.height) / 170)

    function degrees(v) {
        let n = parseFloat(v);
        return isNaN(n) ? "--°" : Math.round(n) + "°";
    }

    function hourOf(timeStr) {
        let str = String(timeStr || "").trim();
        if (str.indexOf(":") !== -1) return parseInt(str.split(":")[0], 10);
        let n = parseInt(str, 10);
        return n >= 100 ? Math.floor(n / 100) : n;
    }

    function formatHour(timeStr) {
        if (!timeStr) return "";
        let str = String(timeStr).trim();
        if (str.toLowerCase().indexOf("am") !== -1 || str.toLowerCase().indexOf("pm") !== -1) return str;
        let hour = root.hourOf(str);
        if (isNaN(hour)) return str;
        if (DateTime.is12Hour) {
            let h12 = hour % 12;
            return (h12 === 0 ? 12 : h12) + (hour >= 12 ? "PM" : "AM");
        }
        return (hour < 10 ? "0" + hour : hour) + ":00";
    }

    function updateForecastData() {
        let days = root.weatherData && Array.isArray(root.weatherData.forecast) ? root.weatherData.forecast : [];
        let ch = DateTime.now.getHours();
        let list = [];
        for (let d = 0; d < days.length && list.length < 12; d++) {
            let hourly = (days[d] && days[d].hourly) || [];
            for (let i = 0; i < hourly.length; i++) {
                if (d > 0 || root.hourOf(hourly[i].time) > ch) list.push(hourly[i]);
            }
        }
        root.hourlyList = list.slice(0, 12);
    }

    onWeatherDataChanged: updateForecastData()

    Connections {
        target: DateTime
        function onHourChanged() {
            root.updateForecastData();
        }
    }

    component StatRow: RowLayout {
        id: statRow
        property string glyph: ""
        property string label: ""
        property string value: ""
        Layout.fillWidth: true
        spacing: root.u(8)

        Rectangle {
            implicitWidth: root.u(22)
            implicitHeight: root.u(22)
            radius: width / 2
            color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)

            Text {
                anchors.centerIn: parent
                text: statRow.glyph
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.u(12)
                color: ThemeBackend.subtext1
            }
        }

        Text {
            Layout.fillWidth: true
            text: statRow.label
            elide: Text.ElideRight
            color: ThemeBackend.overlay1
            font.family: ThemeBackend.fontFamily
            font.pixelSize: Math.max(8, root.u(11))
        }

        Text {
            text: statRow.value
            color: ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.pixelSize: Math.max(8, root.u(12.5))
            font.weight: Font.Bold
        }
    }

    Rectangle {
        anchors.fill: parent
        color: (ThemeBackend.liquidGlass && widgetBgBlur.active) ? "transparent" : Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * root.surfaceOpacity)
        radius: root.cardRadius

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
            enabled: false
            sourceComponent: Component {
                Rectangle {
                    anchors.fill: parent
                    radius: root.cardRadius
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: Qt.rgba(Festive.blue.r, Festive.blue.g, Festive.blue.b, 0.07) }
                        GradientStop { position: 1.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.06) }
                    }
                }
            }
        }
    }

    Loader {
        active: root.isLoading
        anchors.centerIn: parent
        width: root.u(48)
        height: width
        sourceComponent: LoaderIcon {
            anchors.fill: parent
            accentColor: ThemeBackend.mauve
            running: root.isLoading
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.u(16)
        spacing: root.u(12)
        visible: !root.isLoading

        RowLayout {
            id: topRow
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: root.u(16)

            Item {
                id: hero
                readonly property real s: Math.min(topRow.height, root.u(112))
                Layout.fillHeight: true
                Layout.preferredWidth: hero.s * 1.84 + root.u(4)

                CalendarCookie {
                    id: iconCookie
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: hero.s
                    height: hero.s
                    color: root.accentColor

                    Text {
                        anchors.centerIn: parent
                        text: Weather.currentIcon
                        color: ThemeBackend.base
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: hero.s * 0.44
                    }
                }

                CalendarCookie {
                    id: tempCookie
                    anchors.left: iconCookie.right
                    anchors.leftMargin: root.u(4)
                    anchors.top: iconCookie.top
                    width: hero.s * 0.72
                    height: width
                    color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)
                    shape: Qt.vector4d(8, 0.07, 1, 1)

                    Text {
                        anchors.centerIn: parent
                        width: parent.width * 0.78
                        horizontalAlignment: Text.AlignHCenter
                        text: root.degrees(Weather.currentTemp)
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: hero.s * 0.32
                        font.weight: Font.Black
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 8
                    }
                }

                CalendarCookie {
                    visible: root.todayData !== null && root.todayData.feels_like !== undefined
                    anchors.horizontalCenter: tempCookie.right
                    anchors.horizontalCenterOffset: -hero.s * 0.08
                    anchors.verticalCenter: tempCookie.bottom
                    anchors.verticalCenterOffset: -hero.s * 0.02
                    width: hero.s * 0.4
                    height: width
                    color: root.accentColor
                    shape: Qt.vector4d(5, 0.1, 1, 1)

                    Column {
                        anchors.centerIn: parent

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: String.fromCodePoint(0xF050F)
                            color: Qt.alpha(ThemeBackend.base, 0.7)
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: Math.max(8, hero.s * 0.1)
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.todayData ? root.degrees(root.todayData.feels_like) : ""
                            color: ThemeBackend.base
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(8, hero.s * 0.11)
                            font.weight: Font.Black
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: root.todayData && root.todayData.desc ? root.todayData.desc : ""
                    visible: text !== ""
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Math.max(8, root.u(17))
                    font.weight: Font.Black
                    lineHeight: 0.9
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: root.u(3)
                    visible: root.place !== ""
                    spacing: root.u(4)

                    Text {
                        text: String.fromCodePoint(0xF034E)
                        color: ThemeBackend.overlay1
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: Math.max(8, root.u(12))
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.place
                        elide: Text.ElideRight
                        color: ThemeBackend.subtext1
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Math.max(8, root.u(11))
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.todayData !== null
                    spacing: root.u(6)

                    StatRow {
                        glyph: String.fromCodePoint(0xF059D)
                        label: I18n.t("calendar.weather.wind")
                        value: root.todayData ? root.todayData.wind + " " + (Weather.unit === "imperial" ? I18n.t("widgets.weather.mph", "mph") : I18n.t("widgets.weather.kmh", "km/h")) : ""
                    }

                    StatRow {
                        glyph: String.fromCodePoint(0xF058E)
                        label: I18n.t("calendar.weather.humid")
                        value: root.todayData ? root.todayData.humidity + "%" : ""
                    }

                    StatRow {
                        glyph: String.fromCodePoint(0xF054A)
                        label: I18n.t("calendar.weather.rain")
                        value: root.todayData ? root.todayData.pop + "%" : ""
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: root.u(64)
            spacing: root.u(4)

            Repeater {
                model: Math.min(root.slotCount, root.hourlyList.length + 1)

                Rectangle {
                    id: slotRect
                    required property int index
                    readonly property bool isNow: index === 0
                    readonly property var entry: (!isNow && (index - 1) < root.hourlyList.length) ? root.hourlyList[index - 1] : null
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    radius: root.chipRadius
                    color: slotRect.isNow ? root.accentColor : Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity * 0.45)

                    Column {
                        anchors.centerIn: parent
                        spacing: root.u(1)

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: slotRect.isNow ? I18n.t("widgets.weather.now", "Now") : (slotRect.entry ? root.formatHour(slotRect.entry.time) : "")
                            color: slotRect.isNow ? Qt.alpha(ThemeBackend.base, 0.7) : ThemeBackend.overlay1
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(8, root.u(10))
                            font.weight: Font.Black
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: slotRect.isNow ? (Weather.currentIcon || "") : (slotRect.entry && slotRect.entry.icon ? slotRect.entry.icon : "")
                            color: slotRect.isNow ? ThemeBackend.base : (slotRect.entry && slotRect.entry.hex && slotRect.entry.hex.length === 7 ? slotRect.entry.hex : root.accentColor)
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.u(18)
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: slotRect.isNow ? root.degrees(Weather.currentTemp) : (slotRect.entry ? root.degrees(slotRect.entry.temp) : "--°")
                            color: slotRect.isNow ? ThemeBackend.base : ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(8, root.u(13))
                            font.weight: Font.Bold
                        }
                    }
                }
            }
        }
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        enabled: false
        z: 5
        sourceComponent: Component {
            Item {
                anchors.fill: parent
                enabled: false

                WidgetSnowCap {
                    u: root.christmasU
                    radius: root.cardRadius
                    seed: 711
                    showIcicles: true
                    showBottomDrift: true
                    driftScale: 0.85
                }

                WidgetGarland {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    u: root.christmasU
                    running: root.christmasRunning
                    inset: Math.max(root.cardRadius * 0.85, 18 * root.christmasU)
                    seed: 713
                    bulbScale: 0.7
                }

                WidgetSnowDrift {
                    u: root.christmasU
                    running: root.christmasRunning
                    count: 4
                    seed: 719
                    maxOpacity: 0.24
                    minFaceSize: 120
                }

                FestiveHolly {
                    u: Math.max(0.5, root.christmasU * 0.7)
                    leafColor: Festive.green
                    berryColor: Festive.red
                    mirrored: false
                    x: Math.max(4, root.cardRadius * 0.35)
                    y: 2 * root.christmasU
                }

                FestiveHolly {
                    u: Math.max(0.5, root.christmasU * 0.7)
                    leafColor: Festive.green
                    berryColor: Festive.red
                    mirrored: true
                    x: parent.width - width - Math.max(4, root.cardRadius * 0.35)
                    y: 2 * root.christmasU
                }
            }
        }
    }
}
