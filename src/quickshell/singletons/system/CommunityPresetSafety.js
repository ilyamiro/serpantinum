.pragma library

const PLUGIN_REF = /^p:[a-z0-9-]+(\.[a-z0-9-]+)+\//;

function isPlainObject(value) {
    return Object.prototype.toString.call(value) === "[object Object]";
}

function pathMatches(path, entries) {
    for (let i = 0; i < entries.length; i++) {
        if (path === entries[i] || path.indexOf(entries[i] + ".") === 0) return true;
    }
    return false;
}

function pathWalkable(path, allow) {
    for (let i = 0; i < allow.length; i++) {
        if (allow[i].indexOf(path + ".") === 0) return true;
    }
    return false;
}

function makeContext(allowlist, gated) {
    let settings = allowlist.settings || {};
    let limits = allowlist.limits || {};
    return {
        gated: gated,
        allow: settings.allow || [],
        deny: settings.deny || [],
        keyPattern: new RegExp(allowlist.denyKeyPattern || "$^", "i"),
        maxDepth: limits.maxDepth || 6,
        maxString: limits.maxString || 300,
        maxArray: limits.maxArray || 100
    };
}

function walk(value, path, depth, ctx) {
    if (depth > ctx.maxDepth) return undefined;
    if (typeof value === "string") return value.length > ctx.maxString || PLUGIN_REF.test(value) ? undefined : value;
    if (typeof value === "boolean") return value;
    if (typeof value === "number") return isFinite(value) ? value : undefined;
    if (Array.isArray(value)) {
        let items = [];
        let count = Math.min(value.length, ctx.maxArray);
        for (let i = 0; i < count; i++) {
            let item = walk(value[i], path, depth + 1, ctx);
            if (item !== undefined) items.push(item);
        }
        return items;
    }
    if (!isPlainObject(value)) return undefined;
    let result = {};
    let keys = Object.keys(value);
    for (let i = 0; i < keys.length; i++) {
        let key = keys[i];
        if (key === "__proto__" || ctx.keyPattern.test(key) || PLUGIN_REF.test(key)) continue;
        let childPath = path === "" ? key : path + "." + key;
        let child = value[key];
        if (ctx.gated) {
            if (pathMatches(childPath, ctx.deny)) continue;
            let fully = pathMatches(childPath, ctx.allow);
            if (!fully && !(isPlainObject(child) && pathWalkable(childPath, ctx.allow))) continue;
        }
        let clean = walk(child, childPath, depth + 1, ctx);
        if (clean === undefined) continue;
        if (isPlainObject(clean) && Object.keys(clean).length === 0) continue;
        result[key] = clean;
    }
    return result;
}

function sanitize(allowlist, settings) {
    if (!allowlist || !isPlainObject(settings)) return {};
    return walk(settings, "", 0, makeContext(allowlist, true));
}

function sanitizeWidgets(allowlist, list) {
    if (!allowlist || !Array.isArray(list)) return [];
    let widgetRules = allowlist.widgets || {};
    let denied = (widgetRules.denyTypes || []).map(t => String(t).toLowerCase());
    let maxCount = widgetRules.maxCount || 40;
    let ctx = makeContext(allowlist, false);
    let result = [];
    for (let i = 0; i < list.length && result.length < maxCount; i++) {
        let entry = list[i];
        if (!isPlainObject(entry) || typeof entry.type !== "string" || entry.type === "") continue;
        if (denied.indexOf(entry.type.toLowerCase()) !== -1) continue;
        let clean = walk(entry, "", 0, ctx);
        if (clean && typeof clean.type === "string" && clean.type !== "") result.push(clean);
    }
    return result;
}

function sanitizeLockItems(list, ctx, maxCount) {
    let result = [];
    if (!Array.isArray(list)) return result;
    for (let i = 0; i < list.length && result.length < maxCount; i++) {
        let entry = list[i];
        if (!isPlainObject(entry) || typeof entry.itype !== "string" || entry.itype === "") continue;
        let clean = walk(entry, "", 0, ctx);
        if (!clean || typeof clean.itype !== "string" || clean.itype === "") continue;
        let image = clean.iimage === undefined ? "" : clean.iimage;
        if (image !== "" && !/^image-[0-9]$/.test(image)) continue;
        delete clean.objectName;
        clean.iimage = image;
        result.push(clean);
    }
    return result;
}

function sanitizeLockscreen(allowlist, data) {
    if (!allowlist || !isPlainObject(data) || data.version !== 3) return null;
    let ctx = makeContext(allowlist, false);
    let maxCount = (allowlist.widgets || {}).maxCount || 40;
    let numbers = function(src, keys) {
        let out = {};
        if (!isPlainObject(src)) return out;
        keys.forEach(function(k) {
            if (typeof src[k] === "number" && isFinite(src[k])) out[k] = src[k];
        });
        return out;
    };
    return {
        version: 3,
        ref: numbers(data.ref, ["w", "h"]),
        panel: numbers(data.panel, ["x", "y", "w", "h", "opacity"]),
        screen: sanitizeLockItems(data.screen, ctx, maxCount),
        items: sanitizeLockItems(data.items, ctx, maxCount)
    };
}
