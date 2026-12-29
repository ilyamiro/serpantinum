import errno
import hashlib
import os
import platform
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import time
from pathlib import Path
from typing import Callable

from kind import check_layout_links, detect_kind, resolve_running_tree
from lock import EXIT_LOCK_BUSY, LockBusyError, UpdateLock
from manifest import (
    ManifestError,
    SUPPORTED_FORMAT,
    UnsupportedFormatError,
    parse_manifest_json,
    validate_bootstrap_manifest,
    validate_manifest,
)
from net import (
    NetworkError,
    build_file_url,
    download_verified_to_temp,
    fetch_bytes,
    manifest_url,
    run_parallel_downloads,
)
from paths import UpdatePaths, make_version_id, read_auto_update_setting
from status import UpdateLogger, atomic_write_text, read_status, write_status
from store import HashMismatchError, MODE_BITS, ObjectStore, sha256_file
from tree import (
    atomic_symlink,
    build_tree,
    link_or_copy,
    prune_base,
    read_link_target,
    read_tree_manifest,
    rmtree_readonly,
    verify_tree,
)
from versions import is_at_least, is_newer, is_valid_version


QUICKSHELL_VER_RE = re.compile(r"^[Qq]uickshell\s+(\d+\.\d+\.\d+)")
SPACE_MARGIN_BYTES = 50 * 1024 * 1024
BINARY_ESTIMATE_BYTES = 20 * 1024 * 1024


def current_arch() -> str:
    machine = platform.machine().lower()
    if machine in ("x86_64", "amd64"):
        return "x86_64"
    if machine in ("aarch64", "arm64"):
        return "aarch64"
    return machine


def read_state_kv(path: Path) -> dict[str, str]:
    result: dict[str, str] = {}
    try:
        for line in Path(path).read_text(encoding="utf-8").splitlines():
            stripped = line.strip()
            if not stripped or "=" not in stripped:
                continue
            key, val = stripped.split("=", 1)
            key = key.strip()
            val = val.strip().strip('"').strip("'")
            result[key] = val
    except OSError:
        pass
    return result


def read_system_rev(paths: UpdatePaths) -> int:
    kv = read_state_kv(paths.version_state_file)
    raw = kv.get("SERPANTINUM_SYSTEM_REV", "")
    try:
        return int(raw)
    except ValueError:
        return 0


def read_applied_migrations(paths: UpdatePaths) -> set[str]:
    try:
        lines = paths.migrations_applied_file.read_text(encoding="utf-8").splitlines()
        return {line.strip() for line in lines if line.strip()}
    except OSError:
        return set()


def read_blocked_version(paths: UpdatePaths) -> str | None:
    try:
        val = paths.blocked_file.read_text(encoding="utf-8").strip()
        return val or None
    except OSError:
        return None


def installed_quickshell_version() -> str | None:
    if not shutil.which("quickshell"):
        return None
    try:
        out = subprocess.check_output(["quickshell", "--version"], stderr=subprocess.DEVNULL, text=True, timeout=5)
    except (OSError, subprocess.SubprocessError):
        return None
    for line in out.splitlines():
        match = QUICKSHELL_VER_RE.match(line.strip())
        if match:
            return match.group(1)
    return None


def installed_ski_version(paths: UpdatePaths) -> str | None:
    if not shutil.which("ski"):
        return None
    stamp = paths.state_dir / "ski-version"
    try:
        val = stamp.read_text(encoding="utf-8").strip()
        return val if is_valid_version(val) else None
    except OSError:
        return None


def read_current_version_and_manifest(paths: UpdatePaths) -> tuple[str | None, dict | None]:
    manifest_data = None
    if paths.current_link.is_symlink():
        manifest_data = read_tree_manifest(paths.current_link)
        if isinstance(manifest_data, dict) and isinstance(manifest_data.get("version"), str):
            return manifest_data["version"], manifest_data
        for cand in (paths.current_link / "version.txt", paths.current_link / "src" / "version.txt"):
            try:
                val = cand.read_text(encoding="utf-8").strip()
                if val:
                    return val, manifest_data
            except OSError:
                continue

    manifest_data = read_tree_manifest(paths.tree_root)
    if isinstance(manifest_data, dict) and isinstance(manifest_data.get("version"), str):
        return manifest_data["version"], manifest_data
    for cand in (paths.tree_root / "version.txt", Path(__file__).resolve().parents[2] / "version.txt"):
        try:
            val = cand.read_text(encoding="utf-8").strip()
            if val:
                return val, manifest_data
        except OSError:
            continue

    kv = read_state_kv(paths.version_state_file)
    return kv.get("SERPANTINUM_VERSION") or None, manifest_data


