import hashlib
import json
import os
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

from lock import LockBusyError, UpdateLock
from manifest import (
    REQUIRED_BINARIES,
    SUPPORTED_FORMAT,
    collect_files_from_dir,
    extract_engine_spec,
    validate_manifest,
)
from migrations import mark_all_applied
from paths import UpdatePaths, make_version_id
from status import UpdateLogger, atomic_write_json, utc_now_iso, write_status
from store import ObjectStore
from tree import atomic_symlink, build_tree, prune_base, read_link_target, remove_link
from versions import is_valid_version, parse_version


NIX_VERSION_RE = re.compile(r'version\s*=\s*"(\d+\.\d+\.\d+)"')
QUICKSHELL_MIN_RE = re.compile(r'MIN_QUICKSHELL_VERSION="(\d+\.\d+\.\d+)"')
SKIVER_RE = re.compile(r"^_skiver=(\d+\.\d+\.\d+)$", re.MULTILINE)
COMMIT40_RE = re.compile(r"^[0-9a-f]{40}$")
LOCK_WAIT_TIMEOUT_SEC = 600.0


def _resolve_commit_40(repo_root: Path, raw_commit: str | None, files_map: dict) -> str:
    if raw_commit and COMMIT40_RE.match(raw_commit):
        return raw_commit
    if (repo_root / ".git").exists():
        try:
            full = subprocess.check_output(
                ["git", "-C", str(repo_root), "rev-parse", "HEAD"],
                stderr=subprocess.DEVNULL,
                text=True,
            ).strip()
            if COMMIT40_RE.match(full):
                return full
        except (OSError, subprocess.SubprocessError):
            pass
    seed = json.dumps(files_map, sort_keys=True).encode("utf-8")
    return hashlib.sha256(seed).hexdigest()[:40]


def _bundled_ski_version(repo_root: Path) -> str:
    """The Ski release the AUR package bundles, or no minimum at all when it cannot be read."""
    try:
        m = SKIVER_RE.search((repo_root / "packaging" / "aur" / "serpantinum" / "PKGBUILD").read_text(encoding="utf-8"))
    except OSError:
        m = None
    return m.group(1) if m and is_valid_version(m.group(1)) else "0.0.0"


def _read_local_requires(repo_root: Path) -> dict:
    sys_rev = 1
    ski_ver = _bundled_ski_version(repo_root)
    req_path = repo_root / "install" / "requirements.json"
    if req_path.is_file():
        try:
            req = json.loads(req_path.read_text(encoding="utf-8"))
            if isinstance(req.get("system_rev"), int) and req["system_rev"] >= 1:
                sys_rev = req["system_rev"]
            if isinstance(req.get("ski"), str) and is_valid_version(req["ski"]):
                ski_ver = req["ski"]
        except (OSError, ValueError):
            pass

    qs_ver = "0.3.0"
    deps_path = repo_root / "install" / "modules" / "deps.sh"
    if deps_path.is_file():
        try:
            m = QUICKSHELL_MIN_RE.search(deps_path.read_text(encoding="utf-8"))
            if m and is_valid_version(m.group(1)):
                qs_ver = m.group(1)
        except OSError:
            pass

    return {"system_rev": sys_rev, "quickshell": qs_ver, "ski": ski_ver}


def _read_local_daemon_pins(repo_root: Path) -> dict[str, str]:
    mapping = (
        ("serpantinum-core", "nix/core.nix", "0.9.0"),
        ("serpantinum-audio", "nix/audio.nix", "0.4.1"),
        ("serpantinum-gamma", "nix/gamma.nix", "0.7.1"),
    )
    pins: dict[str, str] = {}
    for name, nix_rel, default_ver in mapping:
        ver = default_ver
        nix_file = repo_root / nix_rel
        if nix_file.is_file():
            try:
                m = NIX_VERSION_RE.search(nix_file.read_text(encoding="utf-8"))
                if m and is_valid_version(m.group(1)):
                    ver = m.group(1)
            except OSError:
                pass
        pins[name] = ver
    return pins


def _locate_daemon_binary(bin_name: str, libexec_dir: Path | None, paths: UpdatePaths) -> Path | None:
    candidates: list[Path] = []
    if libexec_dir is not None:
        candidates.append(libexec_dir / bin_name)
    if paths.current_link.is_symlink():
        candidates.append(paths.current_link / "libexec" / bin_name)
    sys_bin = paths.system_bin_dir / bin_name
    if sys_bin.is_file() and not sys_bin.is_symlink():
        candidates.append(sys_bin)
    for cand in candidates:
        if cand.is_file():
            return cand
    return None


