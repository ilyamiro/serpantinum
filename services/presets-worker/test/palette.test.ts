import { describe, expect, it } from "vitest";
import { accentOf, colorFilterOf, findDuplicate, hexToLab, normalizePalette, paletteColors, paletteDistance, PALETTE_KEYS } from "../src/palette";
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

  it("converts known colors to Lab", () => {
    const white = hexToLab("#ffffff");
    expect(white[0]).toBeCloseTo(100, 0);
    expect(Math.abs(white[1])).toBeLessThan(0.1);
    const black = hexToLab("#000000");
    expect(black[0]).toBeCloseTo(0, 1);
    const red = hexToLab("#ff0000");
    expect(red[0]).toBeCloseTo(53.24, 0);
    expect(red[1]).toBeCloseTo(80.09, 0);
  });

  it("computes the mean delta E", () => {
    const a = makePalette();
    expect(paletteDistance(a, a)).toBe(0);
    expect(paletteDistance(a, makePalette(1))).toBeGreaterThan(0);
    expect(paletteDistance(a, makePalette(1))).toBeLessThan(2);
    expect(paletteDistance(a, makePalette(60))).toBeGreaterThan(10);
  });
});

describe("findDuplicate", () => {
  const palette = makePalette();
  const far = makePalette(80);
  const candidate = { authorId: 1, wallpaperSha256: "a".repeat(64), palette };

  it("accepts a distinct preset", () => {
    expect(findDuplicate(candidate, [{ authorId: 1, wallpaperSha256: "b".repeat(64), palette: far }])).toBeNull();
    expect(findDuplicate(candidate, [])).toBeNull();
  });

  it("rejects same author with the same wallpaper", () => {
    expect(findDuplicate(candidate, [{ authorId: 1, wallpaperSha256: "a".repeat(64), palette: far }])).toBe("duplicate_own");
  });

  it("rejects same author with a near palette", () => {
    expect(findDuplicate(candidate, [{ authorId: 1, wallpaperSha256: "b".repeat(64), palette: makePalette(1) }])).toBe("duplicate_own");
  });

  it("allows another author with only the same wallpaper or only a similar palette", () => {
    expect(findDuplicate(candidate, [{ authorId: 2, wallpaperSha256: "a".repeat(64), palette: far }])).toBeNull();
    expect(findDuplicate(candidate, [{ authorId: 2, wallpaperSha256: "b".repeat(64), palette: makePalette(1) }])).toBeNull();
  });

  it("flags a copy by another author with same wallpaper and near palette", () => {
    expect(findDuplicate(candidate, [{ authorId: 2, wallpaperSha256: "a".repeat(64), palette: makePalette(1) }])).toBe("duplicate_copy");
  });

  it("prefers duplicate_own over duplicate_copy", () => {
    expect(
      findDuplicate(candidate, [
        { authorId: 2, wallpaperSha256: "a".repeat(64), palette: makePalette(1) },
        { authorId: 1, wallpaperSha256: "c".repeat(64), palette: makePalette(1) },
      ]),
    ).toBe("duplicate_own");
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