def read_current_libexec_versions(current_manifest: dict | None) -> dict[str, str]:
    versions_map: dict[str, str] = {}
    if isinstance(current_manifest, dict):
        bins = current_manifest.get("binaries")
        if isinstance(bins, dict):
            for name, info in bins.items():
                if isinstance(info, dict) and isinstance(info.get("version"), str):
                    versions_map[name] = info["version"]
    return versions_map


def _pending_matches_and_verifies(paths: UpdatePaths, store: ObjectStore, manifest_data: dict) -> bool:
    if not paths.pending_link.is_symlink():
        return False
    pending_dir = paths.pending_link.resolve()
    pending_manifest = read_tree_manifest(pending_dir)
    if not isinstance(pending_manifest, dict):
        return False
    if pending_manifest.get("version") != manifest_data.get("version"):
        return False
    if pending_manifest.get("commit") != manifest_data.get("commit"):
        return False
    return verify_tree(pending_dir, store, manifest_data, allow_copy=True)


def classify_manifest(
    paths: UpdatePaths,
    manifest_data: dict,
    kind_name: str,
    current_version: str | None,
    current_manifest: dict | None = None,
    arch_name: str | None = None,
    ignore_blocked: bool = False,
    qs_version: str | None = None,
    ski_version: str | None = None,
    qs_probe: bool = True,
    ski_probe: bool = True,
) -> dict:
    target_version = manifest_data["version"]

    if kind_name == "dev":
        return {"action": "stop", "state": "dev", "tier": None, "reasons": [], "update_available": False}

    if kind_name in ("nix", "package"):
        avail = bool(current_version and is_valid_version(current_version) and is_newer(target_version, current_version))
        return {
            "action": "stop",
            "state": "external",
            "tier": None,
            "reasons": [],
            "update_available": avail,
        }

    if kind_name == "legacy":
        return {
            "action": "stop",
            "state": "needs_installer",
            "tier": None,
            "reasons": ["legacy_layout"],
            "update_available": False,
        }

    links_ok, link_issues = check_layout_links(paths)
    if not links_ok:
        return {
            "action": "stop",
            "state": "needs_installer",
            "tier": None,
            "reasons": ["broken_links"],
            "link_issues": link_issues,
            "update_available": False,
        }

    if current_version and is_valid_version(current_version) and not is_newer(target_version, current_version):
        return {"action": "stop", "state": "idle", "tier": None, "reasons": [], "update_available": False}

    if not ignore_blocked and read_blocked_version(paths) == target_version:
        return {"action": "stop", "state": "blocked", "tier": None, "reasons": [], "update_available": False}

    reasons: list[str] = []
    requires = manifest_data.get("requires", {})
    req_sys_rev = requires.get("system_rev", 1)
    if req_sys_rev > read_system_rev(paths):
        reasons.append("system_rev")

    actual_qs = qs_version if qs_version is not None else (installed_quickshell_version() if qs_probe else None)
    if actual_qs and is_valid_version(actual_qs) and not is_at_least(actual_qs, requires["quickshell"]):
        reasons.append("quickshell")

    actual_ski = ski_version if ski_version is not None else (installed_ski_version(paths) if ski_probe else None)
    if actual_ski and is_valid_version(actual_ski) and not is_at_least(actual_ski, requires["ski"]):
        reasons.append("ski")

    applied = read_applied_migrations(paths)
    for mig in manifest_data.get("migrations", []):
        if mig.get("scope") == "system" and mig["id"] not in applied:
            reasons.append(f"migration:{mig['id']}")

    arch = arch_name or current_arch()
    cur_bins = read_current_libexec_versions(current_manifest)
    for bin_name, bin_info in sorted(manifest_data.get("binaries", {}).items()):
        want_ver = bin_info.get("version")
        assets = bin_info.get("assets", {})
        if cur_bins.get(bin_name) != want_ver and arch not in assets:
            reasons.append(f"build:{bin_name}")

    tier = "system" if reasons else "simple"
    store = ObjectStore(paths.objects_dir, paths.objects_tmp_dir)
    if _pending_matches_and_verifies(paths, store, manifest_data):
        return {
            "action": "keep_pending",
            "state": "ready",
            "tier": tier,
            "reasons": reasons,
            "update_available": True,
        }

    return {
        "action": "stage",
        "state": "available",
        "tier": tier,
        "reasons": reasons,
        "update_available": True,
    }


