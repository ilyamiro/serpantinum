import errno
import json
import os
import posixpath
import shutil
import stat
import uuid
from pathlib import Path

from manifest import validate_symlink_target
from paths import UpdatePaths, home_dir, xdg_data_home
from status import UpdateLogger, atomic_write_json
from store import MODE_BITS, ObjectStore, sha256_file


COPY_FALLBACK_ERRNOS = {
    errno.EXDEV,
    errno.EPERM,
    errno.EACCES,
    errno.ENOTSUP,
    errno.ENOSYS,
    errno.EMLINK,
}


def rmtree_readonly(path: Path) -> None:
    path = Path(path)
    if not path.exists() and not path.is_symlink():
        return
    if path.is_symlink() or path.is_file():
        path.unlink(missing_ok=True)
        return
    for root, dirs, files in os.walk(path, topdown=False, followlinks=False):
        root_p = Path(root)
        try:
            os.chmod(root_p, 0o700)
        except OSError:
            pass
        for name in files:
            fp = root_p / name
            try:
                fp.unlink()
            except OSError:
                try:
                    os.chmod(fp, 0o600)
                    fp.unlink()
                except OSError:
                    pass
        for name in dirs:
            dp = root_p / name
            if dp.is_symlink():
                dp.unlink(missing_ok=True)
            else:
                try:
                    dp.rmdir()
                except OSError:
                    pass
    shutil.rmtree(path, ignore_errors=True)


def atomic_symlink(link_path: Path, target: str) -> None:
    link_path = Path(link_path)
    link_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = link_path.parent / f".{link_path.name}.{os.getpid()}.{uuid.uuid4().hex[:8]}.tmp"
    try:
        os.symlink(target, tmp_path)
        os.replace(tmp_path, link_path)
    except BaseException:
        try:
            tmp_path.unlink(missing_ok=True)
        except OSError:
            pass
        raise


def read_link_target(link_path: Path) -> str | None:
    try:
        return os.readlink(link_path)
    except OSError:
        return None


def remove_link(link_path: Path) -> None:
    try:
        os.unlink(link_path)
    except FileNotFoundError:
        pass


def link_or_copy(src: Path, dst: Path, mode: str, fallback_state: dict, logger: UpdateLogger | None = None) -> bool:
    dst.parent.mkdir(parents=True, exist_ok=True)
    try:
        os.link(src, dst)
        return True
    except OSError as exc:
        if exc.errno not in COPY_FALLBACK_ERRNOS:
            raise
        if not fallback_state.get("logged"):
            fallback_state["logged"] = True
            if logger is not None:
                logger.warn(f"hardlink unavailable ({exc.strerror}); falling back to file copy")
        fallback_state["used_copy"] = True
        shutil.copyfile(src, dst)
        os.chmod(dst, MODE_BITS[mode])
        return False


def verify_tree(
    tree_dir: Path,
    store: ObjectStore,
    manifest: dict,
    libexec_objects: dict[str, tuple[str, str]] | None = None,
    allow_copy: bool = False,
) -> bool:
    tree_dir = Path(tree_dir)
    if not tree_dir.is_dir():
        return False
    manifest_file = tree_dir / ".manifest.json"
    if not manifest_file.is_file():
        return False

    tree_resolved = tree_dir.resolve()
    files = manifest.get("files", {})
    for rel_path, entry in files.items():
        dst = tree_dir / rel_path
        if "symlink" in entry:
            if not dst.is_symlink():
                return False
            actual_target = os.readlink(dst)
            if actual_target != entry["symlink"]:
                return False
            try:
                validate_symlink_target(rel_path, actual_target)
            except ValueError:
                return False
            parent_rel = posixpath.dirname(rel_path)
            norm_rel = posixpath.normpath(posixpath.join(parent_rel, actual_target)) if parent_rel else posixpath.normpath(actual_target)
            resolved_target = (tree_resolved / norm_rel).resolve()
            try:
                resolved_target.relative_to(tree_resolved)
            except ValueError:
                return False
        else:
            try:
                st = os.lstat(dst)
            except OSError:
                return False
            if not stat.S_ISREG(st.st_mode):
                return False
            obj_path = store.object_path(entry["sha256"], entry["mode"])
            if obj_path.is_file():
                obj_st = obj_path.stat()
                if st.st_ino == obj_st.st_ino and st.st_dev == obj_st.st_dev:
                    continue
                if not allow_copy:
                    return False
            elif not allow_copy:
                return False
            if sha256_file(dst) != entry["sha256"]:
                return False

    if libexec_objects:
        for bin_name, (sha256, mode) in libexec_objects.items():
            dst = tree_dir / "libexec" / bin_name
            try:
                st = os.lstat(dst)
            except OSError:
                return False
            if not stat.S_ISREG(st.st_mode):
                return False
            obj_path = store.object_path(sha256, mode)
            if obj_path.is_file():
                obj_st = obj_path.stat()
                if st.st_ino == obj_st.st_ino and st.st_dev == obj_st.st_dev:
                    continue
                if not allow_copy:
                    return False
            elif not allow_copy:
                return False
            if sha256_file(dst) != sha256:
                return False

    return True


