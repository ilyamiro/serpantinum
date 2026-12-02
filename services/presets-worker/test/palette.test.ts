import { describe, expect, it } from "vitest";
import { accentOf, colorFilterOf, normalizePalette, paletteColors, PALETTE_KEYS } from "../src/palette";
import { makePalette } from "./fixtures";

describe("palette", () => {
  it("validates the 22 keys and normalizes case", () => {
    const palette = makePalette();
    const upper = Object.fromEntries(Object.entries(palette).map(([k, v]) => [k, v.toUpperCase().replace("#", "#")]));
    expect(normalizePalette(upper)).toEqual(palette);
    expect(PALETTE_KEYS).toHaveLength(22);
  });

  it("rejects missing keys, bad hex and non-objects", () => {
    const palette: any = makePalette();
    delete palette.mauve;
    expect(normalizePalette(palette)).toBeNull();
    expect(normalizePalette({ ...makePalette(), base: "#fff" })).toBeNull();
    expect(normalizePalette({ ...makePalette(), base: "red" })).toBeNull();
    expect(normalizePalette(null)).toBeNull();
    expect(normalizePalette([])).toBeNull();
  });

  it("derives the 5 accent colors", () => {
    const palette = makePalette();
    expect(accentOf(palette)).toEqual([palette.base, palette.mauve, palette.blue, palette.green, palette.peach]);
  });
});

describe("palette colors", () => {
  it("buckets hues like the wallpaper picker", () => {
    expect(colorFilterOf("#ff0000")).toBe("red");
    expect(colorFilterOf("#ff8000")).toBe("orange");
    expect(colorFilterOf("#ffff00")).toBe("yellow");
    expect(colorFilterOf("#00ff00")).toBe("green");
    expect(colorFilterOf("#0000ff")).toBe("blue");
    expect(colorFilterOf("#8000ff")).toBe("purple");
    expect(colorFilterOf("#ff00aa")).toBe("pink");
    expect(colorFilterOf("#808080")).toBe("monochrome");
    expect(colorFilterOf("#100000")).toBe("monochrome");
  });

  it("groups the two main accents", () => {
    const palette = { ...makePalette(), mauve: "#cba6f7", blue: "#89b4fa" };
    expect(paletteColors(palette)).toEqual(["purple", "blue"]);
    expect(paletteColors({ ...palette, blue: "#cba6f7" })).toEqual(["purple"]);
  });
});
