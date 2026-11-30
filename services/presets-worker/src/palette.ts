export const PALETTE_KEYS = [
  "base",
  "mantle",
  "crust",
  "surface0",
  "surface1",
  "surface2",
  "overlay0",
  "overlay1",
  "overlay2",
  "text",
  "subtext0",
  "subtext1",
  "blue",
  "sapphire",
  "teal",
  "green",
  "yellow",
  "peach",
  "maroon",
  "red",
  "pink",
  "mauve",
] as const;

export const ACCENT_KEYS = ["base", "mauve", "blue", "green", "peach"] as const;

export type Palette = Record<(typeof PALETTE_KEYS)[number], string>;

const HEX = /^#[0-9a-fA-F]{6}$/;

export function normalizePalette(input: unknown): Palette | null {
  if (input === null || typeof input !== "object" || Array.isArray(input)) return null;
  const source = input as Record<string, unknown>;
  const out: Record<string, string> = {};
  for (const key of PALETTE_KEYS) {
    const value = source[key];
    if (typeof value !== "string" || !HEX.test(value)) return null;
    out[key] = value.toLowerCase();
  }
  return out as Palette;
}

export function accentOf(palette: Palette): string[] {
  return ACCENT_KEYS.map((key) => palette[key]);
}

function srgbToLinear(channel: number): number {
  const c = channel / 255;
  return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
}

export function hexToLab(hex: string): [number, number, number] {
  const r = srgbToLinear(parseInt(hex.slice(1, 3), 16));
  const g = srgbToLinear(parseInt(hex.slice(3, 5), 16));
  const b = srgbToLinear(parseInt(hex.slice(5, 7), 16));
  const x = (r * 0.4124564 + g * 0.3575761 + b * 0.1804375) / 0.95047;
  const y = r * 0.2126729 + g * 0.7151522 + b * 0.072175;
  const z = (r * 0.0193339 + g * 0.119192 + b * 0.9503041) / 1.08883;
  const f = (t: number) => (t > 216 / 24389 ? Math.cbrt(t) : (24389 / 27 * t + 16) / 116);
  const fx = f(x);
  const fy = f(y);
  const fz = f(z);
  return [116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)];
}

export function paletteDistance(a: Palette, b: Palette): number {
  let sum = 0;
  for (const key of PALETTE_KEYS) {
    const la = hexToLab(a[key]);
    const lb = hexToLab(b[key]);
    sum += Math.hypot(la[0] - lb[0], la[1] - lb[1], la[2] - lb[2]);
  }
  return sum / PALETTE_KEYS.length;
}

export const DUPLICATE_DISTANCE = 4;

export interface ExistingPreset {
  authorId: number;
  wallpaperSha256: string;
  palette: Palette;
}

export type DuplicateVerdict = "duplicate_own" | "duplicate_copy" | null;

export function findDuplicate(
  candidate: { authorId: number; wallpaperSha256: string; palette: Palette },
  existing: ExistingPreset[],
): DuplicateVerdict {
  let copy = false;
  for (const other of existing) {
    const sameWallpaper = other.wallpaperSha256 === candidate.wallpaperSha256;
    const close = paletteDistance(candidate.palette, other.palette) < DUPLICATE_DISTANCE;
    if (other.authorId === candidate.authorId) {
      if (sameWallpaper || close) return "duplicate_own";
    } else if (sameWallpaper && close) {
      copy = true;
    }
  }
  return copy ? "duplicate_copy" : null;
}

export const COLOR_FILTERS = ["red", "orange", "yellow", "green", "blue", "purple", "pink", "monochrome"] as const;

export type ColorFilter = (typeof COLOR_FILTERS)[number];

export function colorFilterOf(hex: string): ColorFilter {
  const r = parseInt(hex.slice(1, 3), 16) / 255;
  const g = parseInt(hex.slice(3, 5), 16) / 255;
  const b = parseInt(hex.slice(5, 7), 16) / 255;
  const max = Math.max(r, g, b);
  const d = max - Math.min(r, g, b);
  const s = max === 0 ? 0 : d / max;
  let h = 0;
  if (d > 0) h = max === r ? (g - b) / d + (g < b ? 6 : 0) : max === g ? (b - r) / d + 2 : (r - g) / d + 4;
  h *= 60;
  if (s < 0.05 || max < 0.08) return "monochrome";
  if (h < 15 || h >= 345) return "red";
  if (h < 45) return "orange";
  if (h < 75) return "yellow";
  if (h < 165) return "green";
  if (h < 260) return "blue";
  if (h < 315) return "purple";
  return "pink";
}

export function paletteColors(palette: Palette): ColorFilter[] {
  return [...new Set([colorFilterOf(palette.mauve), colorFilterOf(palette.blue)])];
}
