#!/usr/bin/env python3
import argparse
import json
import os
import sys
import time
from pathlib import Path

SCRIPT_DIR = os.path.dirname(os.path.realpath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from activation import apply_update, confirm, post_activate, preflight, rollback
from cli import run_cli
from deploy_local import deploy_local
from kind import check_layout_links, detect_kind, resolve_running_tree
from migrations import mark_all_applied, run_pending_migrations
from net import NetworkError, fetch_bytes, manifest_url
from paths import UpdatePaths, read_auto_update_setting
from stage import (
    bootstrap_and_stage,
    check_for_update,
    read_current_version_and_manifest,
    stage_manifest,
)
from status import UpdateLogger, read_status
from store import ObjectStore
from tree import prune_base, read_link_target, read_tree_manifest, verify_tree


def get_pending_version(paths: UpdatePaths) -> str | None:
    if paths.pending_link.is_symlink():
        m = read_tree_manifest(paths.pending_link)
        if isinstance(m, dict) and isinstance(m.get("version"), str):
            return m["version"]
    return None


def cmd_status(args: argparse.Namespace) -> int:
    paths = UpdatePaths.resolve(base=args.base, state_dir=args.state, tree_root=args.tree_root)
    running_tree = resolve_running_tree(paths)
    kind = detect_kind(running_tree, base=paths.base)
    status = read_status(paths.status_file)
    current_ver, _ = read_current_version_and_manifest(paths)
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
            status["state"] = "needs_installer"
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


def cmd_check(args: argparse.Namespace) -> int:
    paths = UpdatePaths.resolve(base=args.base, state_dir=args.state, tree_root=args.tree_root)
    if args.delay:
        interval = 3600.0
        raw_iv = os.environ.get("SERPANTINUM_UPDATE_CHECK_INTERVAL", "").strip()
        if raw_iv:
            try:
                interval = max(1.0, float(raw_iv))
            except ValueError:
                pass
        try:
            last_ts = float(paths.last_check_file.read_text(encoding="utf-8").strip())
            remaining_ms = int(max(0.0, interval - (time.time() - last_ts)) * 1000)
        except (OSError, ValueError):
            remaining_ms = 0
        print(remaining_ms)
        return 0

    logger = UpdateLogger(paths.log_file, paths.log_rotated_file)
    result, rc = check_for_update(
        paths=paths,
        stage_if_auto=args.stage_if_auto,
        origin=args.origin,
        logger=logger,
    )
    if args.json:
        print(json.dumps(result, indent=2, sort_keys=True))
    else:
        print(f"state: {result['state']}")
        print(f"kind: {result['kind']}")
        print(f"current: {result['current'] or 'unknown'}")
        if result.get("available"):
            print(f"available: {result['available']}")
        if result.get("tier"):
            print(f"tier: {result['tier']}")
        if result.get("reasons"):
            print(f"reasons: {', '.join(result['reasons'])}")
    return rc


def cmd_stage(args: argparse.Namespace) -> int:
    paths = UpdatePaths.resolve(base=args.base, state_dir=args.state, tree_root=args.tree_root)
    logger = UpdateLogger(paths.log_file, paths.log_rotated_file)
    if args.manifest:
        return stage_manifest(
            paths=paths,
            manifest_path=Path(args.manifest),
            origin=args.origin,
            logger=logger,
        )
    current_ver, _ = read_current_version_and_manifest(paths)
    try:
        raw = fetch_bytes(
            manifest_url(),
            engine_version=current_ver or "0.0.0",
            cache_path=paths.manifest_cache_file,
            meta_path=paths.manifest_cache_meta_file,
        )
    except NetworkError as exc:
        from stage import _write_error
        running_tree = resolve_running_tree(paths)
        kind_name = detect_kind(running_tree, base=paths.base)
        return _write_error(paths, logger, kind_name, current_ver, None, None, [], "network", str(exc))
    return bootstrap_and_stage(paths=paths, manifest_raw=raw, origin=args.origin, logger=logger)


def cmd_prune(args: argparse.Namespace) -> int:
    paths = UpdatePaths.resolve(base=args.base, state_dir=args.state, tree_root=args.tree_root)
    store = ObjectStore(paths.objects_dir, paths.objects_tmp_dir)
    logger = UpdateLogger(paths.log_file, paths.log_rotated_file)
    summary = prune_base(paths, store, logger=logger)
    if args.json:
        print(json.dumps(summary, indent=2, sort_keys=True))
    return 0


def cmd_preflight(args: argparse.Namespace) -> int:
    paths = UpdatePaths.resolve(base=args.base, state_dir=args.state, tree_root=args.tree_root)
    logger = UpdateLogger(paths.log_file, paths.log_rotated_file)
    action = preflight(paths, logger=logger)
    print(action)
    return 0


def cmd_post_activate(args: argparse.Namespace) -> int:
    paths = UpdatePaths.resolve(base=args.base, state_dir=args.state, tree_root=args.tree_root)
    logger = UpdateLogger(paths.log_file, paths.log_rotated_file)
    action = post_activate(paths, logger=logger)
    print(action)
    return 0


def cmd_confirm(args: argparse.Namespace) -> int:
    paths = UpdatePaths.resolve(base=args.base, state_dir=args.state, tree_root=args.tree_root)
    logger = UpdateLogger(paths.log_file, paths.log_rotated_file)
    return confirm(paths, logger=logger)


def cmd_rollback(args: argparse.Namespace) -> int:
    paths = UpdatePaths.resolve(base=args.base, state_dir=args.state, tree_root=args.tree_root)
    logger = UpdateLogger(paths.log_file, paths.log_rotated_file)
    return rollback(paths, reason=args.reason, logger=logger, exit_code=args.exit_code)


def cmd_apply(args: argparse.Namespace) -> int:
    paths = UpdatePaths.resolve(base=args.base, state_dir=args.state, tree_root=args.tree_root)
    logger = UpdateLogger(paths.log_file, paths.log_rotated_file)
    return apply_update(paths, logger=logger)


def cmd_migrations(args: argparse.Namespace) -> int:
    paths = UpdatePaths.resolve(base=args.base, state_dir=args.state, tree_root=args.tree_root)
    logger = UpdateLogger(paths.log_file, paths.log_rotated_file)
    target_tree = Path(args.tree).resolve() if args.tree else (
        paths.current_link.resolve() if paths.current_link.is_symlink() else paths.tree_root
    )
    if args.mark_all:
        mark_all_applied(paths, target_tree)
        return 0
    ok, _, _ = run_pending_migrations(paths, target_tree, scope=args.scope, logger=logger)
    return 0 if ok else 1


def cmd_deploy_local(args: argparse.Namespace) -> int:
    paths = UpdatePaths.resolve(base=args.base, state_dir=args.state, tree_root=args.tree_root)
    logger = UpdateLogger(paths.log_file, paths.log_rotated_file)
    vid = deploy_local(
        paths=paths,
        repo_root=Path(args.root),
        version=args.version,
        commit=args.commit,
        libexec_dir=Path(args.libexec) if args.libexec else None,
        activate=args.activate,
        fresh=args.fresh,
        wait_message=args.wait_message,
        logger=logger,
    )
    print(vid)
    return 0


def cmd_cli(args: argparse.Namespace) -> int:
    paths = UpdatePaths.resolve(base=args.base, state_dir=args.state, tree_root=args.tree_root)
    return run_cli(paths, args.cli_args)


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="engine.py")
    parser.add_argument("--base", default=None)
    parser.add_argument("--state", default=None)
    parser.add_argument("--tree-root", default=None)
    sub = parser.add_subparsers(dest="command", required=True)

    p_status = sub.add_parser("status")
    p_status.add_argument("--base", default=argparse.SUPPRESS)
    p_status.add_argument("--state", default=argparse.SUPPRESS)
    p_status.add_argument("--tree-root", default=argparse.SUPPRESS)
    p_status.add_argument("--json", action="store_true")
    p_status.add_argument("--verify", action="store_true")
    p_status.set_defaults(func=cmd_status)

    p_check = sub.add_parser("check")
    p_check.add_argument("--base", default=argparse.SUPPRESS)
    p_check.add_argument("--state", default=argparse.SUPPRESS)
    p_check.add_argument("--tree-root", default=argparse.SUPPRESS)
    p_check.add_argument("--json", action="store_true")
    p_check.add_argument("--stage-if-auto", action="store_true")
    p_check.add_argument("--origin", default="self", choices=("self", "cli"))
    p_check.add_argument("--delay", action="store_true")
    p_check.set_defaults(func=cmd_check)

    p_stage = sub.add_parser("stage")
    p_stage.add_argument("--manifest", default=None)
    p_stage.add_argument("--base", default=argparse.SUPPRESS)
    p_stage.add_argument("--state", default=argparse.SUPPRESS)
    p_stage.add_argument("--tree-root", default=argparse.SUPPRESS)
    p_stage.add_argument("--origin", default="self", choices=("self", "cli"))
    p_stage.set_defaults(func=cmd_stage)

    p_prune = sub.add_parser("prune")
    p_prune.add_argument("--base", default=argparse.SUPPRESS)
    p_prune.add_argument("--state", default=argparse.SUPPRESS)
    p_prune.add_argument("--tree-root", default=argparse.SUPPRESS)
    p_prune.add_argument("--json", action="store_true")
    p_prune.set_defaults(func=cmd_prune)

    p_preflight = sub.add_parser("preflight")
    p_preflight.add_argument("--base", default=argparse.SUPPRESS)
    p_preflight.add_argument("--state", default=argparse.SUPPRESS)
    p_preflight.add_argument("--tree-root", default=argparse.SUPPRESS)
    p_preflight.set_defaults(func=cmd_preflight)

    p_post = sub.add_parser("post-activate")
    p_post.add_argument("--base", default=argparse.SUPPRESS)
    p_post.add_argument("--state", default=argparse.SUPPRESS)
    p_post.add_argument("--tree-root", default=argparse.SUPPRESS)
    p_post.set_defaults(func=cmd_post_activate)

    p_confirm = sub.add_parser("confirm")
    p_confirm.add_argument("--base", default=argparse.SUPPRESS)
    p_confirm.add_argument("--state", default=argparse.SUPPRESS)
    p_confirm.add_argument("--tree-root", default=argparse.SUPPRESS)
    p_confirm.set_defaults(func=cmd_confirm)

    p_rollback = sub.add_parser("rollback")
    p_rollback.add_argument("--base", default=argparse.SUPPRESS)
    p_rollback.add_argument("--state", default=argparse.SUPPRESS)
    p_rollback.add_argument("--tree-root", default=argparse.SUPPRESS)
    p_rollback.add_argument("--reason", default="manual")
    p_rollback.add_argument("--exit-code", type=int, default=None)
    p_rollback.set_defaults(func=cmd_rollback)

    p_apply = sub.add_parser("apply")
    p_apply.add_argument("--base", default=argparse.SUPPRESS)
    p_apply.add_argument("--state", default=argparse.SUPPRESS)
    p_apply.add_argument("--tree-root", default=argparse.SUPPRESS)
    p_apply.set_defaults(func=cmd_apply)

    p_mig = sub.add_parser("migrations")
    p_mig.add_argument("--base", default=argparse.SUPPRESS)
    p_mig.add_argument("--state", default=argparse.SUPPRESS)
    p_mig.add_argument("--tree-root", default=argparse.SUPPRESS)
    p_mig.add_argument("--tree", default=None)
    p_mig.add_argument("--scope", choices=("user", "system"), default="system")
    p_mig.add_argument("--mark-all", action="store_true")
    p_mig.set_defaults(func=cmd_migrations)

    p_deploy = sub.add_parser("deploy-local")
    p_deploy.add_argument("--base", default=argparse.SUPPRESS)
    p_deploy.add_argument("--state", default=argparse.SUPPRESS)
    p_deploy.add_argument("--tree-root", default=argparse.SUPPRESS)
    p_deploy.add_argument("--root", required=True)
    p_deploy.add_argument("--version", required=True)
    p_deploy.add_argument("--commit", default=None)
    p_deploy.add_argument("--libexec", default=None)
    p_deploy.add_argument("--activate", action="store_true")
    p_deploy.add_argument("--fresh", action="store_true")
    p_deploy.add_argument("--wait-message", default=None)
    p_deploy.set_defaults(func=cmd_deploy_local)

    p_cli = sub.add_parser("cli", add_help=False)
    p_cli.add_argument("--base", default=argparse.SUPPRESS)
    p_cli.add_argument("--state", default=argparse.SUPPRESS)
    p_cli.add_argument("--tree-root", default=argparse.SUPPRESS)
    p_cli.add_argument("cli_args", nargs=argparse.REMAINDER)
    p_cli.set_defaults(func=cmd_cli)

    return parser


def main(argv: list[str] | None = None) -> int:
    raw = list(sys.argv[1:] if argv is None else argv)
    if raw and raw[0] == "cli":
        return run_cli(UpdatePaths.resolve(), raw[1:])
    parser = build_parser()
    args = parser.parse_args(raw)
    return int(args.func(args))


if __name__ == "__main__":
    sys.exit(main())
