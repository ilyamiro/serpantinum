import re
import subprocess
import sys
from datetime import datetime, timezone

follow = sys.argv[1] == "-f"
plugin, own_path, shell_path = sys.argv[-3:]

OWN = re.compile(r"\d{4}-\d\d-\d\dT[\d:.]+Z ")
SHELL = re.compile(r"(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d+)\s+(\w+)\s+(?:[\w.]+: )?(.*)")
FILE = re.compile(r"(?:file://|@)?[^\s\"']*/" + re.escape(plugin) + r"/(?:rev-\d+/)?")


def own_entry(line):
    return line if OWN.match(line) else None


def shell_entry(line):
    match = SHELL.match(line)
    if not match:
        return None
    text = match[3]
    if text.startswith("[") or not FILE.search(text):
        return ""
    time = datetime.strptime(match[1], "%Y-%m-%d %H:%M:%S.%f").astimezone(timezone.utc)
    return f"{time:%Y-%m-%dT%H:%M:%S}.{time.microsecond // 1000:03d}Z {match[2]} {FILE.sub('', text)}"


class Source:
    def __init__(self, start):
        self.start = start
        self.current = ""
        self.last = ""

    def read(self, line):
        entry = self.start(line)
        if entry is not None:
            text = entry.split(" ", 1)[-1]
            if self.start is shell_entry and entry and text == self.last:
                entry = ""
            elif entry:
                self.last = text
            self.current = entry
            return entry
        return line if self.current and line else ""


def entries(path, source):
    found = []
    try:
        with open(path, encoding="utf-8", errors="replace") as file:
            for line in file:
                text = source.read(line.rstrip("\n"))
                if not text:
                    continue
                if text == source.current:
                    found.append([text])
                else:
                    found[-1].append(text)
    except OSError:
        pass
    return found


def show(line):
    print(line, flush=follow)


def run():
    paths = [p for p in (own_path, shell_path) if p]
    sources = {own_path: Source(own_entry), shell_path: Source(shell_entry)}
    known = sorted((e for p in paths for e in entries(p, sources[p])), key=lambda e: e[0].split(" ", 1)[0])
    for entry in known:
        for line in entry:
            show(line)
    if not follow:
        sys.exit(0 if known else 1)
    seen = {(entry[0], number, line) for entry in known for number, line in enumerate(entry)}
    sources = {own_path: Source(own_entry), shell_path: Source(shell_entry)}
    tail = subprocess.Popen(["tail", "-v", "-n", "+1", "-F", *paths], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, errors="replace")
    path = own_path
    number = 0
    for line in tail.stdout:
        line = line.rstrip("\n")
        header = re.fullmatch(r"==> (.*) <==", line)
        if header and header[1] in sources:
            path = header[1]
            continue
        source = sources[path]
        text = source.read(line)
        if not text:
            continue
        number = 0 if text == source.current else number + 1
        key = (source.current, number, text)
        if key not in seen:
            seen.add(key)
            show(text)


try:
    run()
except (KeyboardInterrupt, BrokenPipeError):
    sys.stderr.close()
