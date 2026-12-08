import { describe, expect, it } from "vitest";
import { ApiError } from "../src/errors";
import { checkClip, checkFont, checkImage, checkOverlay, checkVideo, checkWidgetImage, MAX_CLIP_BYTES, MAX_FONT_BYTES, MAX_VIDEO_BYTES, parsePresetText, validateFields } from "../src/upload";
import { videoFormat } from "../src/video";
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

describe("checkWidgetImage", () => {
  const png = (w: number, h: number) => {
    const bytes = new Uint8Array(33);
    bytes.set([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52]);
    new DataView(bytes.buffer).setUint32(16, w);
    new DataView(bytes.buffer).setUint32(20, h);
    return bytes;
  };

  it("accepts JPEG and PNG within limits", () => {
    expect(checkWidgetImage(makeJpeg(100, 50))).toEqual({ width: 100, height: 50, ext: "jpg" });
    expect(checkWidgetImage(png(64, 32))).toEqual({ width: 64, height: 32, ext: "png" });
  });

  it("rejects other formats and oversized images", () => {
    expect(code(() => checkWidgetImage(new Uint8Array([1, 2, 3])))).toBe("invalid_image");
    expect(code(() => checkWidgetImage(png(2049, 10)))).toBe("invalid_image");
    expect(code(() => checkWidgetImage(makeJpeg(10, 2049)))).toBe("invalid_image");
  });
});

