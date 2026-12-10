.pragma library

var ensured = {};
var pending = [];

function claim(dirPath) {
    if (!dirPath || ensured[dirPath]) return false;
    ensured[dirPath] = true;
    pending.push(dirPath);
    return pending.length === 1;
}

function drain() {
    let batch = pending;
    pending = [];
    return batch;
}
