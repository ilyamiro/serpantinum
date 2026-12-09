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