describe("checkFont", () => {
  const font = (head: number[], size = 64) => {
    const bytes = new Uint8Array(size);
    bytes.set(head);
    return bytes;
  };

  it("detects TrueType, OpenType and collections from the header", () => {
    expect(checkFont(font([0, 1, 0, 0]))).toBe("ttf");
    expect(checkFont(font([0x74, 0x72, 0x75, 0x65]))).toBe("ttf");
    expect(checkFont(font([0x4f, 0x54, 0x54, 0x4f]))).toBe("otf");
    expect(checkFont(font([0x74, 0x74, 0x63, 0x66]))).toBe("ttc");
  });

  it("rejects other files, tiny files and oversized fonts", () => {
    expect(code(() => checkFont(font([0x77, 0x4f, 0x46, 0x46])))).toBe("invalid_font");
    expect(code(() => checkFont(font([0x89, 0x50, 0x4e, 0x47])))).toBe("invalid_font");
    expect(code(() => checkFont(font([0, 1, 0, 0], 8)))).toBe("invalid_font");
    expect(code(() => checkFont(font([0, 1, 0, 0], MAX_FONT_BYTES + 1)))).toBe("too_large");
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

  it("keeps image widgets only with a valid image reference", () => {
    const parsed = parsePresetText(
      JSON.stringify({
        ...base(),
        widgets: [
          { type: "image", wImage: "image-0", wImagePath: "/home/x/a.png" },
          { type: "image", wImage: "image-10" },
          { type: "image" },
          { type: "image", wImage: "image-0" },
          { type: "clock", wImage: "image-1" },
        ],
      }),
    );
    expect(parsed.widgets).toEqual([{ type: "image", wImage: "image-0" }, { type: "image", wImage: "image-0" }, { type: "clock" }]);
    expect(parsed.images).toEqual(["image-0"]);
  });

  it("keeps clip references only on video widgets", () => {
    const parsed = parsePresetText(
      JSON.stringify({
        ...base(),
        widgets: [
          { type: "video", wClip: "clip-0", imagePath: "/home/x/a.mp4" },
          { type: "video", wClip: "clip-10" },
          { type: "video" },
          { type: "clock", wClip: "clip-1" },
          { type: "image", wImage: "image-0", wClip: "clip-2" },
        ],
      }),
    );
    expect(parsed.widgets).toEqual([
      { type: "video", wClip: "clip-0" },
      { type: "video" },
      { type: "video" },
      { type: "clock" },
      { type: "image", wImage: "image-0" },
    ]);
    expect(parsed.clips).toEqual(["clip-0"]);
  });

  it("keeps a sanitized lockscreen layout and its image references", () => {
    const parsed = parsePresetText(
      JSON.stringify({
        ...base(),
        widgets: [{ type: "image", wImage: "image-0" }],
        lockscreen: {
          version: 3,
          ref: { w: 1920, h: "x" },
          panel: { x: -1, y: -1, w: 1280, h: 566, opacity: 0.8, extra: 1 },
          screen: [
            { objectName: "", itype: "clock", ivariant: "lockscreen", ix: 10, iy: 20, iw: 420, ih: 200, iimage: "" },
            { itype: "widget:image", iimage: "image-1" },
            { itype: "widget:image", iimage: "/home/x/a.png" },
            { itype: "widget:image", iimage: "image-10" },
            { ivariant: "x" },
          ],
          items: [{ itype: "password", ivariant: "filled", scriptPath: "/bin/x" }],
        },
      }),
    );
    expect(parsed.lockscreen).toEqual({
      version: 3,
      ref: { w: 1920 },
      panel: { x: -1, y: -1, w: 1280, h: 566, opacity: 0.8 },
      screen: [
        { itype: "clock", ivariant: "lockscreen", ix: 10, iy: 20, iw: 420, ih: 200, iimage: "" },
        { itype: "widget:image", iimage: "image-1" },
      ],
      items: [{ itype: "password", ivariant: "filled", iimage: "" }],
    });
    expect(parsed.images).toEqual(["image-0", "image-1"]);
  });

  it("leaves presets without a lockscreen untouched", () => {
    expect(parsePresetText(JSON.stringify(base())).lockscreen).toBeNull();
    expect(parsePresetText(JSON.stringify({ ...base(), lockscreen: { version: 2, screen: [] } })).lockscreen).toBeNull();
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

describe("videos", () => {
  const ascii = (text: string) => Array.from(text, (c) => c.charCodeAt(0));
  const mp4 = new Uint8Array([0, 0, 0, 24, ...ascii("ftypisom"), 0, 0, 2, 0]);
  const mov = new Uint8Array([0, 0, 0, 20, ...ascii("ftypqt  "), 0, 0, 2, 0]);
  const webm = new Uint8Array([0x1a, 0x45, 0xdf, 0xa3, 0x9f, 0x42, 0x82, 0x84, ...ascii("webm")]);
  const mkv = new Uint8Array([0x1a, 0x45, 0xdf, 0xa3, 0xa3, 0x42, 0x82, 0x88, ...ascii("matroska")]);

  it("detects formats from the header", () => {
    expect(videoFormat(mp4)).toBe("mp4");
    expect(videoFormat(mov)).toBe("mov");
    expect(videoFormat(webm)).toBe("webm");
    expect(videoFormat(mkv)).toBe("mkv");
    expect(videoFormat(makeJpeg(10, 10))).toBeNull();
    expect(videoFormat(new Uint8Array([0x1a, 0x45, 0xdf, 0xa3]))).toBeNull();
  });

  it("accepts videos up to the limit and rejects larger or unknown ones", async () => {
    expect(await checkVideo(new Blob([mp4]))).toBe("mp4");
    const big = new Blob([mp4, new Uint8Array(MAX_VIDEO_BYTES)]);
    await expect(checkVideo(big)).rejects.toMatchObject({ code: "too_large" });
    await expect(checkVideo(new Blob([makeJpeg(10, 10)]))).rejects.toMatchObject({ code: "invalid_video" });
  });

  it("checks the overlay is a PNG within the preview size", () => {
    const png = (w: number, h: number) => {
      const bytes = new Uint8Array(33);
      bytes.set([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52]);
      new DataView(bytes.buffer).setUint32(16, w);
      new DataView(bytes.buffer).setUint32(20, h);
      return bytes;
    };
    expect(code(() => checkOverlay(png(1600, 900), 1600, 900))).toBe("ok");
    expect(code(() => checkOverlay(png(1601, 900), 1600, 900))).toBe("invalid_image");
    expect(code(() => checkOverlay(makeJpeg(10, 10), 1600, 900))).toBe("invalid_image");
  });
});

describe("checkClip", () => {
  const mp4 = (size: number) => {
    const bytes = new Uint8Array(size);
    bytes.set([0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70, 0x69, 0x73, 0x6f, 0x6d]);
    return new Blob([bytes]);
  };

  it("accepts videos up to the clip limit and rejects larger or non-video files", async () => {
    expect(await checkClip(mp4(MAX_CLIP_BYTES))).toBe("mp4");
    await expect(checkClip(mp4(MAX_CLIP_BYTES + 1))).rejects.toMatchObject({ code: "too_large" });
    await expect(checkClip(new Blob([new Uint8Array(64)]))).rejects.toMatchObject({ code: "invalid_video" });
  });
});