def _find_reusable_file(paths: UpdatePaths, rel_path: str, expected_size: int, expected_sha256: str) -> Path | None:
    if not paths.versions_dir.is_dir():
        return None
    for tree_dir in sorted(paths.versions_dir.iterdir()):
        if not tree_dir.is_dir() or tree_dir.name.endswith(".part"):
            continue
        candidate = tree_dir / rel_path
        try:
            st = os.lstat(candidate)
            if not os.path.isfile(candidate) or candidate.is_symlink():
                continue
            if st.st_size != expected_size:
                continue
            if sha256_file(candidate) == expected_sha256:
                return candidate
        except OSError:
            continue
    return None


def _check_free_space(base: Path, needed_bytes: int) -> bool:
    probe = base
    while not probe.exists() and probe != probe.parent:
        probe = probe.parent
    st = os.statvfs(probe)
    available = st.f_bavail * st.f_frsize
    required = int(needed_bytes * 1.2) + SPACE_MARGIN_BYTES
    return available >= required


def _extract_verified_binary(archive_path: Path, member_name: str, expected_bin_sha: str, store: ObjectStore) -> Path:
    with tarfile.open(archive_path, "r:gz") as tf:
        target_member = None
        for m in tf.getmembers():
            norm = m.name.lstrip("./")
            if m.name == member_name or norm == member_name:
                target_member = m
                break
        if target_member is None or not target_member.isfile():
            raise ManifestError(f"member {member_name} not found in archive {archive_path.name}")
        with tempfile.TemporaryDirectory(prefix="bin-ext-", dir=str(store.tmp_dir)) as ext_dir:
            extract_kwargs = {"path": ext_dir, "members": [target_member]}
            if hasattr(tarfile, "data_filter"):
                extract_kwargs["filter"] = "data"
            tf.extractall(**extract_kwargs)
            extracted = Path(ext_dir) / target_member.name
            if not extracted.is_file():
                extracted = Path(ext_dir) / target_member.name.lstrip("./")
            obj_path, _ = store.put_file(extracted, expected_bin_sha, "755")
            return obj_path


def _write_error(
    paths: UpdatePaths,
    logger: UpdateLogger,
    kind_name: str,
    current_version: str | None,
    target_version: str | None,
    tier: str | None,
    reasons: list[str],
    code: str,
    message: str,
) -> int:
    logger.error(f"stage failed ({code}): {message}")
    write_status(
        paths.status_file,
        {
            "state": "error",
            "kind": kind_name,
            "current": current_version,
            "target": target_version,
            "tier": tier,
            "reasons": reasons,
            "error_code": code,
            "error_message": message,
        },
    )
    return 1


