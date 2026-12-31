.pragma library

const PLUGIN_REF = /^(?:widget:)?p:([a-z0-9-]+(?:\.[a-z0-9-]+)+)\//;

function isPlainObject(value) {
    return Object.prototype.toString.call(value) === "[object Object]";
}

function pluginOf(value) {
    let match = typeof value === "string" ? PLUGIN_REF.exec(value) : null;
    return match ? match[1] : "";
}

function pluginsIn(value) {
    if (typeof value === "string") return pluginOf(value) === "" ? [] : [pluginOf(value)];
    if (Array.isArray(value)) return value.reduce((ids, item) => ids.concat(pluginsIn(item)), []);
    if (!isPlainObject(value)) return [];
    return Object.keys(value).reduce((ids, key) => ids.concat(pluginsIn(key), pluginsIn(value[key])), []);
}

function keepPlugins(value, ids) {
    let gone = v => pluginOf(v) !== "" && ids.indexOf(pluginOf(v)) === -1;
    if (Array.isArray(value)) {
        return value.filter(v => !gone(v) && !(isPlainObject(v) && (gone(v.type) || gone(v.wType) || gone(v.itype)))).map(v => keepPlugins(v, ids));
    }
    if (!isPlainObject(value)) return value;
    let result = {};
    for (let key in value) {
        if (!gone(key) && !gone(value[key])) result[key] = keepPlugins(value[key], ids);
    }
    return result;
}

function pluginList(list) {
    if (!Array.isArray(list)) return [];
    return list.filter(p => isPlainObject(p) && /^[a-z0-9-]+(\.[a-z0-9-]+)+$/.test(p.id)).slice(0, 50)
        .map(p => ({ id: p.id, name: String(p.name || p.id).slice(0, 60) }));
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
    if (typeof value === "string") return value.length > ctx.maxString ? undefined : value;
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
        if (key === "__proto__" || ctx.keyPattern.test(key)) continue;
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
        delete clean.iclicks;
        delete clean.iwidget;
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
