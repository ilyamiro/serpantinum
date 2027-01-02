#!/usr/bin/env python3
import json
import os
import re
import sys
from pathlib import Path

SIZE = 128
KINDS = (".svg", ".png", ".xpm")


def icon_folders():
    home = Path.home()
    data = os.environ.get("XDG_DATA_HOME") or home / ".local/share"
    shared = (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")
    return [home / ".icons", *(Path(folder) / "icons" for folder in [data, *shared] if folder)]


def read_index(roots):
    sections = {}
    section = {}
    for root in roots:
        try:
            text = (root / "index.theme").read_text(errors="replace")
        except OSError:
            continue
        for line in text.splitlines():
            line = line.strip()
            if line.startswith("[") and line.endswith("]"):
                section = sections.setdefault(line[1:-1], {})
            elif "=" in line and not line.startswith("#"):
                key, _, value = line.partition("=")
                section.setdefault(key.strip(), value.strip())
        break
    return sections


def names(text):
    return [part.strip() for part in re.split("[,;]", text or "") if part.strip()]


def distance(section):
    def number(key, fallback):
        value = section.get(key, "")
        return int(value) if value.isdigit() else fallback

    size = number("Size", 48)
    low = high = size
    if section.get("Type") == "Scalable":
        low, high = number("MinSize", size), number("MaxSize", size)
    scale = number("Scale", 1)
    return max(low * scale - SIZE, SIZE - high * scale, 0)


def collect(theme):
    folders = list(dict.fromkeys(icon_folders()))
    places, icons, done, waiting = [], {}, [], [theme]
    while waiting:
        name = waiting.pop(0)
        if name in done or "/" in name or name in ("", ".", ".."):
            continue
        done.append(name)
        roots = [folder / name for folder in folders if (folder / name).is_dir()]
        index = read_index(roots)
        head = index.get("Icon Theme", {})
        waiting = [parent for parent in names(head.get("Inherits")) if parent != "hicolor"] + waiting
        if not waiting and "hicolor" not in done:
            waiting = ["hicolor"]
        parts = [part for part in names(head.get("Directories")) + names(head.get("ScaledDirectories")) if part in index]
        seen = set()
        for part in sorted(dict.fromkeys(parts), key=lambda part: distance(index[part])):
            for root in roots:
                real = os.path.realpath(root / part)
                if real in seen or re.search("[#%?]", real):
                    continue
                seen.add(real)
                try:
                    files = os.listdir(real)
                except OSError:
                    continue
                for kind in KINDS:
                    fresh = [file[:-4] for file in files if file.endswith(kind) and file[:-4] not in icons]
                    if not fresh:
                        continue
                    for icon in fresh:
                        icons[icon] = len(places)
                    places.append([f"{real}/", kind])
    return {"theme": theme, "places": places, "icons": icons}


print(json.dumps(collect(sys.argv[1]), separators=(",", ":")))
