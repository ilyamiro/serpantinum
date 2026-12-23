import hashlib
import json
import os
import posixpath
import re
import stat
import subprocess
from pathlib import Path

from versions import is_valid_version


SUPPORTED_FORMAT = 1
ALLOWED_TOP_DIRS = ("bin", "src", "install", "config", "compositors")
ALLOWED_ROOT_FILES = ("version.txt", "LICENSE.md")
EXCLUDED_PREFIXES = ("install/tests/",)
REQUIRED_BINARIES = ("serpantinum-core", "serpantinum-audio", "serpantinum-gamma")
VALID_MODES = ("644", "755")
ENGINE_PREFIX = "src/scripts/update/"
MIGRATIONS_PREFIX = "src/scripts/update/migrations/"

SHA256_RE = re.compile(r"^[0-9a-f]{64}$")
COMMIT_RE = re.compile(r"^[0-9a-f]{40}$")
MIGRATION_ID_RE = re.compile(r"^(\d{4})-([a-z0-9][a-z0-9-]*)$")
MIGRATION_SCOPE_RE = re.compile(r"^#\s*scope:\s*(user|system)\s*$")


class ManifestError(ValueError):
    pass


class UnsupportedFormatError(ManifestError):
    pass


def _reject_duplicate_keys(pairs: list[tuple[str, object]]) -> dict:
    result: dict = {}
    for key, value in pairs:
        if key in result:
            raise ManifestError(f"duplicate key in manifest: {key}")
        result[key] = value
    return result


def parse_manifest_json(raw: str | bytes) -> dict:
    if isinstance(raw, bytes):
        try:
            text = raw.decode("utf-8")
        except UnicodeDecodeError as exc:
            raise ManifestError(f"manifest is not valid UTF-8: {exc}") from exc
    else:
        text = raw
    try:
        data = json.loads(text, object_pairs_hook=_reject_duplicate_keys)
    except json.JSONDecodeError as exc:
        raise ManifestError(f"invalid manifest JSON: {exc}") from exc
    if not isinstance(data, dict):
        raise ManifestError("manifest root must be a JSON object")
    return data


def is_in_scope(rel_path: str) -> bool:
    if not rel_path or "\x00" in rel_path or "\\" in rel_path:
        return False
    if rel_path.startswith("/") or rel_path.endswith("/"):
        return False
    parts = rel_path.split("/")
    for part in parts:
        if part in ("", ".", "..", "__pycache__", ".git"):
            return False
    if parts[-1].endswith(".pyc") or parts[-1].endswith(".pyo"):
        return False
    for prefix in EXCLUDED_PREFIXES:
        if rel_path.startswith(prefix) or rel_path == prefix.rstrip("/"):
            return False
    if rel_path in ALLOWED_ROOT_FILES:
        return True
    return parts[0] in ALLOWED_TOP_DIRS


def validate_rel_path(rel_path: str) -> None:
    if not isinstance(rel_path, str):
        raise ManifestError("file path must be a string")
    if not is_in_scope(rel_path):
        raise ManifestError(f"invalid or out-of-scope path: {rel_path!r}")


def validate_symlink_target(rel_path: str, target: str) -> None:
    if not isinstance(target, str) or not target or "\x00" in target:
        raise ManifestError(f"invalid symlink target for {rel_path}: {target!r}")
    if target.startswith("/"):
        raise ManifestError(f"absolute symlink target forbidden for {rel_path}: {target!r}")
    parent = posixpath.dirname(rel_path)
    joined = posixpath.join(parent, target) if parent else target
    resolved = posixpath.normpath(joined)
    if resolved in ("", ".") or resolved.startswith("/") or resolved == ".." or resolved.startswith("../"):
        raise ManifestError(f"symlink target escapes tree for {rel_path}: {target!r}")


def validate_archive_member(member: str) -> None:
    if not isinstance(member, str) or not member or "\x00" in member or "\\" in member:
        raise ManifestError(f"invalid archive member: {member!r}")
    if member.startswith("/") or member.endswith("/"):
        raise ManifestError(f"invalid archive member path: {member!r}")
    for part in member.split("/"):
        if part in ("", ".", ".."):
            raise ManifestError(f"unsafe archive member path: {member!r}")


