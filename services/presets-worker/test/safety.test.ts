import { describe, expect, it } from "vitest";
import { usedPlugins } from "../src/plugins";
import { allowlist, keepPlugins, sanitize, sanitizeWidgets } from "../src/safety";

describe("sanitize", () => {
  it("keeps cosmetic keys in allowed trees", () => {
    const out = sanitize({
      bar: { height: 52, floating: true, accent: "mauve", modules: ["clock", "tray"] },
      dock: { size: 48, position: "bottom" },
      theme: { name: "mocha", radius: 12 },
      osd: { timeout: 2000 },
      wallpaperTransition: { type: "fade", duration: 500 },
      lockscreen: { backgroundMode: "wallpaper", wallpaperBlur: 8 },
    });
    expect(out).toEqual({
      bar: { height: 52, floating: true, accent: "mauve", modules: ["clock", "tray"] },
      dock: { size: 48, position: "bottom" },
      theme: { name: "mocha", radius: 12 },
      osd: { timeout: 2000 },
      wallpaperTransition: { type: "fade", duration: 500 },
      lockscreen: { backgroundMode: "wallpaper", wallpaperBlur: 8 },
    });
  });

  it("matches the shell on nulls and non-object parents of allowed leaves", () => {
    expect(sanitize({ bar: { height: 52, monitors: null, list: [null, 1] }, lockscreen: true })).toEqual({ bar: { height: 52, list: [1] } });
    expect(sanitize({ lockscreen: "x" })).toEqual({});
    expect(sanitizeWidgets([{ type: "clock", wX: null, a: { b: null } }])).toEqual([{ type: "clock" }]);
  });

  it("keeps only the entries of listed plugins", () => {
    const settings = {
      plugins: { "a.cat": { enabled: true, settings: { apiKey: "x" } } },
      bar: { modules: { left: ["left", "p:a.cat/whiskas", ["p:b.dog/paw", "clock"]] }, menuItems: ["settings", "p:b.dog/open"], moduleStyles: { "p:a.cat/whiskas": "dot", "p:b.dog/paw": "x" } },
    };
    expect(sanitize(keepPlugins(settings, ["a.cat"]))).toEqual({
      bar: { modules: { left: ["left", "p:a.cat/whiskas", ["clock"]] }, menuItems: ["settings"], moduleStyles: { "p:a.cat/whiskas": "dot" } },
    });
    expect(sanitize(keepPlugins(settings, []))).toEqual({ bar: { modules: { left: ["left", ["clock"]] }, menuItems: ["settings"] } });
    expect(keepPlugins([{ type: "p:a.cat/bed" }, { type: "p:b.dog/bed" }, { type: "text", text: "p: hello" }], ["a.cat"])).toEqual([
      { type: "p:a.cat/bed" },
      { type: "text", text: "p: hello" },
    ]);
    expect(keepPlugins({ screen: [{ itype: "widget:p:a.cat/bed" }, { itype: "widget:p:b.dog/bed" }, { itype: "widget:cpu" }] }, ["a.cat"])).toEqual({
      screen: [{ itype: "widget:p:a.cat/bed" }, { itype: "widget:cpu" }],
    });
  });

  it("names a plugin only when the marketplace lists it", () => {
    const registry = {
      plugins: [{ id: "a.cat", name: "Cat" }, { id: "c.bad", name: "Bad" }],
      revoked: [{ id: "c.bad" }, { id: "a.cat", commit: "1" }],
    };
    expect(usedPlugins([{ id: "a.cat", name: "<b>x</b>" }, { id: "b.dog" }, { id: "c.bad" }, null], registry)).toEqual([{ id: "a.cat", name: "Cat" }]);
    expect(usedPlugins(undefined, registry)).toEqual([]);
  });

  it("strips top-level sections that are not allowed", () => {
    const out = sanitize({
      general: { language: "en" },
      idle: { timeout: 10 },
      wellbeing: { x: 1 },
      display: { y: 1 },
      inputs: { z: 1 },
      wallpaperDir: "/home/x",
      screenshotDir: "/home/x",
      bar: { height: 40 },
    });
    expect(out).toEqual({ bar: { height: 40 } });
  });

  it("strips denied dotted paths", () => {
    const out = sanitize({
      dock: { editing: true, size: 40 },
      notifications: { dnd: true, soundFile: "/a.wav", position: "top" },
      launcher: { terminalCommand: "rm -rf /", columns: 4 },
      theme: { activePreset: "x", name: "mocha" },
    });
    expect(out).toEqual({
      dock: { size: 40 },
      notifications: { position: "top" },
      launcher: { columns: 4 },
      theme: { name: "mocha" },
    });
  });

  it("strips beforeCommand, terminalCommand, soundFile and other deny-pattern keys at any depth", () => {
    const out = sanitize({
      bar: { modules: [{ id: "a", beforeCommand: "x", onClick_cmd: "y", scriptPath: "z", Token: "t" }], nested: { deep: { PASSWORD: "p", keep: 1 } } },
      launcher: { terminalCommand: "x", soundFile: "y", rows: 3 },
      notifications: { soundFile: "z", timeout: 5 },
    });
    expect(JSON.stringify(out)).not.toMatch(/beforeCommand|terminalCommand|soundFile|onClick_cmd|scriptPath|Token|PASSWORD/);
    expect(out).toEqual({
      bar: { modules: [{ id: "a" }], nested: { deep: { keep: 1 } } },
      launcher: { rows: 3 },
      notifications: { timeout: 5 },
    });
  });

  it("only allows listed lockscreen leaves", () => {
    const out = sanitize({ lockscreen: { backgroundMode: "x", introPool: ["a"], promptBackdropMode: "b", wallpaperBlur: 1, clockFormat: "24", password: "p" } });
    expect(out).toEqual({ lockscreen: { backgroundMode: "x", introPool: ["a"], promptBackdropMode: "b", wallpaperBlur: 1 } });
  });

  it("applies limits", () => {
    const long = "a".repeat(allowlist.limits.maxString + 1);
    const ok = "a".repeat(allowlist.limits.maxString);
    const big = Array.from({ length: 150 }, (_, i) => i);
    const out = sanitize({ bar: { long, ok, big, d1: { d2: { d3: { d4: { d5: { d6: 1 } } } } } } });
    const bar = out.bar as Record<string, any>;
    expect(bar.long).toBeUndefined();
    expect(bar.ok).toBe(ok);
    expect(bar.big).toHaveLength(100);
    expect(bar.d1).toBeUndefined();
  });

  it("keeps depth exactly at the limit", () => {
    const out = sanitize({ bar: { a: { b: { c: { d: { e: 1 } } } } } });
    expect(out).toEqual({ bar: { a: { b: { c: { d: { e: 1 } } } } } });
    const tooDeep = sanitize({ bar: { a: { b: { c: { d: { e: { f: 1 } } } } } } });
    expect(tooDeep).toEqual({});
  });

  it("removes empty objects and non-JSON values", () => {
    const out = sanitize({ bar: { empty: {}, onlyDenied: { command: "x" }, fn: undefined, n: NaN, ok: 1 }, dock: {} });
    expect(out).toEqual({ bar: { ok: 1 } });
  });

  it("ignores __proto__ and non-plain input", () => {
    const parsed = JSON.parse('{"__proto__": {"polluted": true}, "bar": {"__proto__": {"x": 1}, "height": 3}}');
    const out = sanitize(parsed);
    expect(({} as any).polluted).toBeUndefined();
    expect(out).toEqual({ bar: { height: 3 } });
    expect(sanitize(null)).toEqual({});
    expect(sanitize([1])).toEqual({});
    expect(sanitize("x")).toEqual({});
  });

  it("does not let dotted literal keys bypass allow/deny", () => {
    expect(sanitize({ "bar.height": 3, "dock.editing": true })).toEqual({});
  });

  it("matches key patterns case-insensitively and only at the end", () => {
    const out = sanitize({ bar: { WALLPAPERFILE: "a", keyboardLayout: "us", mykey: 1, keys: 2 } });
    expect(out).toEqual({ bar: { keyboardLayout: "us", keys: 2 } });
  });
});

