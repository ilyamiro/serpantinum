import QtQuick
import "../../"

QtObject {
    readonly property string temperature: Weather.currentTempFormatted
    readonly property string icon: Weather.currentIcon
    readonly property int code: Weather.currentCode
    readonly property bool ready: Weather.isReady
    readonly property bool loading: Weather.isLoading
    readonly property var data: Weather.data
    readonly property var forecast: Weather.forecast
    readonly property string condition: {
        let c = Weather.currentCode;
        if (Weather.data && Weather.data.offline === true) return I18n.t("weather.desc.offline", "Offline");
        if (c === 0) return Weather.currentIsDay === 1 ? I18n.t("weather.desc.sunny", "Sunny") : I18n.t("weather.desc.clear", "Clear");
        if (c >= 1 && c <= 3) return I18n.t("weather.desc.cloudy", "Cloudy");
        if (c === 45 || c === 48) return I18n.t("weather.desc.mist", "Mist");
        if ((c >= 51 && c <= 67) || (c >= 80 && c <= 82)) return I18n.t("weather.desc.rainy", "Rainy");
        if ((c >= 71 && c <= 77) || c === 85 || c === 86) return I18n.t("weather.desc.snow", "Snow");
        if (c >= 95 && c <= 99) return I18n.t("weather.desc.storm", "Storm");
        return I18n.t("weather.desc.unknown", "Unknown");
    }

    function refresh() {
        Weather.refresh();
    }
}
