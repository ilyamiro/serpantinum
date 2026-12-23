import { describe, expect, it } from "vitest";
import { parseJpeg } from "../src/jpeg";
import { makeJpeg } from "./fixtures";

describe("parseJpeg", () => {
  it("reads dimensions from SOF0", () => {
    expect(parseJpeg(makeJpeg(3840, 2160))).toEqual({ width: 3840, height: 2160 });
    expect(parseJpeg(makeJpeg(1, 1))).toEqual({ width: 1, height: 1 });
  });

  it("reads dimensions from progressive SOF2 after APP and DQT segments", () => {
    const bytes = makeJpeg(800, 600);
    const idx = bytes.findIndex((b, i) => b === 0xff && bytes[i + 1] === 0xc0);
    bytes[idx + 1] = 0xc2;
    expect(parseJpeg(bytes)).toEqual({ width: 800, height: 600 });
  });

  it("skips DHT (C4), JPG (C8) and DAC (CC) markers", () => {
    const prefix = [0xff, 0xd8, 0xff, 0xc4, 0x00, 0x04, 0x00, 0x00];
    const sof = [0xff, 0xc1, 0x00, 0x0b, 0x08, 0x00, 0x20, 0x00, 0x40, 0x01, 0x01, 0x11, 0x00];
    expect(parseJpeg(new Uint8Array([...prefix, ...sof]))).toEqual({ width: 64, height: 32 });
  });

  it("rejects non-jpeg data", () => {
    expect(parseJpeg(new Uint8Array([0x89, 0x50, 0x4e, 0x47]))).toBeNull();
    expect(parseJpeg(new Uint8Array([]))).toBeNull();
    expect(parseJpeg(new Uint8Array([0xff, 0xd8]))).toBeNull();
  });

  it("rejects truncated and zero-dimension files", () => {
    const bytes = makeJpeg(100, 100);
    expect(parseJpeg(bytes.slice(0, 30))).toBeNull();
    expect(parseJpeg(makeJpeg(0, 10))).toBeNull();
  });

  it("returns null when scan data is reached before SOF", () => {
    expect(parseJpeg(new Uint8Array([0xff, 0xd8, 0xff, 0xda, 0x00, 0x04, 0x00, 0x00, 0x12, 0x34]))).toBeNull();
  });

  it("does not loop on malformed segment lengths", () => {
    expect(parseJpeg(new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x00, 0xff, 0xd9]))).toBeNull();
  });
});
