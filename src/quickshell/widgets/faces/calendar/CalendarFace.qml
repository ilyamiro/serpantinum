import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../reusables"
import "../../../"

Item {
    id: root
    anchors.fill: parent
    LayoutMirroring.enabled: I18n.rtl
    LayoutMirroring.childrenInherit: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    property real minWidth: 220
    property real minHeight: 220
    property real maxWidth: 560
    property real maxHeight: 600
    property real minAspect: 0.6
    property real maxAspect: 1.6

    readonly property real k: Math.max(0.6, Math.min(1.8, Math.min(root.width / 280, root.height / 300)))
    function u(v) { return v * root.k; }

    readonly property string dateKey: Qt.formatDate(DateTime.now, "yyyy-MM-dd")
    readonly property var today: {
        let p = root.dateKey.split("-");
        return new Date(parseInt(p[0]), parseInt(p[1]) - 1, parseInt(p[2]));
    }
    readonly property var loc: Qt.locale(I18n.qtLocaleName)

    readonly property string monthYear: {
        let m = root.loc.standaloneMonthName(root.today.getMonth(), Locale.ShortFormat);
        return m.charAt(0).toUpperCase() + m.slice(1) + " " + root.today.getFullYear();
    }

    readonly property int dayOfYear: Math.round((root.today - new Date(root.today.getFullYear(), 0, 1)) / 86400000) + 1
    readonly property int daysInYear: Math.round((new Date(root.today.getFullYear() + 1, 0, 1) - new Date(root.today.getFullYear(), 0, 1)) / 86400000)

    readonly property var dayLabels: [I18n.t("calendar.days.mo"), I18n.t("calendar.days.tu"), I18n.t("calendar.days.we"), I18n.t("calendar.days.th"), I18n.t("calendar.days.fr"), I18n.t("calendar.days.sa"), I18n.t("calendar.days.su")]

    readonly property var week: {
        let offset = (root.today.getDay() + 6) % 7;
        let days = [];
        for (let i = 0; i < 7; i++) {
            let d = new Date(root.today.getFullYear(), root.today.getMonth(), root.today.getDate() - offset + i);
            days.push({ day: d.getDate(), label: root.dayLabels[i], isToday: i === offset, isCurrentMonth: d.getMonth() === root.today.getMonth() });
        }
        return days;
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * root.surfaceOpacity)
        radius: ThemeBackend.borderRadius

        WallpaperBlur {
            z: -1
            opacity: root.surfaceOpacity
            anchors.fill: parent
            radius: parent.radius
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.u(16)
        spacing: root.u(6)

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Column {
                anchors.centerIn: parent
                spacing: root.u(8)

                Item {
                    id: dateShape
                    anchors.horizontalCenter: parent.horizontalCenter
                    readonly property real diameter: root.u(124)
                    width: diameter
                    height: diameter

                    ShaderEffect {
                        anchors.centerIn: parent
                        width: dateShape.diameter / 0.72
                        height: width
                        opacity: 0.18
                        property vector2d itemSize: Qt.vector2d(width, height)
                        property color accentColor: ThemeBackend.mauve
                        property vector4d cfg1: Qt.vector4d(10, 0.055, 1, 1)
                        property vector4d cfg2: Qt.vector4d(10, 0.055, 1, 1)
                        property vector4d params: Qt.vector4d(0, 0, 0, 0)
                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/loader_blob.frag.qsb"
                    }

                    Text {
                        anchors.centerIn: parent
                        text: root.today.getDate()
                        color: ThemeBackend.mauve
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.u(72)
                        font.weight: Font.Black
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.monthYear
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Math.max(8, root.u(11))
                    font.weight: Font.Medium
                }
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: I18n.t("widgets.calendarFace.dayOfYear", { day: root.dayOfYear, total: root.daysInYear })
            color: ThemeBackend.overlay1
            font.family: ThemeBackend.fontFamily
            font.pixelSize: Math.max(8, root.u(10))
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: root.u(3)

            Repeater {
                model: root.week

                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: root.u(50)
                    radius: Math.min(root.u(12), Math.max(root.u(5), ThemeBackend.borderRadius))
                    color: modelData.isToday ? ThemeBackend.mauve : "transparent"

                    Column {
                        anchors.centerIn: parent
                        spacing: root.u(3)

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.label
                            color: modelData.isToday ? Qt.alpha(ThemeBackend.base, 0.7) : ThemeBackend.overlay0
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(8, root.u(10))
                            font.weight: Font.Black
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.day
                            color: modelData.isToday ? ThemeBackend.base : (modelData.isCurrentMonth ? ThemeBackend.text : ThemeBackend.subtext0)
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(8, root.u(15))
                            font.weight: Font.Bold
                        }
                    }
                }
            }
        }
    }
}
