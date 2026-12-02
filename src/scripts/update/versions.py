import re


STRICT_VERSION_RE = re.compile(r"^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$")
LOOSE_VERSION_RE = re.compile(r"(\d+)\.(\d+)\.(\d+)")


def parse_version(raw: str) -> tuple[int, int, int]:
    if not isinstance(raw, str):
        raise ValueError(f"invalid version type: {type(raw).__name__}")
    match = STRICT_VERSION_RE.match(raw)
    if not match:
        raise ValueError(f"invalid version: {raw!r}")
    return (int(match.group(1)), int(match.group(2)), int(match.group(3)))


def is_valid_version(raw: str) -> bool:
    try:
        parse_version(raw)
        return True
    except ValueError:
        return False


def compare_versions(a: str, b: str) -> int:
    va = parse_version(a)
    vb = parse_version(b)
    if va < vb:
        return -1
    if va > vb:
        return 1
    return 0


def is_newer(candidate: str, current: str) -> bool:
    return parse_version(candidate) > parse_version(current)


def is_at_least(installed: str, required: str) -> bool:
    return parse_version(installed) >= parse_version(required)


def extract_version(text: str) -> str | None:
    if not isinstance(text, str):
        return None
    match = LOOSE_VERSION_RE.search(text)
    if not match:
        return None
    return f"{int(match.group(1))}.{int(match.group(2))}.{int(match.group(3))}"