def deploy_local(
    paths: UpdatePaths,
    repo_root: Path,
    version: str,
    commit: str | None = None,
    libexec_dir: Path | None = None,
    activate: bool = True,
    fresh: bool = False,
    wait_message: str | None = None,
    logger: UpdateLogger | None = None,
) -> str:
    logger = logger or UpdateLogger(paths.log_file, paths.log_rotated_file)
    repo_root = Path(repo_root).resolve()
    version = version.strip().lstrip("v")
    parse_version(version)

    lock_ctx = UpdateLock(paths.lock_file, blocking=False)
    try:
        lock_ctx.acquire()
    except LockBusyError:
        msg = wait_message or "Waiting for a background update to finish..."
        print(msg, file=sys.stderr, flush=True)
        logger.info("installer waiting for update lock")
        lock_ctx = UpdateLock(paths.lock_file, blocking=True, timeout=LOCK_WAIT_TIMEOUT_SEC)
        lock_ctx.acquire()

    try:
        files_map, migrations = collect_files_from_dir(repo_root)
        commit_40 = _resolve_commit_40(repo_root, commit, files_map)
        requires = _read_local_requires(repo_root)
        pins = _read_local_daemon_pins(repo_root)
        engine_spec = extract_engine_spec(files_map)

        binaries = {name: {"version": ver, "assets": {}} for name, ver in pins.items()}
        manifest_data = {
            "format": SUPPORTED_FORMAT,
            "name": "serpantinum",
            "version": version,
            "tag": f"v{version}",
            "commit": commit_40,
            "created": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "files_base": f"https://raw.githubusercontent.com/ilyamiro/serpantinum/v{version}/",
            "engine": engine_spec,
            "requires": requires,
            "binaries": binaries,
            "migrations": migrations,
            "files": files_map,
        }
        validate_manifest(manifest_data)

        store = ObjectStore(paths.objects_dir, paths.objects_tmp_dir)
        store.ensure_dirs()

        batch_items: list[tuple[Path, str | None, str]] = [
            (repo_root / rel_path, entry["sha256"], entry["mode"])
            for rel_path, entry in files_map.items()
            if "symlink" not in entry
        ]
        libexec_names: list[str] = []
        for bin_name in REQUIRED_BINARIES:
            src_bin = _locate_daemon_binary(bin_name, libexec_dir, paths)
            if src_bin is not None:
                libexec_names.append(bin_name)
                batch_items.append((src_bin, None, "755"))

        batch_results = store.put_files_batch(batch_items)
        libexec_objects: dict[str, tuple[str, str]] = {}
        if libexec_names:
            for bin_name, (_, sha) in zip(libexec_names, batch_results[-len(libexec_names):]):
                libexec_objects[bin_name] = (sha, "755")

        vid = make_version_id(version, commit_40)
        target_tree = build_tree(
            paths=paths,
            store=store,
            manifest=manifest_data,
            version_id=vid,
            libexec_objects=libexec_objects,
            logger=logger,
        )

        if activate:
            old_rel = read_link_target(paths.current_link)
            new_rel = f"versions/{vid}"
            if old_rel and old_rel != new_rel:
                atomic_symlink(paths.previous_link, old_rel)
            atomic_symlink(paths.current_link, new_rel)
            remove_link(paths.pending_link)
            try:
                paths.blocked_file.unlink()
            except FileNotFoundError:
                pass

            if fresh:
                mark_all_applied(paths, target_tree)

            atomic_write_json(
                paths.activation_file,
                {
                    "from": (old_rel or "").removeprefix("versions/") or None,
                    "to": vid,
                    "from_version": None,
                    "to_version": version,
                    "origin": "installer",
                    "started": 0,
                    "confirmed": False,
                    "telemetry_sent": True,
                    "time": utc_now_iso(),
                },
            )
            write_status(
                paths.status_file,
                {
                    "state": "idle",
                    "kind": "script",
                    "current": version,
                },
            )
            prune_base(paths, store, logger=logger)

        logger.info(f"deploy-local built {vid} (activate={activate}, fresh={fresh})")
        return vid
    finally:
        lock_ctx.release()