def validate_bootstrap_manifest(data: dict) -> dict:
    if not isinstance(data, dict):
        raise ManifestError("manifest must be a JSON object")

    fmt = data.get("format")
    if not isinstance(fmt, int) or isinstance(fmt, bool) or fmt < 1:
        raise ManifestError(f"invalid manifest format: {fmt!r}")

    version = data.get("version")
    if not isinstance(version, str) or not is_valid_version(version):
        raise ManifestError(f"invalid manifest version: {version!r}")

    files_base = data.get("files_base")
    if not isinstance(files_base, str) or not files_base.strip():
        raise ManifestError("manifest files_base must be a non-empty string")

    engine = data.get("engine")
    if not isinstance(engine, dict):
        raise ManifestError("manifest engine must be an object")
    entry = engine.get("entry")
    engine_files = engine.get("files")
    if not isinstance(entry, str):
        raise ManifestError("manifest engine.entry must be a string")
    validate_rel_path(entry)
    if not isinstance(engine_files, list) or not engine_files:
        raise ManifestError("manifest engine.files must be a non-empty list")
    seen_engine: set[str] = set()
    for path in engine_files:
        validate_rel_path(path)
        if path in seen_engine:
            raise ManifestError(f"duplicate path in engine.files: {path}")
        seen_engine.add(path)
    if entry not in seen_engine:
        raise ManifestError(f"engine.entry {entry!r} not listed in engine.files")

    files = data.get("files")
    if not isinstance(files, dict) or not files:
        raise ManifestError("manifest files must be a non-empty object")
    for path in engine_files:
        if path not in files:
            raise ManifestError(f"engine file missing from manifest files: {path}")
        fentry = files[path]
        if not isinstance(fentry, dict) or "symlink" in fentry:
            raise ManifestError(f"engine file must be a regular file: {path}")
        sha = fentry.get("sha256")
        if not isinstance(sha, str) or not SHA256_RE.match(sha):
            raise ManifestError(f"invalid sha256 for engine file {path}")
        mode = fentry.get("mode")
        if mode not in VALID_MODES:
            raise ManifestError(f"invalid mode for engine file {path}: {mode!r}")

    return data


def validate_manifest(data: dict) -> dict:
    validate_bootstrap_manifest(data)

    fmt = data["format"]
    if fmt > SUPPORTED_FORMAT:
        raise UnsupportedFormatError(f"unsupported manifest format: {fmt}")

    if data.get("name") != "serpantinum":
        raise ManifestError(f"unexpected manifest name: {data.get('name')!r}")

    tag = data.get("tag")
    if not isinstance(tag, str) or not tag.strip():
        raise ManifestError("manifest tag must be a non-empty string")

    commit = data.get("commit")
    if not isinstance(commit, str) or not COMMIT_RE.match(commit):
        raise ManifestError(f"invalid manifest commit: {commit!r}")

    created = data.get("created")
    if not isinstance(created, str) or not created.strip():
        raise ManifestError("manifest created must be a non-empty string")

    requires = data.get("requires")
    if not isinstance(requires, dict):
        raise ManifestError("manifest requires must be an object")
    sys_rev = requires.get("system_rev")
    if not isinstance(sys_rev, int) or isinstance(sys_rev, bool) or sys_rev < 1:
        raise ManifestError(f"invalid requires.system_rev: {sys_rev!r}")
    for req_key in ("quickshell", "ski"):
        req_ver = requires.get(req_key)
        if not isinstance(req_ver, str) or not is_valid_version(req_ver):
            raise ManifestError(f"invalid requires.{req_key}: {req_ver!r}")

    binaries = data.get("binaries")
    if not isinstance(binaries, dict):
        raise ManifestError("manifest binaries must be an object")
    for bin_name, bin_info in binaries.items():
        if not isinstance(bin_name, str) or not bin_name or "/" in bin_name or ".." in bin_name:
            raise ManifestError(f"invalid binary name: {bin_name!r}")
        if not isinstance(bin_info, dict):
            raise ManifestError(f"invalid binary entry for {bin_name}")
        bver = bin_info.get("version")
        if not isinstance(bver, str) or not is_valid_version(bver):
            raise ManifestError(f"invalid binary version for {bin_name}: {bver!r}")
        assets = bin_info.get("assets")
        if not isinstance(assets, dict):
            raise ManifestError(f"invalid binary assets for {bin_name}")
        for arch, asset in assets.items():
            if not isinstance(arch, str) or not arch:
                raise ManifestError(f"invalid arch key for {bin_name}")
            if not isinstance(asset, dict):
                raise ManifestError(f"invalid asset entry for {bin_name}/{arch}")
            url = asset.get("url")
            if not isinstance(url, str) or not url.strip():
                raise ManifestError(f"invalid asset url for {bin_name}/{arch}")
            for hash_key in ("sha256", "binary_sha256"):
                hval = asset.get(hash_key)
                if not isinstance(hval, str) or not SHA256_RE.match(hval):
                    raise ManifestError(f"invalid {hash_key} for {bin_name}/{arch}")
            validate_archive_member(asset.get("member"))

    files = data["files"]
    for rel_path, entry in files.items():
        validate_rel_path(rel_path)
        if not isinstance(entry, dict):
            raise ManifestError(f"file entry must be an object: {rel_path}")
        if "symlink" in entry:
            if set(entry.keys()) != {"symlink"}:
                raise ManifestError(f"symlink entry has extra keys: {rel_path}")
            validate_symlink_target(rel_path, entry["symlink"])
        else:
            sha = entry.get("sha256")
            size = entry.get("size")
            mode = entry.get("mode")
            if not isinstance(sha, str) or not SHA256_RE.match(sha):
                raise ManifestError(f"invalid sha256 for {rel_path}")
            if not isinstance(size, int) or isinstance(size, bool) or size < 0:
                raise ManifestError(f"invalid size for {rel_path}")
            if mode not in VALID_MODES:
                raise ManifestError(f"invalid mode for {rel_path}: {mode!r}")

    migrations = data.get("migrations")
    if not isinstance(migrations, list):
        raise ManifestError("manifest migrations must be a list")
    prev_num = -1
    seen_mig: set[str] = set()
    for mig in migrations:
        if not isinstance(mig, dict):
            raise ManifestError("migration entry must be an object")
        mid = mig.get("id")
        scope = mig.get("scope")
        if not isinstance(mid, str):
            raise ManifestError("migration id must be a string")
        m = MIGRATION_ID_RE.match(mid)
        if not m:
            raise ManifestError(f"invalid migration id: {mid!r}")
        num = int(m.group(1))
        if num <= prev_num:
            raise ManifestError(f"migrations must have strictly increasing numbers: {mid}")
        prev_num = num
        if mid in seen_mig:
            raise ManifestError(f"duplicate migration id: {mid}")
        seen_mig.add(mid)
        if scope not in ("user", "system"):
            raise ManifestError(f"invalid migration scope for {mid}: {scope!r}")
        mig_path = f"{MIGRATIONS_PREFIX}{mid}.sh"
        if mig_path not in files or "symlink" in files[mig_path]:
            raise ManifestError(f"migration script missing from manifest files: {mig_path}")

    return data


