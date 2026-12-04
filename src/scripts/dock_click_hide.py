"""Temporarily move a dock window aside and restore it by compositor window ID."""

import argparse
import fcntl
import hashlib
import json
import os
import re
import socket
import subprocess
import sys
import tempfile
import time
from dataclasses import asdict, dataclass
from pathlib import Path


HOLDING_NAME = "serpantinum-dock-hidden"
HYPRLAND_HOLDING_NAME = f"special:{HOLDING_NAME}"
USE_NORMAL_CLICK = 3


@dataclass(frozen=True)
class Workspace:
    id: int
    name: str = ""
    output: str = ""
    index: int = 0
    active: bool = False
    focused: bool = False


@dataclass(frozen=True)
class Window:
    id: str
    workspace: Workspace
    identity: str
    focused: bool = False
    pinned: bool = False


def hyprctl(*args):
    result = subprocess.run(
        ["hyprctl", *args], text=True, capture_output=True, timeout=3, check=False
    )
    return result.stdout.strip(), result.returncode


def hypr_json(command):
    output, status = hyprctl("-j", command)
    if status:
        raise RuntimeError(f"hyprctl {command} failed")
    return json.loads(output)


class Hyprland:
    holder = HYPRLAND_HOLDING_NAME

    def __init__(self):
        self.instance = os.environ["HYPRLAND_INSTANCE_SIGNATURE"]
        self.lua = hyprctl("eval", "local active = hl")[0] == "ok"

    def snapshot(self):
        focused = self.normalize(hypr_json("activewindow").get("address", ""))
        last_workspace = {} if focused else hypr_json("activeworkspace")
        last_window = self.normalize(last_workspace.get("lastwindow", ""))
        windows = {}
        for item in hypr_json("clients"):
            address = self.normalize(item.get("address", ""))
            workspace = item.get("workspace", {})
            if not address or not workspace.get("name"):
                continue
            if not item.get("mapped", True):
                continue
            active = address == focused or (
                address == last_window and workspace["id"] == last_workspace.get("id")
                and not item.get("hidden", False)
            )
            windows[address] = Window(
                address,
                Workspace(workspace["id"], workspace["name"]),
                f"{item.get('pid')}:{item.get('initialClass') or item.get('class')}",
                active,
                item.get("pinned", False),
            )
        return windows, {}

    def normalize(self, value):
        address = str(value).strip().lower().removeprefix("address:").removeprefix("0x")
        address = address.lstrip("0")
        return f"0x{address}" if re.fullmatch(r"[0-9a-f]+", address) else None

    def holding_workspace(self, window, windows, workspaces, state, save):
        if window.pinned or window.workspace.name.startswith("special:"):
            return None
        visible = any(
            monitor.get("specialWorkspace", {}).get("name") == self.holder
            for monitor in hypr_json("monitors")
        )
        return None if visible else Workspace(-1, self.holder)

    def destination(self, origin, workspaces):
        return origin

    def move(self, window_id, workspace, focus):
        selector = f"address:{window_id}"
        if workspace.name.startswith("special:"):
            reference = workspace.name
        elif workspace.id > 0:
            reference = str(workspace.id)
        else:
            reference = f"name:{workspace.name}"

        if self.lua:
            action = (
                "hl.dsp.window.move({ window = %s, workspace = %s, follow = %s })"
                % (json.dumps(selector), json.dumps(reference, ensure_ascii=False), str(focus).lower())
            )
            output, status = hyprctl("dispatch", action)
        else:
            if "," in reference:
                raise RuntimeError("Hyprland's legacy workspace selector contains a comma")
            output, status = hyprctl("dispatch", "movetoworkspacesilent", f"{reference},{selector}")
        if status or output != "ok":
            raise RuntimeError(f"Hyprland could not move the window: {output}")

    def focus(self, window_id):
        selector = f"address:{window_id}"
        if self.lua:
            output, status = hyprctl("dispatch", f"hl.dsp.focus({{ window = {json.dumps(selector)} }})")
        else:
            output, status = hyprctl("dispatch", "focuswindow", selector)
        if status or output != "ok":
            raise RuntimeError(f"Hyprland could not focus the window: {output}")
        for attempt in range(4):
            if self.normalize(hypr_json("activewindow").get("address", "")) == window_id:
                return
            if attempt < 3:
                time.sleep(0.05)
        raise RuntimeError("Hyprland did not confirm window focus")

    def at_workspace(self, window, workspace):
        if workspace.name == self.holder or workspace.id < 1:
            return window.workspace.name == workspace.name
        return window.workspace.id == workspace.id

    def release_holding_workspace(self, state, windows, workspaces):
        pass