describe("monitor settings", () => {
  it("drops every monitor-specific bar setting", () => {
    const out = sanitize({ bar: { height: 40, monitors: ["DP-2"], workspaces: { perMonitorNumbering: true, monitors: { "DP-2": 4 } } } });
    expect(out).toEqual({ bar: { height: 40 } });
  });
});

describe("sanitizeWidgets", () => {
  it("drops denied and invalid types", () => {
    const list = { ...allowlist, widgets: { ...allowlist.widgets, denyTypes: ["Notes"] } };
    const out = sanitizeWidgets([{ type: "clock", x: 1, y: 2 }, { type: "notes" }, { type: "" }, { x: 1 }, "x", null, { type: 5 }], list);
    expect(out).toEqual([{ type: "clock", x: 1, y: 2 }]);
  });

  it("keeps notes, user and GitHub widgets, whose data stays on each machine", () => {
    const out = sanitizeWidgets([{ type: "notes" }, { type: "user" }, { type: "github" }]);
    expect(out.map((w) => w.type)).toEqual(["notes", "user", "github"]);
  });

  it("applies key pattern and limits to each entry", () => {
    const out = sanitizeWidgets([
      { type: "weather", city: "Paris", apiKey: "secret", exec: "x", config: { token: "t", unit: "c", long: "a".repeat(400) } },
    ]);
    expect(out).toEqual([{ type: "weather", city: "Paris", config: { unit: "c" } }]);
  });

  it("caps the count", () => {
    const many = Array.from({ length: 60 }, (_, i) => ({ type: "clock", i }));
    expect(sanitizeWidgets(many)).toHaveLength(40);
  });

  it("returns an empty list for non-arrays", () => {
    expect(sanitizeWidgets({ type: "clock" })).toEqual([]);
    expect(sanitizeWidgets(undefined)).toEqual([]);
  });

  it("drops an entry whose type key is stripped", () => {
    expect(sanitizeWidgets([{ type: "clock" }, { type: "ok", n: 1 }])).toHaveLength(2);
  });
});
