import { describe, expect, it } from "vitest";
import { accentOf, findDuplicate, hexToLab, normalizePalette, paletteDistance, PALETTE_KEYS } from "../src/palette";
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