def stage_manifest(
    paths: UpdatePaths,
    manifest_path: Path,
    origin: str = "self",
    logger: UpdateLogger | None = None,
    progress_cb: Callable[[int, int, int, int], None] | None = None,
    arch_name: str | None = None,
    qs_version: str | None = None,
    ski_version: str | None = None,
    qs_probe: bool = True,
    ski_probe: bool = True,
) -> int:
    logger = logger or UpdateLogger(paths.log_file, paths.log_rotated_file)
    try:
        lock_ctx = UpdateLock(paths.lock_file, blocking=False).acquire()
    except LockBusyError:
        logger.info("stage skipped: update lock is held")
        return EXIT_LOCK_BUSY

    try:
        current_version, current_manifest = read_current_version_and_manifest(paths)
        running_tree = resolve_running_tree(paths)
        kind_name = detect_kind(running_tree, base=paths.base)

        try:
            raw = parse_manifest_json(Path(manifest_path).read_bytes())
            manifest_data = validate_manifest(raw)
        except UnsupportedFormatError as exc:
            return _write_error(paths, logger, kind_name, current_version, None, None, [], "unsupported", str(exc))
        except (ManifestError, OSError) as exc:
            return _write_error(paths, logger, kind_name, current_version, None, None, [], "invalid_manifest", str(exc))

        target_version = manifest_data["version"]
        engine_version = current_version or target_version
        classification = classify_manifest(
            paths,
            manifest_data,
            kind_name=kind_name,
            current_version=current_version,
            current_manifest=current_manifest,
            arch_name=arch_name,
            ignore_blocked=(origin == "cli"),
            qs_version=qs_version,
            ski_version=ski_version,
            qs_probe=qs_probe,
            ski_probe=ski_probe,
        )

        tier = classification.get("tier")
        reasons = classification.get("reasons", [])
        action = classification["action"]

        if action == "stop":
            st = classification["state"]
            if st == "needs_installer":
                write_status(
                    paths.status_file,
                    {
                        "state": "needs_installer",
                        "kind": kind_name,
                        "current": current_version,
                        "target": target_version,
                        "reasons": reasons,
                    },
                )
                return 3
            if st == "blocked":
                return 0
            write_status(
                paths.status_file,
                {
                    "state": st,
                    "kind": kind_name,
                    "current": current_version,
                    "target": target_version if st == "external" and classification.get("update_available") else None,
                    "tier": None,
                    "reasons": [],
                },
            )
            return 0

        if action == "keep_pending":
            write_status(
                paths.status_file,
                {
                    "state": "ready",
                    "kind": kind_name,
                    "current": current_version,
                    "target": target_version,
                    "tier": tier,
                    "reasons": reasons,
                },
            )
            return 0

        store = ObjectStore(paths.objects_dir, paths.objects_tmp_dir)
        store.ensure_dirs()

        to_download: list[dict] = []
        seen_objects: set[tuple[str, str]] = set()
        reused_count = 0

        for rel_path, entry in manifest_data["files"].items():
            if "symlink" in entry:
                continue
            sha = entry["sha256"]
            mode = entry["mode"]
            size = entry["size"]
            key = (sha, mode)
            if key in seen_objects:
                continue
            seen_objects.add(key)
            if store.exists(sha, mode):
                continue
            reusable = _find_reusable_file(paths, rel_path, size, sha)
            if reusable is not None:
                store.put_file(reusable, sha, mode, try_hardlink=True)
                reused_count += 1
                continue
            to_download.append(
                {
                    "path": rel_path,
                    "url": build_file_url(manifest_data["files_base"], rel_path),
                    "sha256": sha,
                    "mode": mode,
                    "size": size,
                }
            )

        arch = arch_name or current_arch()
        binaries_to_download: list[dict] = []
        libexec_objects: dict[str, tuple[str, str]] = {}

        for bin_name, bin_info in sorted(manifest_data.get("binaries", {}).items()):
            asset = bin_info.get("assets", {}).get(arch)
            if asset is not None:
                bin_sha = asset["binary_sha256"]
                libexec_objects[bin_name] = (bin_sha, "755")
                if not store.exists(bin_sha, "755"):
                    binaries_to_download.append(
                        {
                            "name": bin_name,
                            "url": asset["url"],
                            "sha256": asset["sha256"],
                            "member": asset["member"],
                            "binary_sha256": bin_sha,
                        }
                    )
            else:
                if paths.current_link.is_symlink():
                    cur_bin = paths.current_link / "libexec" / bin_name
                    cur_bins = read_current_libexec_versions(current_manifest)
                    if cur_bin.is_file() and cur_bins.get(bin_name) == bin_info.get("version"):
                        _, existing_sha = store.put_file(cur_bin, None, "755", try_hardlink=True)
                        libexec_objects[bin_name] = (existing_sha, "755")

        file_bytes_total = sum(item["size"] for item in to_download)
        needed_space = file_bytes_total + len(binaries_to_download) * BINARY_ESTIMATE_BYTES
        if not _check_free_space(paths.base, needed_space):
            return _write_error(
                paths,
                logger,
                kind_name,
                current_version,
                target_version,
                tier,
                reasons,
                "no_space",
                f"not enough free space in {paths.base}",
            )

        total_items = len(to_download) + len(binaries_to_download)
        write_status(
            paths.status_file,
            {
                "state": "downloading",
                "kind": kind_name,
                "current": current_version,
                "target": target_version,
                "tier": tier,
                "reasons": reasons,
                "progress": {
                    "files_done": 0,
                    "files_total": total_items,
                    "bytes_done": 0,
                    "bytes_total": file_bytes_total,
                },
            },
        )
        logger.info(
            f"staging {target_version} (tier={tier}, download_files={len(to_download)}, "
            f"download_bins={len(binaries_to_download)}, reused={reused_count})"
        )

        def report_progress(files_done: int, files_total: int, bytes_done: int, bytes_total: int) -> None:
            write_status(
                paths.status_file,
                {
                    "state": "downloading",
                    "kind": kind_name,
                    "current": current_version,
                    "target": target_version,
                    "tier": tier,
                    "reasons": reasons,
                    "progress": {
                        "files_done": files_done,
                        "files_total": total_items,
                        "bytes_done": bytes_done,
                        "bytes_total": bytes_total,
                    },
                },
                durable=False,
            )
            if progress_cb is not None:
                progress_cb(files_done, total_items, bytes_done, bytes_total)

        def download_file_worker(item: dict, on_chunk: Callable[[int], None]) -> None:
            tmp_file = download_verified_to_temp(
                url=item["url"],
                tmp_dir=store.tmp_dir,
                expected_sha256=item["sha256"],
                expected_size=item["size"],
                engine_version=engine_version,
                chunk_cb=on_chunk,
            )
            try:
                target_obj = store.object_path(item["sha256"], item["mode"])
                if target_obj.is_file():
                    tmp_file.unlink(missing_ok=True)
                else:
                    os.chmod(tmp_file, MODE_BITS[item["mode"]])
                    os.replace(tmp_file, target_obj)
            except BaseException:
                tmp_file.unlink(missing_ok=True)
                raise

        try:
            if to_download:
                run_parallel_downloads(
                    items=to_download,
                    worker_fn=download_file_worker,
                    total_bytes=file_bytes_total,
                    progress_cb=report_progress,
                    max_workers=6,
                    min_interval_sec=0.25,
                )

            files_base_done = len(to_download)
            for idx, bitem in enumerate(binaries_to_download, start=1):
                archive_tmp = download_verified_to_temp(
                    url=bitem["url"],
                    tmp_dir=store.tmp_dir,
                    expected_sha256=bitem["sha256"],
                    engine_version=engine_version,
                )
                try:
                    _extract_verified_binary(archive_tmp, bitem["member"], bitem["binary_sha256"], store)
                finally:
                    archive_tmp.unlink(missing_ok=True)
                report_progress(files_base_done + idx, total_items, file_bytes_total, file_bytes_total)

            vid = make_version_id(target_version, manifest_data["commit"])
            build_tree(
                paths=paths,
                store=store,
                manifest=manifest_data,
                version_id=vid,
                libexec_objects=libexec_objects,
                logger=logger,
            )
            atomic_symlink(paths.pending_link, f"versions/{vid}")
            write_status(
                paths.status_file,
                {
                    "state": "ready",
                    "kind": kind_name,
                    "current": current_version,
                    "target": target_version,
                    "tier": tier,
                    "reasons": reasons,
                    "origin": origin,
                    "progress": {
                        "files_done": total_items,
                        "files_total": total_items,
                        "bytes_done": file_bytes_total,
                        "bytes_total": file_bytes_total,
                    },
                },
            )
            prune_base(paths, store, logger=logger)
            logger.info(f"staged {vid} successfully (tier={tier})")
            return 0
        except HashMismatchError as exc:
            return _write_error(
                paths, logger, kind_name, current_version, target_version, tier, reasons, "hash_mismatch", str(exc)
            )
        except NetworkError as exc:
            return _write_error(
                paths, logger, kind_name, current_version, target_version, tier, reasons, "network", str(exc)
            )
        except OSError as exc:
            store.clean_tmp()
            code = "no_space" if exc.errno == errno.ENOSPC else "io_error"
            return _write_error(
                paths, logger, kind_name, current_version, target_version, tier, reasons, code, str(exc)
            )
        except Exception as exc:
            return _write_error(
                paths, logger, kind_name, current_version, target_version, tier, reasons, "stage_failed", str(exc)
            )
    finally:
        lock_ctx.release()


