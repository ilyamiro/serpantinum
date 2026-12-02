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
    readonly property color accentColor: (Weather.currentHex && Weather.currentHex.length === 7) ? Weather.currentHex : ThemeBackend.mauve
    readonly property real chipRadius: Math.min(root.u(12), Math.max(root.u(5), ThemeBackend.borderRadius))
    readonly property real cardRadius: ThemeBackend.borderRadius

    readonly property string place: {
        if (Location.city && Location.city !== "") return Location.city;
        if (root.weatherData && root.weatherData.city) return root.weatherData.city;
        return "";
    }

    property var hourlyList: []
    readonly property int slotCount: Math.max(3, Math.min(root.hourlyList.length + 1, Math.floor((root.width / root.k - 28) / 58)))
    readonly property var slots: [{ now: true, icon: Weather.currentIcon, hex: Weather.currentHex, temp: Weather.currentTemp }].concat(root.hourlyList.slice(0, root.slotCount - 1))

    readonly property bool christmasRunning: Festive.decorations && root.visible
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
            implicitWidth: root.u(24)
            implicitHeight: root.u(24)
            radius: width / 2
            color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)

            Text {
                anchors.centerIn: parent
                text: statRow.glyph
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.u(13)
                color: ThemeBackend.subtext1
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Text {
                Layout.fillWidth: true
                text: statRow.label
                elide: Text.ElideRight
                color: ThemeBackend.overlay1
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Math.max(8, root.u(10))
            }

            Text {
                Layout.fillWidth: true
                text: statRow.value
                elide: Text.ElideRight
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Math.max(8, root.u(13))
                font.weight: Font.Bold
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * root.surfaceOpacity)
        radius: root.cardRadius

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

    LoaderIcon {
        anchors.centerIn: parent
        width: root.u(48)
        height: width
        accentColor: ThemeBackend.mauve
        running: root.isLoading
        visible: root.isLoading
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.u(16)
        spacing: root.u(10)
        visible: !root.isLoading

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            spacing: root.u(14)

            CalendarCookie {
                Layout.preferredWidth: root.u(104)
                Layout.preferredHeight: root.u(104)
                Layout.alignment: Qt.AlignVCenter
                color: root.accentColor

                Text {
                    anchors.centerIn: parent
                    text: Weather.currentIcon
                    color: ThemeBackend.base
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.u(48)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.alignment: Qt.AlignVCenter
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.u(8)

                    Text {
                        Layout.alignment: Qt.AlignBaseline
                        text: root.degrees(Weather.currentTemp)
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.u(50)
                        font.weight: Font.Black
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignBaseline
                        visible: root.todayData !== null && root.todayData.feels_like !== undefined
                        text: root.todayData ? String.fromCodePoint(0xF050F) + root.degrees(root.todayData.feels_like) : ""
                        elide: Text.ElideRight
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Math.max(8, root.u(18))
                        font.weight: Font.Bold
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.todayData && root.todayData.desc ? root.todayData.desc : ""
                    visible: text !== ""
                    elide: Text.ElideRight
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Math.max(8, root.u(14))
                    font.weight: Font.Bold
                }
            }

            ColumnLayout {
                Layout.preferredWidth: root.u(112)
                Layout.maximumWidth: root.u(112)
                Layout.fillHeight: false
                Layout.alignment: Qt.AlignVCenter
                spacing: root.u(10)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.u(6)
                    visible: root.place !== ""

                    Text {
                        text: String.fromCodePoint(0xF034E)
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: Math.max(8, root.u(13))
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.place
                        elide: Text.ElideRight
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Math.max(8, root.u(12))
                        font.weight: Font.Medium
                    }
                }

                StatRow {
                    visible: root.todayData !== null
                    glyph: String.fromCodePoint(0xF059D)
                    label: I18n.t("calendar.weather.wind")
                    value: root.todayData ? root.todayData.wind + " " + (Weather.unit === "imperial" ? I18n.t("widgets.weather.mph", "mph") : I18n.t("widgets.weather.kmh", "km/h")) : ""
                }

                StatRow {
                    visible: root.todayData !== null
                    glyph: String.fromCodePoint(0xF058E)
                    label: I18n.t("calendar.weather.humid")
                    value: root.todayData ? root.todayData.humidity + "%" : ""
                }

                StatRow {
                    visible: root.todayData !== null
                    glyph: String.fromCodePoint(0xF054A)
                    label: I18n.t("calendar.weather.rain")
                    value: root.todayData ? root.todayData.pop + "%" : ""
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: root.u(4)

            Repeater {
                model: root.slots

                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: root.u(68)
                    Layout.alignment: Qt.AlignBottom
                    radius: root.chipRadius
                    color: modelData.now ? root.accentColor : "transparent"

                    Column {
                        anchors.centerIn: parent
                        spacing: root.u(2)

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.now ? I18n.t("widgets.weather.now", "Now") : root.formatHour(modelData.time)
                            color: modelData.now ? Qt.alpha(ThemeBackend.base, 0.7) : ThemeBackend.overlay0
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(8, root.u(10))
                            font.weight: Font.Black
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.icon || ""
                            color: modelData.now ? ThemeBackend.base : (modelData.hex && modelData.hex.length === 7 ? modelData.hex : root.accentColor)
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.u(18)
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.degrees(modelData.temp)
                            color: modelData.now ? ThemeBackend.base : ThemeBackend.text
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
