.pragma library

var ids = ["wave", "christmas"];
var modes = ["random", "custom"];
var durations = { "wave": 600, "christmas": 1800 };

function settings(lockscreen) {
    let s = (lockscreen && typeof lockscreen === "object") ? lockscreen : {};
    let mode = modes.indexOf(s.introMode) !== -1 ? s.introMode : "custom";
    let pool = Array.isArray(s.introPool) ? ids.filter(id => s.introPool.indexOf(id) !== -1) : [];
    if (pool.length === 0) pool = ["wave"];
    return { "mode": mode, "pool": pool };
}

function pick(lockscreen) {
    let s = settings(lockscreen);
    let candidates = s.mode === "custom" ? s.pool : ids;
    return candidates[Math.floor(Math.random() * candidates.length)];
}

function duration(id) {
    return durations[id] || durations.wave;
}
