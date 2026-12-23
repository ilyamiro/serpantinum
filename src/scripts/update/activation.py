import json
import os
import subprocess
from pathlib import Path

from lock import UpdateLock
from migrations import run_pending_migrations
from paths import UpdatePaths
from stage import (
    installed_quickshell_version,
    installed_ski_version,
    read_applied_migrations,
    read_system_rev,
)
from status import UpdateLogger, atomic_write_json, atomic_write_text, read_status, utc_now_iso, write_status
from store import ObjectStore
from telemetry import send_update_done
from tree import atomic_symlink, prune_base, read_link_target, read_tree_manifest, remove_link
from versions import is_at_least, is_valid_version


LOCK_TIMEOUT_SEC = 30.0


def update_version_state_file(
    state_file: Path,
    new_version: str | None = None,
    previous_version: str | None = None,
    new_commit: str | None = None,
    system_rev: int | None = None,
) -> None:
    updates: dict[str, str] = {}
    if new_version is not None:
        updates["SERPANTINUM_VERSION"] = new_version
    if previous_version is not None:
        updates["PREVIOUS_VERSION"] = previous_version
    if new_commit is not None:
        updates["SERPANTINUM_COMMIT"] = new_commit
    if system_rev is not None:
        updates["SERPANTINUM_SYSTEM_REV"] = str(system_rev)

    if not updates:
        return

    existing_lines: list[str] = []
    if state_file.is_file():
        existing_lines = state_file.read_text(encoding="utf-8").splitlines()

    seen: set[str] = set()
    out_lines: list[str] = []
    for line in existing_lines:
        matched_key = None
        for key in updates:
            if line.startswith(f"{key}="):
                matched_key = key
                break
        if matched_key is not None:
            if matched_key not in seen:
                out_lines.append(f'{matched_key}="{updates[matched_key]}"')
                seen.add(matched_key)
        else:
            out_lines.append(line)

    for key, val in updates.items():
        if key not in seen:
            out_lines.append(f'{key}="{val}"')

    atomic_write_text(state_file, "\n".join(out_lines) + "\n")


