import QtQuick
import "../../"

QtObject {
    readonly property real latitude: Location.latitude
    readonly property real longitude: Location.longitude
    readonly property string city: Location.city
    readonly property string region: Location.region
    readonly property string country: Location.countryName
    readonly property string timezone: Location.timezone
}
