.pragma library

var ids = ["wave", "christmas", "shatter", "curl", "burn", "drop", "flip", "glitch"];
var modes = ["random", "custom"];
var durations = { "wave": 600, "christmas": 1800, "shatter": 1200, "curl": 1050, "burn": 1450, "drop": 1350, "flip": 1250, "glitch": 1300 };
var restProgresses = { "wave": 0.45, "christmas": 0.68, "shatter": 0.44, "curl": 0.46, "burn": 0.48, "drop": 0.48, "flip": 0.48, "glitch": 0.46 };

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

function restProgress(id) {
    return restProgresses[id] !== undefined ? restProgresses[id] : 0.45;
}
