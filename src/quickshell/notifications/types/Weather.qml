import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../../"
import "../../reusables"
import "../"
import "../weather"

Notification {
    id: faceRoot
    styleType: "weather"
    materialIconFrame: false

    function iconValue() {
        var n = delegateWrapper ? delegateWrapper.realNotif : null;
        var parts = [];
        if (model) {
            parts.push(model.image, model.imagePath, model.iconPath, model.icon);
        }
        if (n) {
            parts.push(n.image, n.imagePath, n.appIcon);
        }
        for (var i = 0; i < parts.length; i++) {
            var p = parts[i];
            if (p === undefined || p === null) continue;
            var str = p.toString();
            var m = /weather-kind-([a-z_]+)/.exec(str);
            if (m) return m[1];
        }
        return "";
    }

    readonly property string kind: iconValue()
    readonly property bool hasKind: kind !== ""
    readonly property bool isGov: kind === "gov" || kind.indexOf("gov_") === 0
    readonly property string severity: kind.indexOf("gov_extreme") === 0 ? "extreme" : kind.indexOf("gov_severe") === 0 ? "severe" : "moderate"

    function kindAccent() {
        if (!hasKind) return ThemeBackend.peach;
        if (isGov) return severity === "extreme" ? ThemeBackend.red : severity === "severe" ? ThemeBackend.peach : ThemeBackend.yellow;
        switch (kind) {
        case "rain_soon": case "heavy_rain": case "daily_rain": return ThemeBackend.blue;
        case "thunderstorm": case "daily_storm": case "uv": case "daily_clear": return ThemeBackend.yellow;
        case "snow_soon": case "heavy_snow": case "daily_snow": case "ice": case "cold": case "temp_drop": return ThemeBackend.sapphire;
        case "fog": case "daily_fog": case "wind": case "daily_cloudy": return ThemeBackend.teal;
        case "hot": case "temp_rise": return ThemeBackend.peach;
        case "air_quality": return ThemeBackend.mauve;
        }
        return ThemeBackend.peach;
    }

    fullSummary: model ? (model.summary || I18n.t("notifications.types.weather.fallback_summary")) : ""
    fullBody: model ? (model.body || I18n.t("notifications.types.weather.fallback_body")) : ""
    accentColor: kindAccent()
    iconFullBleed: hasKind
    decorOverFile: isChristmas ? "WeatherChristmasOver.qml" : ""

    bgContent: [
        WeatherCardBackground {
            anchors.fill: parent
            visible: faceRoot.hasKind
            kind: faceRoot.kind
            radius: faceRoot.cardRadius
            surface: faceRoot.cardSurface
            mirror: I18n.rtl
        }
    ]

    iconArea: [
        Item {
            anchors.fill: parent

            WeatherIllustration {
                anchors.fill: parent
                visible: faceRoot.hasKind && !faceRoot.isMaterial
                kind: faceRoot.kind
                radius: Math.max(0, parent.parent.radius)
            }

            Loader {
                id: materialTileLoader
                anchors.fill: parent
                active: faceRoot.hasKind && faceRoot.isMaterial
                visible: active
                onActiveChanged: if (active) setSource(Qt.resolvedUrl("../styles/WeatherMaterialTile.qml"), { kind: faceRoot.kind })
                Component.onCompleted: if (active) setSource(Qt.resolvedUrl("../styles/WeatherMaterialTile.qml"), { kind: faceRoot.kind })
            }

            Binding {
                target: materialTileLoader.item
                property: "kind"
                value: faceRoot.kind
                when: materialTileLoader.item !== null
            }

            Text {
                anchors.centerIn: parent
                visible: !faceRoot.hasKind
                text: "󰖕"
                font.family: ThemeBackend.iconFont
                font.pixelSize: s(24)
                color: faceRoot.accentColor
            }
        }
    ]

    headerArea: [
        Text {
            Layout.fillWidth: true
            horizontalAlignment: I18n.textAlignment
            text: I18n.t("notifications.types.weather.title", "Weather")
            font.family: ThemeBackend.fontFamily
            font.weight: Font.Bold
            font.pixelSize: s(11)
            color: faceRoot.bodyText
            elide: Text.ElideRight
        }
    ]
}