class Niri:
    holder = HOLDING_NAME

    def __init__(self):
        self.instance = os.environ["NIRI_SOCKET"]

    def request(self, value):
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as stream:
            stream.settimeout(3)
            stream.connect(self.instance)
            stream.sendall((json.dumps(value) + "\n").encode())
            with stream.makefile("r", encoding="utf-8") as reply:
                response = json.loads(reply.readline())
        if "Ok" not in response:
            raise RuntimeError(f"niri IPC: {response.get('Err', 'invalid reply')}")
        return response["Ok"]

    def action(self, operation, **args):
        self.request({"Action": {operation: args}})

    def snapshot(self):
        raw_workspaces = self.request("Workspaces")["Workspaces"]
        workspaces = {
            item["id"]: Workspace(
                item["id"], item.get("name") or "", item.get("output") or "",
                item["idx"], item["is_active"], item["is_focused"],
            )
            for item in raw_workspaces
        }
        windows = {}
        for item in self.request("Windows")["Windows"]:
            workspace = workspaces.get(item["workspace_id"])
            if workspace:
                window_id = str(item["id"])
                windows[window_id] = Window(
                    window_id, workspace, f"{item.get('pid')}:{item.get('app_id')}",
                    item["is_focused"],
                )
        return windows, workspaces

    def normalize(self, value):
        return value if re.fullmatch(r"[0-9]+", value) else None

    def holding_workspace(self, window, windows, workspaces, state, save):
        existing = next((ws for ws in workspaces.values() if ws.name == self.holder), None)
        if existing:
            return existing if state.get("holding") == existing.id and not existing.active else None

        occupied = {w.workspace.id for w in windows.values()}
        empty = [
            ws for ws in workspaces.values()
            if ws.output == window.workspace.output and not ws.name and not ws.active and ws.id not in occupied
        ]
        if not empty:
            return None
        target = max(empty, key=lambda ws: ws.index)
        state["holding"] = target.id
        save()
        self.action("SetWorkspaceName", name=self.holder, workspace={"Id": target.id})
        return Workspace(target.id, self.holder, target.output)

    def destination(self, origin, workspaces):
        original = workspaces.get(origin.id)
        if original and original.name != self.holder:
            return original
        candidates = [ws for ws in workspaces.values() if ws.name != self.holder]
        return (
            next((ws for ws in candidates if origin.name and ws.name == origin.name), None)
            or next((ws for ws in candidates if ws.active and ws.output == origin.output), None)
            or next((ws for ws in candidates if ws.focused), None)
        )

    def move(self, window_id, workspace, focus):
        self.action(
            "MoveWindowToWorkspace", window_id=int(window_id),
            reference={"Id": workspace.id}, focus=focus,
        )

    def focus(self, window_id):
        self.action("FocusWindow", id=int(window_id))

    def at_workspace(self, window, workspace):
        return window.workspace.id == workspace.id

    def release_holding_workspace(self, state, windows, workspaces):
        workspace = workspaces.get(state.get("holding"))
        if workspace is None or workspace.name != self.holder:
            state.pop("holding", None)
        elif not workspace.active and not any(w.workspace.id == workspace.id for w in windows.values()):
            self.action("UnsetWorkspaceName", workspace={"Id": workspace.id})
            state.pop("holding", None)


def write_state(path, state):
    with tempfile.NamedTemporaryFile("w", encoding="utf-8", dir=path.parent, delete=False) as output:
        temporary = Path(output.name)
        json.dump(state, output)
    try:
        temporary.replace(path)
    finally:
        temporary.unlink(missing_ok=True)


def confirm_move(backend, window_id, destination):
    for attempt in range(4):
        windows, workspaces = backend.snapshot()
        if window_id not in windows:
            return windows, workspaces
        if backend.at_workspace(windows[window_id], destination):
            return windows, workspaces
        if attempt < 3:
            time.sleep(0.05)
    raise RuntimeError("The compositor did not confirm the window move")


def handle_click(backend, path, candidates, allow_hide, restore_all=False, app=""):
    state = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
    records = state.setdefault("windows", {})

    def save():
        write_state(path, state)

    if not restore_all and not candidates and not any(app and rec.get("app") == app for rec in records.values()):
        return USE_NORMAL_CLICK

    windows, workspaces = backend.snapshot()
    stale = [
        window_id for window_id, item in records.items()
        if window_id not in windows or windows[window_id].identity != item["identity"]
        or windows[window_id].workspace.name != backend.holder
    ]
    if stale:
        for window_id in stale:
            del records[window_id]
        save()

    restore_ids = [
        window_id for window_id in reversed(records)
        if restore_all or window_id in candidates or (app and records[window_id].get("app") == app)
    ]
    for window_id in restore_ids:
        origin = Workspace(**records[window_id]["workspace"])
        destination = backend.destination(origin, workspaces)
        if not destination:
            raise RuntimeError("No available workspace for restoring the dock window")
        backend.move(window_id, destination, not restore_all)
        windows, workspaces = confirm_move(backend, window_id, destination)
        del records[window_id]
        save()
        if not restore_all and window_id in windows:
            backend.focus(window_id)
            break

    if restore_ids or restore_all:
        backend.release_holding_workspace(state, windows, workspaces)
        save()
        return 0

    window = next((w for w in windows.values() if w.focused and w.id in candidates), None)
    if not allow_hide or not window or window.workspace.name == backend.holder:
        return USE_NORMAL_CLICK
    destination = backend.holding_workspace(window, windows, workspaces, state, save)
    if destination is None:
        return USE_NORMAL_CLICK
    records[window.id] = {"identity": window.identity, "workspace": asdict(window.workspace), "app": app}
    save()
    backend.move(window.id, destination, False)
    confirm_move(backend, window.id, destination)
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("backend", choices=("niri", "hyprland"))
    parser.add_argument("mode", choices=("hide", "restore", "restore-all"))
    parser.add_argument("windows", nargs="?", default="[]")
    parser.add_argument("--app", default="", help="Desktop entry used to restore an app while its window list refreshes")
    args = parser.parse_args()

    try:
        backend = Niri() if args.backend == "niri" else Hyprland()
        key = hashlib.sha256(f"{args.backend}:{backend.instance}".encode()).hexdigest()[:20]
        runtime = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
        directory = runtime / "serpantinum-dock"
        directory.mkdir(mode=0o700, exist_ok=True)
        path = directory / f"{key}.json"
        window_ids = json.loads(args.windows)
        if not isinstance(window_ids, list):
            raise ValueError("Expected a list of compositor window IDs")
        candidates = {window_id for value in window_ids if (window_id := backend.normalize(str(value)))}
        with (directory / f"{key}.lock").open("a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            return handle_click(backend, path, candidates, args.mode == "hide", args.mode == "restore-all", args.app)
    except (KeyError, OSError, RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
        print(f"Dock window visibility: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
