#!/usr/bin/env python3
import ctypes
import os
import select
import struct
import sys

IN_CLOSE_WRITE = 0x8
IN_MOVED = 0xC0
IN_CREATE = 0x100
IN_DELETE = 0x200
IN_ISDIR = 0x40000000
MASK = IN_CLOSE_WRITE | IN_MOVED | IN_CREATE | IN_DELETE

libc = ctypes.CDLL(None, use_errno=True)


def main():
    fd = libc.inotify_init1(os.O_CLOEXEC | os.O_NONBLOCK)
    if fd < 0:
        sys.exit(1)

    owners = {}
    parents = {}

    def watch(plugin, root):
        for path, dirs, _ in os.walk(root):
            dirs[:] = [d for d in dirs if d != ".git"]
            wd = libc.inotify_add_watch(fd, os.fsencode(path), MASK)
            if wd >= 0:
                owners[wd] = (plugin, path)

    for arg in sys.argv[1:]:
        plugin, _, root = arg.partition("=")
        watch(plugin, root)
        parent, name = os.path.split(root)
        parents.setdefault(libc.inotify_add_watch(fd, os.fsencode(parent), MASK), {})[name] = (plugin, root)

    poller = select.poll()
    poller.register(fd, select.POLLIN)
    poller.register(sys.stdout.fileno(), 0)
    while True:
        if any(ready != fd for ready, _ in poller.poll()):
            return
        data = os.read(fd, 65536)
        changed = set()
        pos = 0
        while pos < len(data):
            wd, mask, _, length = struct.unpack_from("iIII", data, pos)
            name = os.fsdecode(data[pos + 16:pos + 16 + length].rstrip(b"\0"))
            pos += 16 + length
            if name in parents.get(wd, {}) and mask & (IN_CREATE | IN_MOVED):
                plugin, root = parents[wd][name]
                watch(plugin, root)
                changed.add(plugin)
            if wd not in owners or name == ".git":
                continue
            plugin, path = owners[wd]
            if mask & IN_ISDIR and mask & (IN_CREATE | IN_MOVED):
                watch(plugin, os.path.join(path, name))
            elif mask & IN_CREATE:
                continue
            changed.add(plugin)
        for plugin in sorted(changed):
            print(plugin, flush=True)


if __name__ == "__main__":
    main()