def parse_migration_scope(content: bytes, rel_path: str) -> str:
    try:
        text = content.decode("utf-8")
    except UnicodeDecodeError as exc:
        raise ManifestError(f"migration script is not UTF-8: {rel_path}") from exc
    for line in text.splitlines()[:10]:
        match = MIGRATION_SCOPE_RE.match(line)
        if match:
            return match.group(1)
    raise ManifestError(f"missing scope header in migration script: {rel_path}")


def _extract_migration_entry(rel_path: str, content: bytes) -> dict | None:
    if not rel_path.startswith(MIGRATIONS_PREFIX):
        return None
    name = rel_path[len(MIGRATIONS_PREFIX):]
    if "/" in name or not name.endswith(".sh"):
        return None
    mid = name[:-3]
    if not MIGRATION_ID_RE.match(mid):
        raise ManifestError(f"invalid migration filename: {rel_path}")
    scope = parse_migration_scope(content, rel_path)
    return {"id": mid, "scope": scope}


def _sort_and_validate_migrations(migrations: list[dict]) -> list[dict]:
    ordered = sorted(migrations, key=lambda item: item["id"])
    prev_num = -1
    for item in ordered:
        num = int(MIGRATION_ID_RE.match(item["id"]).group(1))
        if num <= prev_num:
            raise ManifestError(f"duplicate or non-increasing migration number: {item['id']}")
        prev_num = num
    return ordered


def extract_engine_spec(files_map: dict) -> dict:
    engine_files = sorted(
        path
        for path, entry in files_map.items()
        if path.startswith(ENGINE_PREFIX)
        and not path.startswith(MIGRATIONS_PREFIX)
        and "symlink" not in entry
    )
    return {
        "entry": "src/scripts/update/engine.py",
        "files": engine_files,
    }


