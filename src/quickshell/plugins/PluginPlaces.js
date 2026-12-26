.pragma library
.import "../singletons/system/CommunityPresetSafety.js" as Safety

const ZONES = ["left", "center", "right"];

function sync(bar, places, known) {
    let modules = Object.assign({}, places && places.modules);
    let menu = Object.assign({}, places && places.menu);
    let next = Object.assign({}, bar);
    let gone = key => Safety.pluginOf(key) !== "" && known.indexOf(key) < 0;
    let back = map => Object.keys(map).filter(key => known.indexOf(key) >= 0).sort((a, b) => map[a].index - map[b].index || map[a].sub - map[b].sub);

    if (bar.modules) {
        next.modules = Object.assign({}, bar.modules);
        for (let zone of ZONES) {
            if (!Array.isArray(bar.modules[zone])) continue;
            next.modules[zone] = [];
            bar.modules[zone].forEach((item, index) => {
                let group = Array.isArray(item) ? item : [item];
                group.forEach((key, sub) => {
                    if (gone(key)) modules[key] = { "zone": zone, "index": index, "sub": sub, "group": group };
                });
                let kept = group.filter(key => !gone(key));
                if (kept.length === group.length) next.modules[zone].push(item);
                else if (kept.length > 0) next.modules[zone].push(kept.length === 1 ? kept[0] : kept);
            });
        }
        let used = JSON.stringify(next.modules);
        for (let key of back(modules)) {
            let place = modules[key];
            delete modules[key];
            let list = next.modules[place.zone];
            if (!Array.isArray(list) || used.indexOf(JSON.stringify(key)) >= 0) continue;
            let at = place.group.length < 2 ? -1 : list.findIndex(item => [].concat(item).some(k => place.group.indexOf(k) >= 0));
            if (at < 0) {
                list.splice(place.index, 0, key);
            } else {
                let group = [].concat(list[at]);
                group.splice(place.sub, 0, key);
                list[at] = group;
            }
        }
    }

    if (Array.isArray(bar.menuItems)) {
        bar.menuItems.forEach((key, index) => {
            if (gone(key)) menu[key] = { "index": index, "sub": 0 };
        });
        next.menuItems = bar.menuItems.filter(key => !gone(key));
        for (let key of back(menu)) {
            if (next.menuItems.indexOf(key) < 0) next.menuItems.splice(menu[key].index, 0, key);
            delete menu[key];
        }
    }

    return { "bar": next, "places": { "modules": modules, "menu": menu } };
}
