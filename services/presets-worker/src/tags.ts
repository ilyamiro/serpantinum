export const MAX_TAGS = 5;
export const TAG_LIMIT = 30;

const TAG_PATTERN = /^[\p{L}0-9](?:[\p{L}0-9-]*[\p{L}0-9])?$/u;

export function isValidTag(tag: string): boolean {
  const length = [...tag].length;
  return length >= 2 && length <= 24 && tag === tag.toLowerCase() && TAG_PATTERN.test(tag);
}