def bootstrap_and_stage(
    paths: UpdatePaths,
    manifest_raw: bytes,
    origin: str = "self",
    logger: UpdateLogger | None = None,
) -> int:
    logger = logger or UpdateLogger(paths.log_file, paths.log_rotated_file)
    current_version, _ = read_current_version_and_manifest(paths)
    running_tree = resolve_running_tree(paths)
    kind_name = detect_kind(running_tree, base=paths.base)

    try:
        parsed = parse_manifest_json(manifest_raw)
        validate_bootstrap_manifest(parsed)
    except ManifestError as exc:
        return _write_error(paths, logger, kind_name, current_version, None, None, [], "invalid_manifest", str(exc))

    target_version = parsed["version"]
    fmt = parsed["format"]
    engine_version = current_version or target_version

    if target_version == current_version:
        return _write_error(
            paths,
            logger,
            kind_name,
            current_version,
            target_version,
            None,
            [],
            "same_version",
            f"target version {target_version} equals running version",
        )

    store = ObjectStore(paths.objects_dir, paths.objects_tmp_dir)
    store.ensure_dirs()
    engine_cache_dir = paths.update_cache_dir / f"engine-{target_version}"
    fallback_state = {"logged": False, "used_copy": False}

    try:
        if engine_cache_dir.exists():
            rmtree_readonly(engine_cache_dir)
        engine_cache_dir.mkdir(parents=True, exist_ok=True)

        files_base = parsed["files_base"]
        files_map = parsed["files"]
        for rel_path in parsed["engine"]["files"]:
            entry = files_map[rel_path]
            sha = entry["sha256"]
            mode = entry["mode"]
            if not store.exists(sha, mode):
                url = build_file_url(files_base, rel_path)
                tmp_file = download_verified_to_temp(
                    url=url,
                    tmp_dir=store.tmp_dir,
                    expected_sha256=sha,
                    expected_size=entry.get("size"),
                    engine_version=engine_version,
                )
                try:
                    obj_path = store.object_path(sha, mode)
                    if obj_path.is_file():
                        tmp_file.unlink(missing_ok=True)
                    else:
                        os.chmod(tmp_file, MODE_BITS[mode])
                        os.replace(tmp_file, obj_path)
                except BaseException:
                    tmp_file.unlink(missing_ok=True)
                    raise
            obj_path = store.get(sha, mode)
            link_or_copy(obj_path, engine_cache_dir / rel_path, mode, fallback_state, logger=logger)

        manifest_tmp = engine_cache_dir / "manifest.json"
        manifest_tmp.write_bytes(manifest_raw)
        entry_script = engine_cache_dir / parsed["engine"]["entry"]

        logger.info(f"bootstrapping engine {target_version} from {entry_script}")
        proc = subprocess.run(
            [
                sys.executable,
                "-I",
                str(entry_script),
                "stage",
                "--manifest",
                str(manifest_tmp),
                "--base",
                str(paths.base),
                "--state",
                str(paths.state_dir),
                "--origin",
                origin,
            ],
        )
        if proc.returncode != 0 and fmt > SUPPORTED_FORMAT:
            cur_status = read_status(paths.status_file)
            if cur_status.get("state") != "error":
                return _write_error(
                    paths,
                    logger,
                    kind_name,
                    current_version,
                    target_version,
                    None,
                    [],
                    "unsupported",
                    f"bootstrapped engine failed for manifest format {fmt}",
                )
        return proc.returncode
    except HashMismatchError as exc:
        code = "unsupported" if fmt > SUPPORTED_FORMAT else "hash_mismatch"
        return _write_error(paths, logger, kind_name, current_version, target_version, None, [], code, str(exc))
    except NetworkError as exc:
        code = "unsupported" if fmt > SUPPORTED_FORMAT else "network"
        return _write_error(paths, logger, kind_name, current_version, target_version, None, [], code, str(exc))
    except Exception as exc:
        code = "unsupported" if fmt > SUPPORTED_FORMAT else "bootstrap_failed"
        return _write_error(paths, logger, kind_name, current_version, target_version, None, [], code, str(exc))


