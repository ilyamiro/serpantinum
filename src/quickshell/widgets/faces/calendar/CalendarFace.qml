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

    readonly property real chipRadius: Math.min(root.u(12), Math.max(root.u(5), ThemeBackend.borderRadius))
    readonly property string weekday: root.loc.standaloneDayName(root.today.getDay(), Locale.LongFormat).toUpperCase()

    readonly property string monthName: {
        let m = root.loc.standaloneMonthName(root.today.getMonth(), Locale.LongFormat);
        return m.charAt(0).toUpperCase() + m.slice(1);
    }

    readonly property int weekNumber: {
        let d = new Date(root.today.getFullYear(), root.today.getMonth(), root.today.getDate() + 3 - (root.today.getDay() + 6) % 7);
        let jan4 = new Date(d.getFullYear(), 0, 4);
        return 1 + Math.round(((d - jan4) / 86400000 - 3 + (jan4.getDay() + 6) % 7) / 7);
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

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: root.u(16)

            CalendarCookie {
                Layout.preferredWidth: root.u(112)
                Layout.preferredHeight: root.u(112)
                Layout.leftMargin: root.u(8)
                Layout.alignment: Qt.AlignVCenter
                shapeOpacity: 0.18

                Text {
                    anchors.centerIn: parent
                    text: root.today.getDate()
                    color: ThemeBackend.mauve
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.u(64)
                    font.weight: Font.Black
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: root.weekday
                    elide: Text.ElideRight
                    color: ThemeBackend.mauve
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Math.max(8, root.u(11))
                    font.weight: Font.Bold
                    font.letterSpacing: root.u(1.5)
                }

                Text {
                    Layout.fillWidth: true
                    text: root.monthName
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.u(26)
                    font.weight: Font.Black
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: Math.max(8, root.u(14))
                }

                Rectangle {
                    Layout.topMargin: root.u(3)
                    Layout.leftMargin: -root.u(2)
                    implicitWidth: yearText.implicitWidth + root.u(18)
                    implicitHeight: yearText.implicitHeight + root.u(8)
                    radius: Math.min(height / 2, root.chipRadius)
                    color: Qt.alpha(ThemeBackend.mauve, 0.18)

                    Text {
                        id: yearText
                        anchors.centerIn: parent
                        text: root.today.getFullYear()
                        color: ThemeBackend.mauve
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Math.max(8, root.u(12))
                        font.weight: Font.Bold
                    }
                }
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: I18n.t("widgets.calendarFace.dayOfYear", { day: root.dayOfYear, total: root.daysInYear }) + "  ·  " + I18n.t("widgets.calendarFace.week", { week: root.weekNumber })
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
                    radius: root.chipRadius
                    color: modelData.isToday ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity * 0.45)

                    Column {
                        anchors.centerIn: parent
                        spacing: root.u(3)

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.label
                            color: modelData.isToday ? Qt.alpha(ThemeBackend.base, 0.7) : ThemeBackend.overlay1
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