def read_activation(paths: UpdatePaths) -> dict | None:
    try:
        data = json.loads(paths.activation_file.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else None
    except (OSError, ValueError):
        return None


def write_activation(paths: UpdatePaths, data: dict) -> None:
    atomic_write_json(paths.activation_file, data)


def clear_activation(paths: UpdatePaths) -> None:
    try:
        paths.activation_file.unlink()
    except FileNotFoundError:
        pass


def _tree_version_and_commit(tree_dir: Path) -> tuple[str | None, str | None]:
    m = read_tree_manifest(tree_dir)
    if isinstance(m, dict):
        ver = m.get("version")
        commit = m.get("commit")
        if isinstance(ver, str):
            return ver, commit if isinstance(commit, str) else None
    for cand in (tree_dir / "version.txt", tree_dir / "src" / "version.txt"):
        try:
            val = cand.read_text(encoding="utf-8").strip()
            if val:
                return val, None
        except OSError:
            continue
    return None, None


def _rollback_labels(
    failed_ver: str | None,
    failed_commit: str | None,
    restored_ver: str | None,
    restored_commit: str | None,
) -> tuple[str | None, str | None]:
    if failed_ver and failed_ver == restored_ver and failed_commit and restored_commit:
        return f"{failed_ver} ({failed_commit[:7]})", f"{restored_ver} ({restored_commit[:7]})"
    return failed_ver, restored_ver


def is_pending_activatable(
    paths: UpdatePaths,
    pending_dir: Path,
    qs_probe: bool = True,
    ski_probe: bool = True,
) -> bool:
    manifest_data = read_tree_manifest(pending_dir)
    if not isinstance(manifest_data, dict):
        return False

    requires = manifest_data.get("requires", {})
    req_sys_rev = requires.get("system_rev", 1)
    if req_sys_rev > read_system_rev(paths):
        return False

    applied = read_applied_migrations(paths)
    for mig in manifest_data.get("migrations", []):
        if mig.get("scope") == "system" and mig["id"] not in applied:
            return False

    if qs_probe:
        qs_ver = installed_quickshell_version()
        req_qs = requires.get("quickshell")
        if qs_ver and req_qs and is_valid_version(qs_ver) and is_valid_version(req_qs):
            if not is_at_least(qs_ver, req_qs):
                return False

    if ski_probe:
        ski_ver = installed_ski_version(paths)
        req_ski = requires.get("ski")
        if ski_ver and req_ski and is_valid_version(ski_ver) and is_valid_version(req_ski):
            if not is_at_least(ski_ver, req_ski):
                return False

    for bin_name in manifest_data.get("binaries", {}):
        if not (pending_dir / "libexec" / bin_name).is_file():
            return False

    return True


def _do_rollback_unlocked(
    paths: UpdatePaths,
    reason: str,
    logger: UpdateLogger,
    record_blocked: bool = True,
    exit_code: int | None = None,
) -> int:
    prev_rel = read_link_target(paths.previous_link)
    cur_rel = read_link_target(paths.current_link)
    if not prev_rel or not cur_rel:
        logger.error("rollback failed: no previous version available")
        return 1

    prev_dir = (paths.base / prev_rel).resolve()
    cur_dir = (paths.base / cur_rel).resolve()
    if not prev_dir.is_dir():
        logger.error(f"rollback failed: previous target missing ({prev_dir})")
        return 1

    failed_ver, failed_commit = _tree_version_and_commit(cur_dir)
    restored_ver, restored_commit = _tree_version_and_commit(prev_dir)
    failed_label, restored_label = _rollback_labels(failed_ver, failed_commit, restored_ver, restored_commit)

    atomic_symlink(paths.current_link, prev_rel)
    atomic_symlink(paths.previous_link, cur_rel)
    clear_activation(paths)

    update_version_state_file(
        paths.version_state_file,
        new_version=restored_ver,
        previous_version=failed_ver,
        new_commit=restored_commit,
    )

    if record_blocked and failed_ver:
        atomic_write_text(paths.blocked_file, f"{failed_ver}\n")

    err_code = "migration" if reason.startswith("migration:") else None
    err_msg = reason if reason.startswith("migration:") else None
    write_status(
        paths.status_file,
        {
            "state": "rolled_back",
            "kind": "script",
            "current": restored_ver,
            "rolled_back_from": failed_label,
            "rolled_back_to": restored_label,
            "rollback_reason": reason,
            "error_code": err_code,
            "error_message": err_msg,
        },
    )
    detail = f"reason={reason}" if exit_code is None else f"reason={reason}, exit_code={exit_code}"
    logger.warn(f"rolled back from {failed_label} to {restored_label} ({detail})")
    return 0


def preflight(
    paths: UpdatePaths,
    logger: UpdateLogger | None = None,
    qs_probe: bool = True,
    ski_probe: bool = True,
) -> str:
    logger = logger or UpdateLogger(paths.log_file, paths.log_rotated_file)
    with UpdateLock(paths.lock_file, blocking=True, timeout=LOCK_TIMEOUT_SEC):
        act = read_activation(paths)
        if paths.clean_stop_file.is_file():
            if act is not None and int(act.get("started", 0)) > 0:
                act["started"] = int(act["started"]) - 1
                write_activation(paths, act)
            paths.clean_stop_file.unlink()

        if act is not None and not act.get("confirmed") and int(act.get("started", 0)) >= 2:
            if _do_rollback_unlocked(paths, reason="never_confirmed", logger=logger) == 0:
                return "rollback"
            clear_activation(paths)
            return "run"

        if not paths.pending_link.is_symlink():
            return "run"

        pend_rel = read_link_target(paths.pending_link)
        cur_rel = read_link_target(paths.current_link)
        if not pend_rel or not cur_rel:
            return "run"

        pend_dir = (paths.base / pend_rel).resolve()
        cur_dir = (paths.base / cur_rel).resolve()
        if not pend_dir.is_dir():
            remove_link(paths.pending_link)
            return "run"

        if not is_pending_activatable(paths, pend_dir, qs_probe=qs_probe, ski_probe=ski_probe):
            return "run"

        old_ver, _ = _tree_version_and_commit(cur_dir)
        new_ver, new_commit = _tree_version_and_commit(pend_dir)
        st = read_status(paths.status_file)
        origin = st.get("origin") if st.get("origin") in ("self", "cli", "installer") else "self"

        write_activation(
            paths,
            {
                "from": cur_rel.removeprefix("versions/"),
                "to": pend_rel.removeprefix("versions/"),
                "from_version": old_ver,
                "to_version": new_ver,
                "origin": origin,
                "started": 0,
                "confirmed": False,
                "telemetry_sent": False,
                "time": utc_now_iso(),
            },
        )
        atomic_symlink(paths.previous_link, cur_rel)
        atomic_symlink(paths.current_link, pend_rel)
        remove_link(paths.pending_link)
        update_version_state_file(
            paths.version_state_file,
            new_version=new_ver,
            previous_version=old_ver,
            new_commit=new_commit,
        )
        logger.info(f"activated {pend_rel} (from {cur_rel}, origin={origin})")
        return "activate"


def post_activate(paths: UpdatePaths, logger: UpdateLogger | None = None, migration_timeout: float = 60.0) -> str:
    logger = logger or UpdateLogger(paths.log_file, paths.log_rotated_file)
    with UpdateLock(paths.lock_file, blocking=True, timeout=LOCK_TIMEOUT_SEC):
        act = read_activation(paths)
        if act is None or act.get("confirmed"):
            return "ok"

        act["started"] = int(act.get("started", 0)) + 1
        write_activation(paths, act)

        cur_dir = paths.current_link.resolve() if paths.current_link.is_symlink() else paths.tree_root
        ok, _, failed_id = run_pending_migrations(
            paths=paths,
            tree_root=cur_dir,
            scope="user",
            total_timeout=migration_timeout,
            logger=logger,
        )
        if not ok:
            reason = f"migration:{failed_id}" if failed_id else "migration:unknown"
            if _do_rollback_unlocked(paths, reason=reason, logger=logger) == 0:
                return "rollback"
            clear_activation(paths)
            return "ok"

        return "ok"


def confirm(paths: UpdatePaths, logger: UpdateLogger | None = None) -> int:
    if not paths.activation_file.is_file():
        return 0
    logger = logger or UpdateLogger(paths.log_file, paths.log_rotated_file)
    with UpdateLock(paths.lock_file, blocking=True, timeout=LOCK_TIMEOUT_SEC):
        act = read_activation(paths)
        if act is None:
            return 0

        cur_dir = paths.current_link.resolve() if paths.current_link.is_symlink() else paths.tree_root
        cur_ver, _ = _tree_version_and_commit(cur_dir)
        origin = act.get("origin") or "self"
        old_ver = act.get("from_version")
        already_sent = bool(act.get("telemetry_sent"))

        act["confirmed"] = True
        act["telemetry_sent"] = True
        write_activation(paths, act)

        if not already_sent and origin in ("self", "cli") and cur_ver:
            send_update_done(
                paths=paths,
                tree_root=cur_dir,
                new_version=cur_ver,
                old_version=old_ver,
                method=origin,
                logger=logger,
            )

        clear_activation(paths)
        write_status(
            paths.status_file,
            {
                "state": "idle",
                "kind": "script",
                "current": cur_ver,
            },
        )
        store = ObjectStore(paths.objects_dir, paths.objects_tmp_dir)
        prune_base(paths, store, logger=logger)
        logger.info(f"confirmed activation of {cur_ver}")
        return 0


def rollback(
    paths: UpdatePaths,
    reason: str = "manual",
    logger: UpdateLogger | None = None,
    exit_code: int | None = None,
) -> int:
    logger = logger or UpdateLogger(paths.log_file, paths.log_rotated_file)
    with UpdateLock(paths.lock_file, blocking=True, timeout=LOCK_TIMEOUT_SEC):
        return _do_rollback_unlocked(paths, reason=reason, logger=logger, exit_code=exit_code)


def apply_update(paths: UpdatePaths, logger: UpdateLogger | None = None) -> int:
    logger = logger or UpdateLogger(paths.log_file, paths.log_rotated_file)
    with UpdateLock(paths.lock_file, blocking=True, timeout=LOCK_TIMEOUT_SEC):
        cur_bin = paths.current_link / "bin" / "serpantinum"
        if not cur_bin.is_file():
            cur_bin = paths.tree_root / "bin" / "serpantinum"
        if not cur_bin.is_file():
            logger.error("apply failed: serpantinum binary not found")
            return 1

    versions_prefix = str(paths.versions_dir) + os.sep
    env = {
        key: value
        for key, value in os.environ.items()
        if not (key in ("SERPANTINUM_DIR", "MAIN_QML") and value.startswith(versions_prefix))
    }
    paths.log_file.parent.mkdir(parents=True, exist_ok=True)
    with open(paths.log_file, "ab") as log_handle, open(os.devnull, "rb") as devnull:
        subprocess.Popen(
            ["bash", "-c", 'sleep 0.2; "$1" restart', "_", str(cur_bin)],
            stdin=devnull,
            stdout=log_handle,
            stderr=log_handle,
            start_new_session=True,
            close_fds=True,
            env=env,
        )
    logger.info("scheduled detached shell restart to apply update")
    return 0