def build_tree(
    paths: UpdatePaths,
    store: ObjectStore,
    manifest: dict,
    version_id: str,
    libexec_objects: dict[str, tuple[str, str]] | None = None,
    logger: UpdateLogger | None = None,
) -> Path:
    paths.versions_dir.mkdir(parents=True, exist_ok=True)
    target = paths.versions_dir / version_id

    if target.is_dir() and verify_tree(target, store, manifest, libexec_objects=libexec_objects, allow_copy=True):
        return target

    part = paths.versions_dir / f"{version_id}.part"
    if part.exists() or part.is_symlink():
        rmtree_readonly(part)
    part.mkdir(parents=True, exist_ok=True)

    fallback_state = {"logged": False, "used_copy": False}

    try:
        for rel_path, entry in manifest["files"].items():
            dst = part / rel_path
            if "symlink" in entry:
                dst.parent.mkdir(parents=True, exist_ok=True)
                os.symlink(entry["symlink"], dst)
            else:
                obj = store.get(entry["sha256"], entry["mode"])
                link_or_copy(obj, dst, entry["mode"], fallback_state, logger=logger)

        if libexec_objects:
            libexec_dir = part / "libexec"
            libexec_dir.mkdir(parents=True, exist_ok=True)
            for bin_name, (sha256, mode) in libexec_objects.items():
                obj = store.get(sha256, mode)
                dst = libexec_dir / bin_name
                link_or_copy(obj, dst, mode, fallback_state, logger=logger)

        atomic_write_json(part / ".manifest.json", manifest, mode=0o444)

        if not verify_tree(
            part,
            store,
            manifest,
            libexec_objects=libexec_objects,
            allow_copy=fallback_state["used_copy"],
        ):
            raise RuntimeError(f"tree verification failed for {version_id}")

        if target.exists() or target.is_symlink():
            rmtree_readonly(target)
        os.replace(part, target)
        return target
    except BaseException:
        rmtree_readonly(part)
        raise


def read_tree_manifest(tree_dir: Path) -> dict | None:
    try:
        return json.loads((Path(tree_dir) / ".manifest.json").read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None


def running_cmdlines() -> list[str]:
    cmdlines = []
    try:
        pids = [p for p in os.listdir("/proc") if p.isdigit()]
    except OSError:
        return cmdlines
    for pid in pids:
        try:
            raw = Path("/proc", pid, "cmdline").read_bytes()
        except OSError:
            continue
        if raw:
            cmdlines.append(raw.replace(b"\0", b" ").decode("utf-8", "replace"))
    return cmdlines


def is_in_use(path: Path, cmdlines: list[str]) -> bool:
    prefix = str(path) + os.sep
    return any(prefix in cmdline for cmdline in cmdlines)


def remove_flat_layout(paths: UpdatePaths, cmdlines: list[str]) -> int:
    base = paths.base.resolve()
    bases = [base]
    legacy = (home_dir() / ".local" / "share" / "serpantinum").resolve()
    if legacy != base and base == (xdg_data_home() / "serpantinum").resolve():
        bases.append(legacy)

    removed = 0
    for root in bases:
        for name in ("bin", "src"):
            flat = root / name
            if flat.is_dir() and not flat.is_symlink() and not is_in_use(flat, cmdlines):
                rmtree_readonly(flat)
                removed += 1
    if len(bases) > 1:
        try:
            legacy.rmdir()
        except OSError:
            pass
    return removed


def prune_base(paths: UpdatePaths, store: ObjectStore, logger: UpdateLogger | None = None) -> dict:
    protected: set[str] = set()
    for link in (paths.current_link, paths.previous_link, paths.pending_link):
        target = read_link_target(link)
        if target and target.startswith("versions/"):
            protected.add(target.split("/", 1)[1].rstrip("/"))

    cmdlines = running_cmdlines()
    removed_versions = 0
    if paths.versions_dir.is_dir():
        for entry in list(paths.versions_dir.iterdir()):
            if entry.name in protected or is_in_use(entry, cmdlines):
                continue
            rmtree_readonly(entry)
            removed_versions += 1

    removed_flat = remove_flat_layout(paths, cmdlines)

    removed_tmp = store.clean_tmp()
    removed_objects = store.gc_unreferenced()

    removed_cache = 0
    if paths.update_cache_dir.is_dir():
        engines = [
            e for e in paths.update_cache_dir.iterdir()
            if e.name.startswith("engine-") and e.is_dir()
        ]
        if len(engines) > 1:
            engines.sort(key=lambda p: p.stat().st_mtime, reverse=True)
            for old in engines[1:]:
                rmtree_readonly(old)
                removed_cache += 1

    if logger is not None:
        logger.rotate_if_needed()
    else:
        UpdateLogger(paths.log_file, paths.log_rotated_file).rotate_if_needed()

    return {
        "removed_versions": removed_versions,
        "removed_flat": removed_flat,
        "removed_tmp": removed_tmp,
        "removed_objects": removed_objects,
        "removed_cache": removed_cache,
    }
