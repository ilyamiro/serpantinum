.pragma library

function fileUrl(path) {
    return "file://" + encodeURI(String(path)).replace(/#/g, "%23").replace(/\?/g, "%3F");
}

function format(text, args) {
    let out = String(text);
    for (let k in args) out = out.split("{" + k + "}").join(String(args[k]));
    return out;
}

function safeRelative(p) {
    return typeof p === "string" && p !== "" && p.charAt(0) !== "/" && p.split("/").indexOf("..") < 0;
}

function lookup(obj, key) {
    if (!obj || typeof obj !== "object") return null;
    if (typeof obj[key] === "string") return obj[key];
    let parts = String(key).split(".");
    let cur = obj;
    for (let i = 0; i < parts.length; i++) {
        if (cur === null || typeof cur !== "object" || cur[parts[i]] === undefined) return null;
        cur = cur[parts[i]];
    }
    return typeof cur === "string" ? cur : null;
}

function localPath(url) {
    return decodeURIComponent(String(url).replace(/^file:\/\//, ""));
}

function toArray(v) {
    if (v === null || v === undefined || typeof v === "string" || typeof v.length !== "number") return [];
    let out = [];
    for (let i = 0; i < v.length; i++) out.push(v[i]);
    return out;
}

function programs(manifest) {
    let out = [];
    for (let entry of toArray(manifest ? manifest.programs : null)) {
        let name = entry && typeof entry === "object" ? entry.name : entry;
        if (typeof name !== "string" || !/^[A-Za-z0-9_][A-Za-z0-9._+-]*$/.test(name) || out.some(p => p.name === name)) continue;
        out.push({ "name": name, "optional": typeof entry === "object" && entry.optional === true });
    }
    return out;
}

function programText(list, optional, missing) {
    return list.map(p => {
        let notes = (p.optional ? [optional] : []).concat(p.installed ? [] : [missing]);
        return p.name + (notes.length > 0 ? " (" + notes.join(", ") + ")" : "");
    }).join(", ");
}