def check_for_update(
    paths: UpdatePaths,
    stage_if_auto: bool = False,
    origin: str = "self",
    logger: UpdateLogger | None = None,
    arch_name: str | None = None,
    qs_version: str | None = None,
    ski_version: str | None = None,
    qs_probe: bool = True,
    ski_probe: bool = True,
) -> tuple[dict, int]:
    logger = logger or UpdateLogger(paths.log_file, paths.log_rotated_file)
    current_version, current_manifest = read_current_version_and_manifest(paths)
    running_tree = resolve_running_tree(paths)
    kind_name = detect_kind(running_tree, base=paths.base)
    auto_update = read_auto_update_setting(paths)

    try:
        atomic_write_text(paths.last_check_file, f"{time.time()}\n", durable=False)
    except OSError:
        pass

    if kind_name == "dev":
        result = {
            "kind": "dev",
            "current": current_version,
            "available": None,
            "tier": None,
            "reasons": [],
            "state": "dev",
            "auto": auto_update,
        }
        return result, 0

    if kind_name == "legacy":
        write_status(
            paths.status_file,
            {
                "state": "needs_installer",
                "kind": "legacy",
                "current": current_version,
                "reasons": ["legacy_layout"],
            },
        )
        return {
            "kind": "legacy",
            "current": current_version,
            "available": None,
            "tier": None,
            "reasons": ["legacy_layout"],
            "state": "needs_installer",
            "auto": auto_update,
        }, 0

    if kind_name == "script":
        links_ok, link_issues = check_layout_links(paths)
        if not links_ok:
            write_status(
                paths.status_file,
                {
                    "state": "needs_installer",
                    "kind": "script",
                    "current": current_version,
                    "reasons": ["broken_links"],
                },
            )
            return {
                "kind": "script",
                "current": current_version,
                "available": None,
                "tier": None,
                "reasons": ["broken_links"],
                "link_issues": link_issues,
                "state": "needs_installer",
                "auto": auto_update,
            }, 0

    url = manifest_url()
    try:
        manifest_raw = fetch_bytes(
            url,
            engine_version=current_version or "0.0.0",
            cache_path=paths.manifest_cache_file,
            meta_path=paths.manifest_cache_meta_file,
        )
    except NetworkError as exc:
        logger.info(f"background check skipped ({exc})")
        existing = read_status(paths.status_file)
        state_val = existing.get("state") if existing.get("state") in ("ready", "rolled_back") else (
            "external" if kind_name in ("nix", "package") else "idle"
        )
        out = {
            "kind": kind_name,
            "current": current_version,
            "available": existing.get("target") if state_val == "ready" else None,
            "tier": existing.get("tier") if state_val == "ready" else None,
            "reasons": existing.get("reasons", []) if state_val == "ready" else [],
            "state": state_val,
            "auto": auto_update,
        }
        if state_val == "rolled_back":
            out["rolled_back_from"] = existing.get("rolled_back_from")
            out["rolled_back_to"] = existing.get("rolled_back_to")
            out["rollback_reason"] = existing.get("rollback_reason")
        return out, 0

    try:
        parsed = parse_manifest_json(manifest_raw)
        validate_bootstrap_manifest(parsed)
    except ManifestError as exc:
        logger.warn(f"invalid manifest during check: {exc}")
        return {
            "kind": kind_name,
            "current": current_version,
            "available": None,
            "tier": None,
            "reasons": [],
            "state": "idle",
            "auto": auto_update,
        }, 0

    target_version = parsed["version"]

    if parsed["format"] > SUPPORTED_FORMAT:
        if kind_name in ("nix", "package"):
            avail = target_version if (current_version and is_valid_version(current_version) and is_newer(target_version, current_version)) else None
            write_status(
                paths.status_file,
                {
                    "state": "external",
                    "kind": kind_name,
                    "current": current_version,
                    "target": avail,
                },
            )
            return {
                "kind": kind_name,
                "current": current_version,
                "available": avail,
                "tier": None,
                "reasons": [],
                "state": "external",
                "auto": auto_update,
            }, 0

        if current_version and is_valid_version(current_version) and not is_newer(target_version, current_version):
            return {
                "kind": kind_name,
                "current": current_version,
                "available": None,
                "tier": None,
                "reasons": [],
                "state": "idle",
                "auto": auto_update,
            }, 0

        if stage_if_auto and auto_update:
            rc = bootstrap_and_stage(paths, manifest_raw, origin=origin, logger=logger)
            st = read_status(paths.status_file)
            return {
                "kind": kind_name,
                "current": current_version,
                "available": target_version,
                "tier": st.get("tier"),
                "reasons": st.get("reasons", []),
                "state": st.get("state", "error"),
                "auto": auto_update,
                "error_code": st.get("error_code"),
                "error_message": st.get("error_message"),
            }, rc

        write_status(
            paths.status_file,
            {
                "state": "available",
                "kind": kind_name,
                "current": current_version,
                "target": target_version,
            },
        )
        return {
            "kind": kind_name,
            "current": current_version,
            "available": target_version,
            "tier": None,
            "reasons": [],
            "state": "available",
            "auto": auto_update,
        }, 0

    try:
        manifest_data = validate_manifest(parsed)
    except ManifestError as exc:
        logger.warn(f"manifest validation failed during check: {exc}")
        return {
            "kind": kind_name,
            "current": current_version,
            "available": None,
            "tier": None,
            "reasons": [],
            "state": "idle",
            "auto": auto_update,
        }, 0

    cls = classify_manifest(
        paths,
        manifest_data,
        kind_name=kind_name,
        current_version=current_version,
        current_manifest=current_manifest,
        arch_name=arch_name,
        ignore_blocked=False,
        qs_version=qs_version,
        ski_version=ski_version,
        qs_probe=qs_probe,
        ski_probe=ski_probe,
    )

    action = cls["action"]
    tier = cls.get("tier")
    reasons = cls.get("reasons", [])

    if action == "stop":
        st = cls["state"]
        avail = target_version if cls.get("update_available") else None
        if st == "blocked":
            existing = read_status(paths.status_file)
            state_out = existing.get("state") if existing.get("state") == "rolled_back" else "idle"
            out = {
                "kind": kind_name,
                "current": current_version,
                "available": None,
                "tier": None,
                "reasons": [],
                "state": state_out,
                "auto": auto_update,
            }
            if state_out == "rolled_back":
                out["rolled_back_from"] = existing.get("rolled_back_from")
                out["rolled_back_to"] = existing.get("rolled_back_to")
                out["rollback_reason"] = existing.get("rollback_reason")
            return out, 0
        if st == "external":
            write_status(
                paths.status_file,
                {
                    "state": "external",
                    "kind": kind_name,
                    "current": current_version,
                    "target": avail,
                },
            )
        elif st == "idle":
            existing = read_status(paths.status_file)
            if existing.get("state") != "rolled_back":
                write_status(
                    paths.status_file,
                    {
                        "state": "idle",
                        "kind": kind_name,
                        "current": current_version,
                    },
                )
        return {
            "kind": kind_name,
            "current": current_version,
            "available": avail,
            "tier": tier,
            "reasons": reasons,
            "state": st,
            "auto": auto_update,
        }, 0

    if action == "keep_pending":
        write_status(
            paths.status_file,
            {
                "state": "ready",
                "kind": kind_name,
                "current": current_version,
                "target": target_version,
                "tier": tier,
                "reasons": reasons,
            },
        )
        return {
            "kind": kind_name,
            "current": current_version,
            "available": target_version,
            "tier": tier,
            "reasons": reasons,
            "state": "ready",
            "auto": auto_update,
        }, 0

    if stage_if_auto and auto_update:
        rc = bootstrap_and_stage(paths, manifest_raw, origin=origin, logger=logger)
        st = read_status(paths.status_file)
        return {
            "kind": kind_name,
            "current": current_version,
            "available": target_version,
            "tier": st.get("tier") or tier,
            "reasons": st.get("reasons") if st.get("reasons") is not None else reasons,
            "state": st.get("state", "error"),
            "auto": auto_update,
            "error_code": st.get("error_code"),
            "error_message": st.get("error_message"),
        }, rc

    write_status(
        paths.status_file,
        {
            "state": "available",
            "kind": kind_name,
            "current": current_version,
            "target": target_version,
            "tier": tier,
            "reasons": reasons,
        },
    )
    return {
        "kind": kind_name,
        "current": current_version,
        "available": target_version,
        "tier": tier,
        "reasons": reasons,
        "state": "available",
        "auto": auto_update,
    }, 0
