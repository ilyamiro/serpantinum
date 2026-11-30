.pragma library

const FALLBACK = { width: 1920, height: 1080 };

function validSize(value) {
    let n = Number(value);
    return isFinite(n) && n >= 320 && n <= 16384 ? n : 0;
}

function sourceCanvas(preset) {
    let candidates = [preset && preset.canvas, preset && preset.snapshot];
    for (let i = 0; i < candidates.length; i++) {
        let c = candidates[i];
        if (!c || typeof c !== "object") continue;
        let w = validSize(c.width);
        let h = validSize(c.height);
        if (w && h) return { width: w, height: h };
    }
    return { width: FALLBACK.width, height: FALLBACK.height };
}

function barInsets(settings) {
    let bar = (settings && settings.bar && typeof settings.bar === "object") ? settings.bar : {};
    let insets = { top: 0, right: 0, bottom: 0, left: 0 };
    if (bar.autohide) return insets;
    let thickness = Number(bar.height);
    if (!isFinite(thickness)) thickness = 40;
    thickness = Math.max(28, Math.min(48, thickness));
    let position = String(bar.position || "top").toLowerCase().trim();
    if (insets[position] === undefined) position = "top";
    insets[position] = thickness;
    return insets;
}

function usable(canvas, insets) {
    return {
        x: insets.left,
        y: insets.top,
        w: Math.max(1, canvas.width - insets.left - insets.right),
        h: Math.max(1, canvas.height - insets.top - insets.bottom)
    };
}

function num(value, fallback) {
    let n = parseFloat(value);
    return isFinite(n) ? n : fallback;
}

function box(entry) {
    let x = num(entry.wX !== undefined ? entry.wX : entry.x, 0);
    let y = num(entry.wY !== undefined ? entry.wY : entry.y, 0);
    let w = Math.max(1, num(entry.wWidth !== undefined ? entry.wWidth : entry.width, 250));
    let h = Math.max(1, num(entry.wHeight !== undefined ? entry.wHeight : entry.height, 120));
    let angle = num(entry.wRotation, 0) * Math.PI / 180;
    let cos = Math.abs(Math.cos(angle));
    let sin = Math.abs(Math.sin(angle));
    let bw = w * cos + h * sin;
    let bh = w * sin + h * cos;
    let cx = x + w / 2;
    let cy = y + h / 2;
    return { x: x, y: y, w: w, h: h, x0: cx - bw / 2, x1: cx + bw / 2, y0: cy - bh / 2, y1: cy + bh / 2 };
}

function anchored(entry) {
    return ["anchor", "anchors", "anchorH", "anchorV", "anchorX", "anchorY", "horizontalAnchor", "verticalAnchor", "hAnchor", "vAnchor"].some(key => !!entry[key]);
}

function pinFor(start, end, origin, length) {
    let before = start - origin;
    let after = origin + length - end;
    let center = (start + end) / 2 - origin;
    if (Math.abs(center - length / 2) <= length / 6 && Math.abs(before - after) <= length / 3) return 0.5;
    return before <= after ? 0 : 1;
}

function find(parent, i) {
    while (parent[i] !== i) {
        parent[i] = parent[parent[i]];
        i = parent[i];
    }
    return i;
}

function union(parent, a, b) {
    let ra = find(parent, a);
    let rb = find(parent, b);
    if (ra !== rb) parent[rb] = ra;
}

function groups(count, parent) {
    let map = {};
    for (let i = 0; i < count; i++) {
        let r = find(parent, i);
        if (!map[r]) map[r] = [];
        map[r].push(i);
    }
    return Object.keys(map).map(k => map[k]);
}

function bounds(boxes, members) {
    let b = { x0: Infinity, x1: -Infinity, y0: Infinity, y1: -Infinity };
    members.forEach(function(i) {
        b.x0 = Math.min(b.x0, boxes[i].x0);
        b.x1 = Math.max(b.x1, boxes[i].x1);
        b.y0 = Math.min(b.y0, boxes[i].y0);
        b.y1 = Math.max(b.y1, boxes[i].y1);
    });
    return b;
}

function axisPins(boxes, clusters, axis, area, eps) {
    let lo = axis === "x" ? "x0" : "y0";
    let hi = axis === "x" ? "x1" : "y1";
    let origin = axis === "x" ? area.x : area.y;
    let length = axis === "x" ? area.w : area.h;
    let cb = clusters.map(c => bounds(boxes, c));
    let parent = cb.map((_, i) => i);
    for (let i = 0; i < cb.length; i++) {
        for (let j = i + 1; j < cb.length; j++) {
            let a = cb[i];
            let b = cb[j];
            if (Math.abs(a[lo] - b[lo]) <= eps || Math.abs(a[hi] - b[hi]) <= eps || Math.abs((a[lo] + a[hi]) - (b[lo] + b[hi])) <= eps * 2) union(parent, i, j);
        }
    }
    let pins = new Array(cb.length);
    groups(cb.length, parent).forEach(function(members) {
        let start = Infinity;
        let end = -Infinity;
        members.forEach(function(i) {
            start = Math.min(start, cb[i][lo]);
            end = Math.max(end, cb[i][hi]);
        });
        let pin = pinFor(start, end, origin, length);
        members.forEach(i => pins[i] = pin);
    });
    return pins;
}

