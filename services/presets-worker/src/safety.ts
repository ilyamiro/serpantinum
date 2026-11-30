import allowlistJson from "../../../src/assets/community/allowlist.json";

export interface Allowlist {
  version: number;
  settings: { allow: string[]; deny: string[] };
  denyKeyPattern: string;
  widgets: { denyTypes: string[]; maxCount: number };
  limits: { maxDepth: number; maxString: number; maxArray: number };
}

export const allowlist: Allowlist = allowlistJson as Allowlist;

type Json = unknown;
type PathCheck = (segments: string[], value: unknown) => boolean;

function isPlainObject(value: unknown): value is Record<string, unknown> {
  if (value === null || typeof value !== "object" || Array.isArray(value)) return false;
  const proto = Object.getPrototypeOf(value);
  return proto === Object.prototype || proto === null;
}

function isPrefix(prefix: string[], full: string[]): boolean {
  if (prefix.length > full.length) return false;
  for (let i = 0; i < prefix.length; i++) if (prefix[i] !== full[i]) return false;
  return true;
}

function makeSettingsCheck(list: Allowlist): PathCheck {
  const allow = list.settings.allow.map((a) => a.split("."));
  const deny = list.settings.deny.map((d) => d.split("."));
  return (segments, value) => {
    for (const d of deny) if (isPrefix(d, segments)) return false;
    let walkable = false;
    for (const a of allow) {
      if (isPrefix(a, segments)) return true;
      if (isPrefix(segments, a)) walkable = true;
    }
    return walkable && isPlainObject(value);
  };
}

function walk(
  value: Json,
  segments: string[],
  depth: number,
  list: Allowlist,
  keyPattern: RegExp,
  check: PathCheck,
): Json | undefined {
  if (depth > list.limits.maxDepth) return undefined;
  if (value === null) return undefined;
  switch (typeof value) {
    case "string":
      return value.length > list.limits.maxString ? undefined : value;
    case "boolean":
      return value;
    case "number":
      return Number.isFinite(value) ? value : undefined;
    case "object":
      break;
    default:
      return undefined;
  }
  if (Array.isArray(value)) {
    const out: Json[] = [];
    for (const item of value.slice(0, list.limits.maxArray)) {
      const cleaned = walk(item, segments, depth + 1, list, keyPattern, check);
      if (cleaned !== undefined) out.push(cleaned);
    }
    return out;
  }
  if (!isPlainObject(value)) return undefined;
  const out: Record<string, Json> = {};
  for (const key of Object.keys(value)) {
    if (key === "__proto__") continue;
    if (keyPattern.test(key)) continue;
    const childSegments = [...segments, key];
    if (!check(childSegments, value[key])) continue;
    const cleaned = walk(value[key], childSegments, depth + 1, list, keyPattern, check);
    if (cleaned === undefined) continue;
    if (isPlainObject(cleaned) && Object.keys(cleaned).length === 0) continue;
    out[key] = cleaned;
  }
  return out;
}

export function sanitize(settings: unknown, list: Allowlist = allowlist): Record<string, Json> {
  if (!isPlainObject(settings)) return {};
  const keyPattern = new RegExp(list.denyKeyPattern, "i");
  const cleaned = walk(settings, [], 0, list, keyPattern, makeSettingsCheck(list));
  return isPlainObject(cleaned) ? (cleaned as Record<string, Json>) : {};
}

export function sanitizeWidgets(widgets: unknown, list: Allowlist = allowlist): Record<string, Json>[] {
  if (!Array.isArray(widgets)) return [];
  const keyPattern = new RegExp(list.denyKeyPattern, "i");
  const denied = new Set(list.widgets.denyTypes.map((t) => t.toLowerCase()));
  const out: Record<string, Json>[] = [];
  for (const entry of widgets) {
    if (out.length >= list.widgets.maxCount) break;
    if (!isPlainObject(entry)) continue;
    const type = entry.type;
    if (typeof type !== "string" || type === "" || denied.has(type.toLowerCase())) continue;
    const cleaned = walk(entry, [], 0, list, keyPattern, () => true);
    if (!isPlainObject(cleaned) || typeof cleaned.type !== "string") continue;
    out.push(cleaned as Record<string, Json>);
  }
  return out;
}
