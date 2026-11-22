import QtQuick
import "../../"

QtObject {
    readonly property var model: NotificationManager.globalNotificationHistory
    readonly property int count: model.count
    readonly property var list: {
        let items = [];
        for (let i = 0; i < count; i++) items.push(model.get(i));
        return items;
    }
    readonly property bool dnd: !!(Config.rawSettings && Config.rawSettings.notifications && Config.rawSettings.notifications.dnd === true)

    function setDnd(enabled) {
        let n = Config.getSetting("notifications", {});
        n.dnd = !!enabled;
        Config.setSetting("notifications", n);
    }

    function clear() {
        NotificationManager.clearNotifications();
    }
}