function overlaps(a, b) {
    return a.x0 < b.x1 && b.x0 < a.x1 && a.y0 < b.y1 && b.y0 < a.y1;
}

function placed(b, k, ox, oy) {
    return { x0: b.x0 * k + ox, x1: b.x1 * k + ox, y0: b.y0 * k + oy, y1: b.y1 * k + oy };
}

function introducesOverlap(cb, k, offsets) {
    for (let i = 0; i < cb.length; i++) {
        for (let j = i + 1; j < cb.length; j++) {
            if (overlaps(cb[i], cb[j])) continue;
            if (overlaps(placed(cb[i], k, offsets[i].x, offsets[i].y), placed(cb[j], k, offsets[j].x, offsets[j].y))) return true;
        }
    }
    return false;
}

function fit(widgets, source, target, insets) {
    let list = Array.isArray(widgets) ? widgets : [];
    if (list.length === 0) return [];
    let edges = insets || { top: 0, right: 0, bottom: 0, left: 0 };
    let from = usable(source, edges);
    let to = usable(target, edges);
    let k = Math.min(to.w / from.w, to.h / from.h);
    let extraX = to.w - from.w * k;
    let extraY = to.h - from.h * k;
    if (source.width === target.width && source.height === target.height) return list.map(e => Object.assign({}, e));

    let boxes = list.map(box);
    let free = [];
    list.forEach(function(e, i) {
        if (!anchored(e) && !(e.stretchWidth || e.wStretchWidth || e.stretchHeight || e.wStretchHeight)) free.push(i);
    });

    let gap = 0.025 * Math.min(from.w, from.h);
    let parent = list.map((_, i) => i);
    for (let a = 0; a < free.length; a++) {
        for (let b = a + 1; b < free.length; b++) {
            let p = boxes[free[a]];
            let q = boxes[free[b]];
            if (p.x0 - gap < q.x1 && q.x0 - gap < p.x1 && p.y0 - gap < q.y1 && q.y0 - gap < p.y1) union(parent, free[a], free[b]);
        }
    }
    let clusters = groups(list.length, parent).filter(c => !anchored(list[c[0]]));

    let eps = 0.006 * Math.min(from.w, from.h);
    let pinsX = axisPins(boxes, clusters, "x", from, eps);
    let pinsY = axisPins(boxes, clusters, "y", from, eps);
    let shift = (pin, extra, fromOrigin, toOrigin) => toOrigin - fromOrigin * k + extra * pin;
    let offsets = clusters.map((_, c) => ({
        x: shift(pinsX[c], extraX, from.x, to.x),
        y: shift(pinsY[c], extraY, from.y, to.y)
    }));
    let cb = clusters.map(c => bounds(boxes, c));
    if (introducesOverlap(cb, k, offsets)) {
        offsets = clusters.map(() => ({
            x: shift(0.5, extraX, from.x, to.x),
            y: shift(0.5, extraY, from.y, to.y)
        }));
    }

    let result = list.map(e => Object.assign({}, e));
    clusters.forEach(function(members, c) {
        members.forEach(function(i) {
            let b = boxes[i];
            let e = result[i];
            let w = Math.max(10, Math.round(b.w * k));
            let h = Math.max(10, Math.round(b.h * k));
            let x = Math.round(b.x * k + offsets[c].x);
            let y = Math.round(b.y * k + offsets[c].y);
            let flushL = b.x <= 0.5;
            let flushR = b.x + b.w >= source.width - 0.5;
            let flushT = b.y <= 0.5;
            let flushB = b.y + b.h >= source.height - 0.5;
            if (flushL && flushR) w = target.width;
            if (flushT && flushB) h = target.height;
            if (flushL) x = 0;
            else if (flushR) x = target.width - w;
            if (flushT) y = 0;
            else if (flushB) y = target.height - h;
            let stretchW = !!(e.stretchWidth || e.wStretchWidth);
            let stretchH = !!(e.stretchHeight || e.wStretchHeight);
            if (stretchW) {
                x = 0;
                w = target.width;
            } else {
                w = Math.min(w, target.width);
                x = Math.max(0, Math.min(target.width - w, x));
            }
            if (stretchH) {
                y = 0;
                h = target.height;
            } else {
                h = Math.min(h, target.height);
                y = Math.max(0, Math.min(target.height - h, y));
            }
            e.wX = x;
            e.wY = y;
            e.wWidth = w;
            e.wHeight = h;
        });
    });
    return result;
}
