.pragma library

function ancestorPlugin(item) {
    let p = item ? item.parent : null;
    while (p) {
        if (p.plugin !== undefined && p.plugin !== null) return p.plugin;
        p = p.parent;
    }
    return null;
}
