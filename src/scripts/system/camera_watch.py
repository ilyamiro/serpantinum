#!/usr/bin/env python3
import ctypes
import json
import os
import re
import select
import struct
import sys

IN_ATTRIB = 0x4
IN_CLOSE = 0x18
IN_OPEN = 0x20
IN_CREATE = 0x100
IN_DELETE = 0x200

VIDEO_NAME = re.compile(r"video\d+")
FLATPAK_SCOPE = re.compile(r"app-flatpak-(.+)-\d+\.scope")
SCRIPT_HOSTS = re.compile(r"python[\d.]*|perl|bash|sh|node|java")
MEDIA_SERVERS = {"pipewire", "wireplumber"}

libc = ctypes.CDLL(None, use_errno=True)


def read(path):
    try:
        with open(path, "rb") as f:
            return f.read().decode("utf-8", "replace")
    except OSError:
        return ""


def is_camera(path):
    try:
        rdev = os.stat(path).st_rdev
    except OSError:
        return False
    data = read(f"/run/udev/data/c{os.major(rdev)}:{os.minor(rdev)}")
    return "E:ID_V4L_CAPABILITIES=" not in data or ":capture:" in data


def cameras():
    return {f"/dev/{n}" for n in os.listdir("/dev") if VIDEO_NAME.fullmatch(n) and is_camera(f"/dev/{n}")}


def clean(path):
    name = os.path.basename(path.removesuffix(" (deleted)"))
    wrapped = re.fullmatch(r"\.(.+)-wrapped_*", name)
    return wrapped.group(1) if wrapped else name


def app_names(pid):
    exe = clean(os.readlink(f"/proc/{pid}/exe"))
    names = []
    scope = FLATPAK_SCOPE.search(read(f"/proc/{pid}/cgroup"))
    if scope:
        names.append(re.sub(r"\\x([0-9a-f]{2})", lambda m: chr(int(m.group(1), 16)), scope.group(1)))
    if exe == "electron":
        for var in read(f"/proc/{pid}/environ").split("\0"):
            if var.startswith("CHROME_DESKTOP="):
                names.append(var.split("=", 1)[1].removesuffix(".desktop"))
    argv = read(f"/proc/{pid}/cmdline").split("\0")
    if SCRIPT_HOSTS.fullmatch(exe) and len(argv) > 1 and not argv[1].startswith("-"):
        names.append(clean(argv[1]))
    names.append(exe)
    return list(dict.fromkeys(n for n in names if n))


def users(paths):
    found = []
    if not paths:
        return found
    for pid in os.listdir("/proc"):
        if not pid.isdigit():
            continue
        try:
            fds = os.listdir(f"/proc/{pid}/fd")
        except OSError:
            continue
        for fd in fds:
            try:
                if os.readlink(f"/proc/{pid}/fd/{fd}") not in paths:
                    continue
                names = app_names(pid)
            except OSError:
                continue
            if names[-1] not in MEDIA_SERVERS and names not in found:
                found.append(names)
            break
    return sorted(found)


def main():
    fd = libc.inotify_init1(os.O_CLOEXEC | os.O_NONBLOCK)
    if fd < 0:
        sys.exit(1)

    def watch(path, mask):
        return libc.inotify_add_watch(fd, os.fsencode(path), mask)

    dev = watch("/dev", IN_CREATE | IN_DELETE | IN_ATTRIB)
    poller = select.poll()
    poller.register(fd, select.POLLIN)
    poller.register(sys.stdout.fileno(), 0)

    paths = set()
    refresh = True
    last = None
    while True:
        if refresh:
            paths = cameras()
            for path in paths:
                watch(path, IN_OPEN | IN_CLOSE)
        current = users(paths)
        if current != last:
            print(json.dumps(current), flush=True)
            last = current

        changed = refresh = False
        while not changed:
            if any(ready != fd for ready, _ in poller.poll()):
                return
            data = os.read(fd, 65536)
            pos = 0
            while pos < len(data):
                wd, _, _, length = struct.unpack_from("iIII", data, pos)
                name = data[pos + 16:pos + 16 + length].rstrip(b"\0").decode("utf-8", "replace")
                pos += 16 + length
                if wd != dev:
                    changed = True
                elif VIDEO_NAME.fullmatch(name):
                    changed = refresh = True


if __name__ == "__main__":
    main()
