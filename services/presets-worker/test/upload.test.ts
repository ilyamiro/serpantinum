import { describe, expect, it } from "vitest";
import { ApiError } from "../src/errors";
import { checkImage, parsePresetText, validateFields } from "../src/upload";
import { makeJpeg, makePalette } from "./fixtures";

const form = (entries: Record<string, string>) => ({ get: (k: string) => entries[k] ?? null });

function code(fn: () => unknown): string {
  try {
    fn();
  } catch (error) {
    if (error instanceof ApiError) return error.code;
    throw error;
  }
  return "ok";
}

describe("validateFields", () => {
  it("accepts and normalizes", () => {
    expect(validateFields(form({ name: "  My rice ", description: " hi ", tags: "dark, минимал ,dark" }))).toEqual({
      name: "My rice",
      description: "hi",
      tags: ["dark", "минимал"],
    });
  });

  it("rejects bad names, long descriptions, too many or invalid tags", () => {
    expect(code(() => validateFields(form({ name: "   " })))).toBe("invalid_preset");
    expect(code(() => validateFields(form({ name: "x".repeat(41) })))).toBe("invalid_preset");
    expect(code(() => validateFields(form({ name: "a\nb" })))).toBe("invalid_preset");
    expect(code(() => validateFields(form({ name: "a", description: "x".repeat(281) })))).toBe("invalid_preset");
    expect(code(() => validateFields(form({ name: "a", tags: "dark,light,minimal,colorful,pastel,nature" })))).toBe("invalid_preset");
    for (const tags of ["Dark", "a", "x".repeat(25), "-dark", "dark-", "two words", "a_b", "x!", "dark,,,Light"]) {
      expect(code(() => validateFields(form({ name: "a", tags })))).toBe("invalid_preset");
    }
    expect(code(() => validateFields(form({ name: "a", tags: "gothic,зима,lo-fi,y2k,cozy" })))).toBe("ok");
    expect(code(() => validateFields(form({ name: "a".repeat(40) })))).toBe("ok");
  });
});

describe("parsePresetText", () => {
  const base = () => ({
    format: 1,
    kind: "serpantinum-preset",
    name: "x",
    shellVersion: "1.2.3",
    palette: makePalette(),
    settings: { bar: { height: 40, beforeCommand: "rm" }, general: { language: "xx" }, launcher: { terminalCommand: "x", columns: 3 } },
    widgets: [{ type: "clock" }, { type: "image", src: "x" }],
  });

  it("re-sanitizes settings and widgets", () => {
    const parsed = parsePresetText(JSON.stringify(base()));
    expect(parsed.settings).toEqual({ bar: { height: 40 }, launcher: { columns: 3 } });
    expect(parsed.widgets).toEqual([{ type: "clock" }]);
    expect(parsed.shellVersion).toBe("1.2.3");
  });

  it("keeps the screen size the layout was made on", () => {
    expect(parsePresetText(JSON.stringify({ ...base(), canvas: { width: 2560, height: 1440 } })).canvas).toEqual({ width: 2560, height: 1440 });
    expect(parsePresetText(JSON.stringify({ ...base(), snapshot: { width: 1366, height: 768 } })).canvas).toEqual({ width: 1366, height: 768 });
    expect(parsePresetText(JSON.stringify({ ...base(), canvas: { width: 5, height: "x" } })).canvas).toEqual({ width: 1920, height: 1080 });
  });

  it("rejects wrong kind, format, palette and invalid JSON", () => {
    expect(code(() => parsePresetText("{"))).toBe("invalid_preset");
    expect(code(() => parsePresetText(JSON.stringify({ ...base(), kind: "x" })))).toBe("invalid_preset");
    expect(code(() => parsePresetText(JSON.stringify({ ...base(), format: 2 })))).toBe("invalid_preset");
    expect(code(() => parsePresetText(JSON.stringify({ ...base(), palette: { base: "#000000" } })))).toBe("invalid_preset");
    expect(code(() => parsePresetText("null"))).toBe("invalid_preset");
  });

  it("rejects oversized preset text", () => {
    expect(code(() => parsePresetText(" ".repeat(300 * 1024)))).toBe("too_large");
  });
});

describe("checkImage", () => {
  const limits = { maxBytes: 600 * 1024, maxWidth: 1920, maxHeight: 1200 };

  it("returns dimensions for a valid jpeg", () => {
    expect(checkImage(makeJpeg(1600, 900), limits, "Preview")).toEqual({ width: 1600, height: 900 });
  });

  it("rejects non-jpeg, oversized dimensions and oversized files", () => {
    expect(code(() => checkImage(new Uint8Array([0x89, 0x50, 0x4e, 0x47, 1, 2, 3]), limits, "Preview"))).toBe("invalid_image");
    expect(code(() => checkImage(makeJpeg(1921, 100), limits, "Preview"))).toBe("invalid_image");
    expect(code(() => checkImage(makeJpeg(100, 1201), limits, "Preview"))).toBe("invalid_image");
    expect(code(() => checkImage(new Uint8Array(limits.maxBytes + 1), limits, "Preview"))).toBe("too_large");
  });
});
