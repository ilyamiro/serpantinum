import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../reusables"
import "../../../"
import "../christmas"

Item {
    id: root
    anchors.fill: parent
    LayoutMirroring.enabled: I18n.rtl
    LayoutMirroring.childrenInherit: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    property real minWidth: 220
    property real minHeight: 220
    property real maxWidth: 640
    property real maxHeight: 640
    property real minAspect: 0.7
    property real maxAspect: 1.6

    readonly property real k: Math.max(0.6, Math.min(1.8, Math.min(root.width / 300, root.height / 320)))
    function u(v) { return v * root.k; }

    readonly property string dateKey: DateTime.dateKey !== "" ? DateTime.dateKey : Qt.formatDate(new Date(), "yyyy-MM-dd")
    readonly property var today: {
        let p = root.dateKey.split("-");
        return new Date(parseInt(p[0]), parseInt(p[1]) - 1, parseInt(p[2]));
    }
    readonly property var loc: Qt.locale(I18n.qtLocaleName)

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode

    readonly property string monthName: {
        let m = root.loc.standaloneMonthName(root.today.getMonth(), Locale.LongFormat);
        return m.charAt(0).toUpperCase() + m.slice(1);
    }

    readonly property var dayLabels: [I18n.t("calendar.days.mo"), I18n.t("calendar.days.tu"), I18n.t("calendar.days.we"), I18n.t("calendar.days.th"), I18n.t("calendar.days.fr"), I18n.t("calendar.days.sa"), I18n.t("calendar.days.su")]

    readonly property var cells: {
        let y = root.today.getFullYear();
        let m = root.today.getMonth();
        let offset = (new Date(y, m, 1).getDay() + 6) % 7;
        let daysInMonth = new Date(y, m + 1, 0).getDate();
        let total = Math.ceil((offset + daysInMonth) / 7) * 7;
        let out = [];
        for (let i = 0; i < total; i++) {
            let d = new Date(y, m, i - offset + 1);
            out.push({ day: d.getDate(), isCurrentMonth: d.getMonth() === m, isToday: d.getMonth() === m && d.getDate() === root.today.getDate(), isChristmas: d.getMonth() === m && m === 11 && d.getDate() === 25 });
        }
        return out;
    }

    Rectangle {
        id: cardBg
        anchors.fill: parent
        color: (ThemeBackend.liquidGlass && widgetBgBlur.active) ? "transparent" : Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * root.surfaceOpacity)
        radius: ThemeBackend.borderRadius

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
            sourceComponent: Rectangle {
                radius: cardBg.radius
                enabled: false
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.07) }
                    GradientStop { position: 1.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.06) }
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.u(16)
        spacing: root.u(8)

        RowLayout {
            Layout.fillWidth: true
            spacing: root.u(10)

            Text {
                Layout.fillWidth: true
                text: root.monthName
                elide: Text.ElideRight
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Math.max(9, root.u(20))
                font.weight: Font.Black
            }

            Rectangle {
                implicitWidth: yearText.implicitWidth + root.u(18)
                implicitHeight: yearText.implicitHeight + root.u(6)
                radius: Math.min(height / 2, root.u(12), Math.max(root.u(5), ThemeBackend.borderRadius))
                color: Qt.alpha(Festive.decorations ? Festive.gold : ThemeBackend.mauve, 0.18)

                Text {
                    id: yearText
                    anchors.centerIn: parent
                    text: root.today.getFullYear()
                    color: Festive.decorations ? Festive.gold : ThemeBackend.mauve
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Math.max(8, root.u(12))
                    font.weight: Font.Bold
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: root.u(4)
            spacing: 0

            Repeater {
                model: root.dayLabels

                Text {
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    text: modelData
                    horizontalAlignment: Text.AlignHCenter
                    color: ThemeBackend.liquidGlass ? ThemeBackend.subtext1 : ThemeBackend.overlay0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Math.max(8, root.u(11))
                    font.weight: Font.Black
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 7
            rowSpacing: root.u(2)
            columnSpacing: root.u(2)

            Repeater {
                model: root.cells

                Item {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 1

                    Loader {
                        active: modelData.isToday
                        anchors.centerIn: parent
                        width: Math.min(parent.width, parent.height) * 1.05
                        height: width
                        sourceComponent: CalendarCookie {
                            anchors.fill: parent
                            color: Festive.decorations ? Festive.red : ThemeBackend.mauve
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: modelData.day
                        color: modelData.isToday
                            ? (ThemeBackend.liquidGlass ? ThemeBackend.glassContrastText(Festive.decorations ? Festive.red : ThemeBackend.mauve) : ThemeBackend.base)
                            : (Festive.decorations && modelData.isChristmas
                                ? Festive.gold
                                : (modelData.isCurrentMonth
                                    ? ThemeBackend.text
                                    : (ThemeBackend.liquidGlass ? Qt.alpha(ThemeBackend.text, 0.42) : ThemeBackend.surface2)))
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Math.max(8, root.u(13))
                        font.weight: modelData.isToday || (Festive.decorations && modelData.isChristmas) ? Font.Black : Font.Bold
                    }
                }
            }
        }
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: 10
        sourceComponent: WidgetCardDecor {
            running: root.christmasRunning
            cardRadius: cardBg.radius
            seed: 821
        }
    }
}
