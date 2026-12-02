#!/usr/bin/env python3
import argparse
import json
import os
import sys
from pathlib import Path

SCRIPT_DIR = os.path.dirname(os.path.realpath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from kind import check_layout_links, detect_kind
from paths import UpdatePaths, read_auto_update_setting
from status import read_status
from store import ObjectStore
from tree import read_link_target, read_tree_manifest, verify_tree


def _read_version_from_tree(tree_dir: Path) -> str | None:
    manifest = read_tree_manifest(tree_dir)
    if isinstance(manifest, dict) and isinstance(manifest.get("version"), str):
        return manifest["version"]
    for candidate in (tree_dir / "version.txt", tree_dir / "src" / "version.txt"):
        try:
            val = candidate.read_text(encoding="utf-8").strip()
            if val:
                return val
        except OSError:
            continue
    return None


def _read_version_from_state(state_file: Path) -> str | None:
    try:
        for line in state_file.read_text(encoding="utf-8").splitlines():
            if line.startswith("SERPANTINUM_VERSION="):
                val = line.split("=", 1)[1].strip().strip('"').strip("'")
                if val:
                    return val
    except OSError:
        pass
    return None


def get_current_version(paths: UpdatePaths) -> str | None:
    if paths.current_link.is_symlink():
        ver = _read_version_from_tree(paths.current_link)
        if ver:
            return ver
    ver = _read_version_from_tree(paths.tree_root)
    if ver:
        return ver
    return _read_version_from_state(paths.version_state_file)


def get_pending_version(paths: UpdatePaths) -> str | None:
    if paths.pending_link.is_symlink():
        return _read_version_from_tree(paths.pending_link)
    return None


def cmd_status(args: argparse.Namespace) -> int:
    paths = UpdatePaths.resolve(base=args.base, state_dir=args.state, tree_root=args.tree_root)
    kind = detect_kind(paths.tree_root, base=paths.base)
    status = read_status(paths.status_file)
    current_ver = get_current_version(paths)
    pending_ver = get_pending_version(paths)
    auto_update = read_auto_update_setting(paths)

    status["kind"] = kind
    if current_ver is not None:
        status["current"] = current_ver
    status["auto_update"] = auto_update
    status["pending"] = pending_ver
    status["current_id"] = (read_link_target(paths.current_link) or "").removeprefix("versions/") or None
    status["previous_id"] = (read_link_target(paths.previous_link) or "").removeprefix("versions/") or None
    status["pending_id"] = (read_link_target(paths.pending_link) or "").removeprefix("versions/") or None
    status["log_path"] = str(paths.log_file)

    if kind == "script":
        links_ok, link_issues = check_layout_links(paths)
        status["links_ok"] = links_ok
        if not links_ok:
            status["link_issues"] = link_issues
    elif kind == "legacy":
        status["state"] = "needs_installer"
    elif kind in ("nix", "package"):
        if status.get("state") == "idle":
            status["state"] = "external"
    elif kind == "dev":
        status["state"] = "dev"

    verify_ok = True
    if args.verify:
        store = ObjectStore(paths.objects_dir, paths.objects_tmp_dir)
        verified: dict[str, bool] = {}
        for label, link in (
            ("current", paths.current_link),
            ("previous", paths.previous_link),
            ("pending", paths.pending_link),
        ):
            if link.is_symlink():
                tree_dir = link.resolve()
                manifest = read_tree_manifest(tree_dir)
                ok = bool(manifest and verify_tree(tree_dir, store, manifest, allow_copy=True))
                verified[label] = ok
                if not ok:
                    verify_ok = False
        status["verified"] = verified

    if args.json:
        print(json.dumps(status, indent=2, sort_keys=True))
    else:
        print(f"state: {status['state']}")
        print(f"kind: {status['kind']}")
        print(f"current: {status['current'] or 'unknown'}")
        if status.get("target"):
            print(f"target: {status['target']}")
        if status.get("tier"):
            print(f"tier: {status['tier']}")
        if status.get("error_code"):
            print(f"error: {status['error_code']} ({status.get('error_message') or ''})")

    return 0 if verify_ok else 1


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="engine.py")
    parser.add_argument("--base", default=None)
    parser.add_argument("--state", default=None)
    parser.add_argument("--tree-root", default=None)
    sub = parser.add_subparsers(dest="command", required=True)

    p_status = sub.add_parser("status")
    p_status.add_argument("--json", action="store_true")
    p_status.add_argument("--verify", action="store_true")
    p_status.set_defaults(func=cmd_status)

    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    return int(args.func(args))


if __name__ == "__main__":
    sys.exit(main())
