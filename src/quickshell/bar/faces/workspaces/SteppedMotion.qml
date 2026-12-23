import QtQuick

QtObject {
    id: motion

    property real spring: 0
    property real damping: 0
    property real mass: 1.0
    property real epsilon: 0.01
    property real quantum: 0.01
    property real value: 0

    readonly property int idle: 0
    readonly property int springing: 1
    readonly property int easing: 2

    property var state: ({ mode: 0, current: 0, velocity: 0, from: 0, target: 0, origin: 0, steps: 0, duration: 0 })

    property PauseAnimation clock: PauseAnimation {
        onFinished: motion.tick()
    }

    Component.onCompleted: state.current = value

    function quantize(v) {
        return Math.round(v / quantum) * quantum;
    }

    function springStep(s) {
        let diff = s.target - s.current;
        if (mass !== 1.0)
            s.velocity = s.velocity + (spring * diff - damping * s.velocity) / mass;
        else
            s.velocity = s.velocity + spring * diff - damping * s.velocity;
        s.current += s.velocity * 16.0 / 1000.0;
        s.steps++;
        if (Math.abs(s.velocity) < epsilon && Math.abs(s.target - s.current) < epsilon) {
            s.velocity = 0.0;
            s.current = s.target;
            s.mode = idle;
        }
    }

    function easeAt(s, ms) {
        let t = Math.min(1.0, ms / s.duration);
        return s.from + (s.target - s.from) * (-0.5 * (Math.cos(Math.PI * t) - 1.0));
    }

    function sync() {
        let s = state;
        let elapsed = Date.now() - s.origin;
        if (s.mode === springing) {
            let due = Math.floor(elapsed / 16);
            while (s.mode === springing && s.steps < due)
                springStep(s);
        } else if (s.mode === easing) {
            if (elapsed >= s.duration) {
                s.current = s.target;
                s.mode = idle;
            } else {
                s.current = easeAt(s, elapsed);
            }
        }
    }

    function publish() {
        value = state.mode === idle ? state.current : quantize(state.current);
    }

    function schedule() {
        clock.stop();
        let s = state;
        if (s.mode === idle)
            return;
        let wakeAt;
        if (s.mode === springing) {
            let probe = { mode: springing, current: s.current, velocity: s.velocity, target: s.target, steps: s.steps };
            while (probe.mode === springing && quantize(probe.current) === value)
                springStep(probe);
            wakeAt = s.origin + probe.steps * 16;
        } else {
            let dir = s.target >= s.from ? 1 : -1;
            let bound = (Math.round(s.current / quantum) + 0.5 * dir) * quantum;
            let ratio = (bound - s.from) / (s.target - s.from);
            wakeAt = ratio >= 1.0 ? s.origin + s.duration : s.origin + Math.acos(1.0 - 2.0 * ratio) / Math.PI * s.duration;
        }
        clock.duration = Math.max(1, Math.ceil(wakeAt - Date.now()));
        clock.start();
    }

    function tick() {
        sync();
        publish();
        schedule();
    }

    function current() {
        sync();
        return state.current;
    }

    function jump(v) {
        sync();
        clock.stop();
        state.mode = idle;
        state.current = v;
        publish();
    }

    function springTo(v) {
        sync();
        let s = state;
        if (s.mode === springing && v === s.target)
            return;
        if (s.mode !== springing && v === s.current) {
            jump(v);
            return;
        }
        s.target = v;
        s.mode = springing;
        s.origin = Date.now();
        s.steps = 0;
        publish();
        schedule();
    }

    function easeTo(v, duration) {
        sync();
        let s = state;
        s.from = s.current;
        s.target = v;
        s.duration = duration;
        s.mode = easing;
        s.origin = Date.now();
        publish();
        schedule();
    }
}