def collect_files_from_dir(root: Path) -> tuple[dict, list[dict]]:
    root = Path(root).resolve()
    files: dict[str, dict] = {}
    migrations: list[dict] = []

    for root_file in ALLOWED_ROOT_FILES:
        fpath = root / root_file
        if fpath.is_symlink():
            target = os.readlink(fpath)
            validate_symlink_target(root_file, target)
            files[root_file] = {"symlink": target}
        elif fpath.is_file():
            data = fpath.read_bytes()
            mode = "755" if (fpath.stat().st_mode & 0o111) else "644"
            files[root_file] = {
                "sha256": hashlib.sha256(data).hexdigest(),
                "size": len(data),
                "mode": mode,
            }

    for top_dir in ALLOWED_TOP_DIRS:
        top_path = root / top_dir
        if not top_path.exists():
            continue
        for dirpath, dirnames, filenames in os.walk(top_path, followlinks=False):
            dirnames[:] = sorted(
                d for d in dirnames if d not in ("__pycache__", ".git")
            )
            rel_dir = Path(dirpath).relative_to(root).as_posix()
            if rel_dir == "install/tests" or rel_dir.startswith("install/tests/"):
                dirnames[:] = []
                continue
            for name in sorted(filenames):
                full_path = Path(dirpath) / name
                rel_path = full_path.relative_to(root).as_posix()
                if not is_in_scope(rel_path):
                    continue
                st = os.lstat(full_path)
                if stat.S_ISLNK(st.st_mode):
                    target = os.readlink(full_path)
                    validate_symlink_target(rel_path, target)
                    files[rel_path] = {"symlink": target}
                elif stat.S_ISREG(st.st_mode):
                    data = full_path.read_bytes()
                    mode = "755" if (st.st_mode & 0o111) else "644"
                    files[rel_path] = {
                        "sha256": hashlib.sha256(data).hexdigest(),
                        "size": len(data),
                        "mode": mode,
                    }
                    mig = _extract_migration_entry(rel_path, data)
                    if mig is not None:
                        migrations.append(mig)

    ordered_files = {k: files[k] for k in sorted(files)}
    return ordered_files, _sort_and_validate_migrations(migrations)


def collect_files_from_git_ref(repo_root: Path, ref: str) -> tuple[dict, list[dict], str]:
    repo_root = Path(repo_root).resolve()
    commit = subprocess.check_output(
        ["git", "-C", str(repo_root), "rev-parse", f"{ref}^{{commit}}"],
        text=True,
    ).strip()

    tree_raw = subprocess.check_output(
        ["git", "-C", str(repo_root), "ls-tree", "-r", "-z", "--full-tree", commit],
    )

    entries: list[tuple[str, str, str]] = []
    for record in tree_raw.split(b"\x00"):
        if not record:
            continue
        meta, path_bytes = record.split(b"\t", 1)
        rel_path = path_bytes.decode("utf-8")
        if not is_in_scope(rel_path):
            continue
        git_mode, obj_type, obj_hash = meta.decode("ascii").split(" ")
        if obj_type != "blob":
            continue
        entries.append((git_mode, obj_hash, rel_path))

    files: dict[str, dict] = {}
    migrations: list[dict] = []

    if entries:
        proc = subprocess.Popen(
            ["git", "-C", str(repo_root), "cat-file", "--batch"],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
        )
        assert proc.stdin is not None and proc.stdout is not None
        batch_in = "\n".join(obj_hash for _, obj_hash, _ in entries).encode("ascii") + b"\n"
        proc.stdin.write(batch_in)
        proc.stdin.close()

        for git_mode, obj_hash, rel_path in entries:
            header = proc.stdout.readline()
            if not header:
                raise ManifestError(f"unexpected EOF from git cat-file for {rel_path}")
            parts = header.decode("ascii").strip().split(" ")
            if len(parts) != 3 or parts[1] != "blob":
                raise ManifestError(f"unexpected git object header for {rel_path}: {header!r}")
            size = int(parts[2])
            data = proc.stdout.read(size)
            trailing = proc.stdout.read(1)
            if len(data) != size or trailing != b"\n":
                raise ManifestError(f"short read from git cat-file for {rel_path}")

            if git_mode == "120000":
                target = data.decode("utf-8")
                validate_symlink_target(rel_path, target)
                files[rel_path] = {"symlink": target}
            elif git_mode in ("100644", "100755"):
                mode = "755" if git_mode == "100755" else "644"
                files[rel_path] = {
                    "sha256": hashlib.sha256(data).hexdigest(),
                    "size": size,
                    "mode": mode,
                }
                mig = _extract_migration_entry(rel_path, data)
                if mig is not None:
                    migrations.append(mig)
            else:
                raise ManifestError(f"unsupported git mode {git_mode} for {rel_path}")

        proc.stdout.close()
        rc = proc.wait()
        if rc != 0:
            raise ManifestError(f"git cat-file --batch exited with status {rc}")

    ordered_files = {k: files[k] for k in sorted(files)}
    return ordered_files, _sort_and_validate_migrations(migrations), commit
