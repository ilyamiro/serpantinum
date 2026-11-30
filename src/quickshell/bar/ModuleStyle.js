// Resolves per-module style roles with explicit fallbacks.
// Pure functions; shared by BarFaceBase and tests.

var ROLES = [
    "background", "foreground", "accent", "border",
    "hoverBackground", "hoverForeground", "activeBackground", "activeForeground"
];

function isColor(value) {
    return typeof value === "string" && /^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$/.test(value);
}

function isRadius(value) {
    return typeof value === "number" && isFinite(value) && value >= 0 && value <= 32
        && Math.floor(value) === value;
}

function sanitize(raw) {
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) return ({});
    var out = ({});
    var ids = Object.keys(raw);
    for (var i = 0; i < ids.length; i++) {
        var id = ids[i];
        var style = raw[id];
        if (!style || typeof style !== "object" || Array.isArray(style)) continue;
        var clean = ({});
        var keys = Object.keys(style);
        for (var k = 0; k < keys.length; k++) {
            var role = keys[k];
            if (role === "radius") {
                if (isRadius(style.radius)) clean.radius = style.radius;
            } else if (ROLES.indexOf(role) !== -1 && isColor(style[role])) {
                clean[role] = style[role];
            }
        }
        if (Object.keys(clean).length > 0) out[id] = clean;
    }
    return out;
}

function stateRole(role, state) {
    if (state === "hover") return "hover" + role.charAt(0).toUpperCase() + role.slice(1);
    if (state === "active") return "active" + role.charAt(0).toUpperCase() + role.slice(1);
    return role;
}

// state fallback: explicit state role, then base role, then the face's own expression.
function resolve(styles, moduleId, role, state, fallback) {
    if (!moduleId || !styles) return fallback;
    var style = styles[moduleId];
    if (!style) return fallback;
    if (state && state !== "base") {
        var specific = style[stateRole(role, state)];
        if (specific !== undefined) return specific;
    }
    if (style[role] !== undefined) return style[role];
    return fallback;
}

function resolveRadius(styles, moduleId, fallback) {
    if (!moduleId || !styles) return fallback;
    var style = styles[moduleId];
    if (style && isRadius(style.radius)) return style.radius;
    return fallback;
}

function hasRole(styles, moduleId, role) {
    if (!moduleId || !styles || !styles[moduleId]) return false;
    return styles[moduleId][role] !== undefined;
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        ROLES: ROLES,
        isColor: isColor,
        sanitize: sanitize,
        resolve: resolve,
        resolveRadius: resolveRadius,
        hasRole: hasRole
    };
}
