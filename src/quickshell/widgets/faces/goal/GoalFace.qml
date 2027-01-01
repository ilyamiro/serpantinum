import QtQuick
import "../../../reusables"
import "../../../"

Item {
    id: root
    anchors.fill: parent
    clip: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0
    property string widgetId: ""

    property real minWidth: 220
    property real minHeight: 110
    property real maxWidth: 900
    property real maxHeight: 700
    property real minAspect: 0.6
    property real maxAspect: 4.0
    property bool isRound: false

    property string goalTitle: ""
    property string deadline: ""
    property string startDate: ""
    property bool done: false
    property string doneAt: ""

    readonly property string iconFlag: String.fromCodePoint(0xF023D)
    readonly property string iconCheck: String.fromCodePoint(0xF012C)
    readonly property var monthNames: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    // Faces inside widget pickers and preset thumbnails have no real id; they must never write to the layout file.
    readonly property bool canPersist: !root.previewMode && root.widgetId !== "" && root.widgetId !== "preview"

    function pad2(n) { return n < 10 ? "0" + n : String(n); }

    // Accepts "2027-03-01", "2027-03-01 18:00", "01.03.2027", "01.03.2027 18:00". A date without a time means the end of that day.
    function parseMoment(str, endOfDay) {
        let s = String(str || "").trim();
        if (s === "") return NaN;
        let y, mo, d, h, mi;
        let m = s.match(/^(\d{4})-(\d{1,2})-(\d{1,2})(?:[ T](\d{1,2}):(\d{2}))?$/);
        if (m) {
            y = +m[1]; mo = +m[2]; d = +m[3]; h = m[4]; mi = m[5];
        } else {
            m = s.match(/^(\d{1,2})\.(\d{1,2})\.(\d{4})(?:\s+(\d{1,2}):(\d{2}))?$/);
            if (!m) return NaN;
            d = +m[1]; mo = +m[2]; y = +m[3]; h = m[4]; mi = m[5];
        }
        let hasTime = h !== undefined && h !== "";
        let date = new Date(y, mo - 1, d, hasTime ? +h : (endOfDay ? 23 : 0), hasTime ? +mi : (endOfDay ? 59 : 0), 0, 0);
        if (date.getFullYear() !== y || date.getMonth() !== mo - 1 || date.getDate() !== d) return NaN;
        return date.getTime();
    }

    function stamp(ms) {
        let t = new Date(ms);
        return t.getFullYear() + "-" + pad2(t.getMonth() + 1) + "-" + pad2(t.getDate()) + " " + pad2(t.getHours()) + ":" + pad2(t.getMinutes());
    }

    function humanDate(ms, withTime) {
        let t = new Date(ms);
        let out = t.getDate() + " " + root.monthNames[t.getMonth()] + " " + t.getFullYear();
        if (withTime) out += ", " + pad2(t.getHours()) + ":" + pad2(t.getMinutes());
        return out;
    }

    function formatLeft(ms) {
        let totalMin = Math.max(0, Math.ceil(ms / 60000));
        let d = Math.floor(totalMin / 1440);
        let h = Math.floor((totalMin % 1440) / 60);
        let m = totalMin % 60;
        if (d > 0) return d + "d " + pad2(h) + "h " + pad2(m) + "m";
        if (h > 0) return h + "h " + pad2(m) + "m";
        return m + "m";
    }

    function persist(key, val) {
        root[key] = val;
        if (root.canPersist) WidgetSync.setProperty("", root.widgetId, key, val);
    }

    property real now: Date.now()
    readonly property real mountedAt: Date.now()

    Timer {
        interval: 30000
        repeat: true
        running: root.visible && !root.done
        triggeredOnStart: true
        onTriggered: root.now = Date.now()
    }

    // Saved props are applied only after the face has loaded, so wait before deciding the start date is really missing.
    Timer {
        interval: 1500
        running: root.canPersist
        onTriggered: {
            if (root.startDate.trim() === "") root.persist("startDate", root.stamp(Date.now()));
        }
    }

    readonly property bool deadlineHasTime: /\d:\d{2}$/.test(String(root.deadline).trim())
    readonly property real deadlineMs: parseMoment(root.deadline, true)
    readonly property real startMs: {
        let v = parseMoment(root.startDate, false);
        return isNaN(v) ? root.mountedAt : v;
    }
    readonly property bool hasDeadline: !isNaN(root.deadlineMs)
    readonly property bool isEmpty: root.goalTitle.trim() === "" && !root.hasDeadline
    readonly property bool expired: root.hasDeadline && root.now >= root.deadlineMs
    readonly property real burned: {
        if (!root.hasDeadline) return 0;
        if (root.now >= root.deadlineMs) return 1;
        let span = root.deadlineMs - root.startMs;
        if (span <= 0) return 0;
        return Math.max(0, Math.min(1, (root.now - root.startMs) / span));
    }

    // ---- hold the ring to complete ----
    property real holdProgress: 0
    readonly property bool canComplete: !root.done && !root.isEmpty && !root.previewMode

    NumberAnimation {
        id: holdAnim
        target: root
        property: "holdProgress"
        to: 1
        easing.type: Easing.InOutSine
        onFinished: if (root.holdProgress >= 0.999) root.complete()
    }
    NumberAnimation {
        id: releaseAnim
        target: root
        property: "holdProgress"
        to: 0
        duration: 240
        easing.type: Easing.OutCubic
    }

    function complete() {
        root.persist("doneAt", root.stamp(Date.now()));
        root.persist("done", true);
        root.holdProgress = 0;
        Sounds.playSfx("notifications/Botanica.wav", 0.55);
        celebration.restart();
    }

    // ---- celebration ----
    property real burstT: 0
    property real glow: 0

    ParallelAnimation {
        id: celebration
        NumberAnimation { target: root; property: "burstT"; from: 0; to: 1; duration: 950; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "glow"; from: 1; to: 0; duration: 1500; easing.type: Easing.OutCubic }
        SequentialAnimation {
            NumberAnimation { target: iconHolder; property: "scale"; to: 0.55; duration: 110; easing.type: Easing.InCubic }
            NumberAnimation { target: iconHolder; property: "scale"; to: 1.0; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
        }
        onFinished: root.burstT = 0
    }

    // ---- layout ----
    readonly property bool wide: root.width >= root.height * 1.3
    readonly property real k: root.wide
        ? Math.max(0.8, Math.min(2.2, Math.min(root.width / Scaler.s(320), root.height / Scaler.s(150))))
        : Math.max(0.8, Math.min(2.2, Math.min(root.width / Scaler.s(220), root.height / Scaler.s(280))))
    readonly property real pad: Scaler.s(16) * root.k
    readonly property real ringSize: root.wide
        ? Math.min(root.height - root.pad * 2, root.width * 0.4)
        : Math.min(root.width - root.pad * 2, (root.height - root.pad * 2) * 0.55)

    Rectangle {
        id: card
        anchors.fill: parent
        color: Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * root.surfaceOpacity)
        radius: ThemeBackend.clampedBorderRadius
        border.width: Scaler.s(1.5)
        border.color: Qt.alpha(ThemeBackend.green, 0.45 * root.glow)
        clip: true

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
                    radius: ThemeBackend.clampedBorderRadius
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.06) }
                        GradientStop { position: 1.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.05) }
                    }
                }
            }
        }

        Item {
            id: ringBox
            width: root.ringSize
            height: root.ringSize
            x: root.wide ? root.pad : (parent.width - width) / 2
            y: root.wide ? (parent.height - height) / 2 : root.pad
            scale: 1.0 - 0.05 * root.holdProgress

            Rectangle {
                id: halo
                anchors.centerIn: parent
                width: parent.width * (1.0 + 0.45 * (1.0 - root.glow))
                height: width
                radius: width / 2
                color: "transparent"
                border.width: Scaler.s(2)
                border.color: ThemeBackend.green
                opacity: 0.5 * root.glow
                visible: root.glow > 0.001
            }

            SystemUsageCircle {
                id: ring
                anchors.fill: parent
                useSineWave: false
                lineThickness: 7
                trackColor: Qt.alpha(ThemeBackend.surface2, 0.45)
                accentColor: root.done ? ThemeBackend.green : ThemeBackend.mauve
                value: root.done ? 1.0 : root.burned + (1.0 - root.burned) * root.holdProgress
                Behavior on accentColor { ColorAnimation { duration: 600; easing.type: Easing.OutCubic } }
                Behavior on value {
                    enabled: !holdAnim.running && !releaseAnim.running
                    NumberAnimation { duration: 600; easing.type: Easing.OutCubic }
                }
            }

            Item {
                id: iconHolder
                anchors.centerIn: parent
                width: parent.width * 0.4
                height: width

                Text {
                    anchors.centerIn: parent
                    text: root.done ? root.iconCheck : root.iconFlag
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: Math.round(root.ringSize * 0.26)
                    color: root.done ? ThemeBackend.green : ThemeBackend.subtext0
                    opacity: root.isEmpty ? 0.4 : 1.0
                    Behavior on color { ColorAnimation { duration: 400 } }
                }
            }

            Repeater {
                model: 12
                Rectangle {
                    required property int index
                    readonly property real angle: (index / 12) * Math.PI * 2 + 0.26
                    readonly property real dist: root.ringSize * (0.3 + 0.55 * root.burstT) * (index % 2 === 0 ? 1.0 : 0.82)
                    width: Scaler.s(index % 3 === 0 ? 6 : 4) * root.k
                    height: width
                    radius: width / 2
                    x: ringBox.width / 2 + Math.cos(angle) * dist - width / 2
                    y: ringBox.height / 2 + Math.sin(angle) * dist - height / 2
                    color: index % 3 === 0 ? ThemeBackend.green : (index % 3 === 1 ? ThemeBackend.mauve : ThemeBackend.peach)
                    opacity: root.burstT > 0 ? (1.0 - root.burstT) : 0
                    visible: opacity > 0.001
                }
            }

            MouseArea {
                id: ringArea
                anchors.fill: parent
                enabled: root.canComplete
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

                onPressed: {
                    releaseAnim.stop();
                    holdAnim.stop();
                    holdAnim.from = root.holdProgress;
                    holdAnim.duration = Math.max(80, 1100 * (1.0 - root.holdProgress));
                    holdAnim.start();
                }
                function letGo() {
                    if (root.done) return;
                    holdAnim.stop();
                    releaseAnim.start();
                }
                onReleased: letGo()
                onCanceled: letGo()
            }
        }

        Column {
            id: textCol
            spacing: Scaler.s(3) * root.k
            x: root.wide ? ringBox.x + ringBox.width + root.pad : root.pad
            width: root.wide ? parent.width - x - root.pad : parent.width - root.pad * 2
            y: root.wide
                ? (parent.height - height) / 2
                : ringBox.y + ringBox.height + Math.max(Scaler.s(6), (parent.height - ringBox.y - ringBox.height - height - root.pad) / 2)

            readonly property int align: root.wide ? Text.AlignLeft : Text.AlignHCenter

            Text {
                width: parent.width
                horizontalAlignment: textCol.align
                text: root.goalTitle.trim() !== "" ? root.goalTitle : I18n.t("widgets.goal.placeholder", "Your goal")
                opacity: root.goalTitle.trim() !== "" ? 1.0 : 0.4
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Scaler.s(15) * root.k
                font.bold: true
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                horizontalAlignment: textCol.align
                visible: !root.isEmpty
                text: root.done ? I18n.t("widgets.goal.done", "Done")
                    : !root.hasDeadline ? "—"
                    : root.expired ? I18n.t("widgets.goal.timesUp", "Time's up")
                    : root.formatLeft(root.deadlineMs - root.now)
                color: root.done ? ThemeBackend.green : (root.expired ? ThemeBackend.subtext0 : ThemeBackend.text)
                opacity: 0.9
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Scaler.s(18) * root.k
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                Behavior on color { ColorAnimation { duration: 400 } }
            }

            Item {
                width: parent.width
                height: dateLine.implicitHeight

                Text {
                    id: dateLine
                    width: parent.width
                    horizontalAlignment: textCol.align
                    opacity: ringArea.containsMouse ? 0.0 : 1.0
                    text: {
                        if (root.isEmpty) return I18n.t("widgets.goal.setHint", "Set it in the editor");
                        if (root.done) {
                            let d = root.parseMoment(root.doneAt, false);
                            return isNaN(d) ? "" : I18n.t("widgets.goal.completedOn", "completed") + " " + root.humanDate(d, false);
                        }
                        if (!root.hasDeadline) return I18n.t("widgets.goal.noDeadline", "Add a deadline: 2027-03-01 18:00");
                        return (root.expired ? I18n.t("widgets.goal.wasDue", "was due") : I18n.t("widgets.goal.until", "until")) + " " + root.humanDate(root.deadlineMs, root.deadlineHasTime);
                    }
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Scaler.s(11) * root.k
                    elide: Text.ElideRight
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                }

                Text {
                    width: parent.width
                    horizontalAlignment: textCol.align
                    opacity: ringArea.containsMouse ? 1.0 : 0.0
                    text: I18n.t("widgets.goal.holdHint", "Hold the ring to complete")
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Scaler.s(11) * root.k
                    elide: Text.ElideRight
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                }
            }
        }
    }
}
