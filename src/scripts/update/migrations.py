import os
import subprocess
import time
from pathlib import Path

from manifest import MIGRATION_ID_RE, parse_migration_scope
from paths import UpdatePaths
from status import UpdateLogger, atomic_write_text


def discover_migrations(tree_root: Path, scope: str | None = None) -> list[dict]:
    mig_dir = Path(tree_root) / "src" / "scripts" / "update" / "migrations"
    if not mig_dir.is_dir():
        return []

    found: list[dict] = []
    for entry in sorted(mig_dir.iterdir(), key=lambda p: p.name):
        if not entry.is_file() or not entry.name.endswith(".sh"):
            continue
        mid = entry.name[:-3]
        if not MIGRATION_ID_RE.match(mid):
            continue
        entry_scope = parse_migration_scope(entry.read_bytes(), str(entry))
        if scope is not None and entry_scope != scope:
            continue
        found.append({"id": mid, "scope": entry_scope, "path": entry})

    prev_num = -1
    for item in found:
        num = int(MIGRATION_ID_RE.match(item["id"]).group(1))
        if num <= prev_num:
            raise ValueError(f"migrations must have strictly increasing numbers: {item['id']}")
        prev_num = num
    return found


def read_applied(paths: UpdatePaths) -> list[str]:
    try:
        lines = paths.migrations_applied_file.read_text(encoding="utf-8").splitlines()
    except OSError:
        return []
    seen: set[str] = set()
    ordered: list[str] = []
    for line in lines:
        val = line.strip()
        if val and val not in seen:
            seen.add(val)
            ordered.append(val)
    return ordered


def write_applied(paths: UpdatePaths, ids: list[str]) -> None:
    body = "".join(f"{mid}\n" for mid in ids)
    atomic_write_text(paths.migrations_applied_file, body)


def mark_all_applied(paths: UpdatePaths, tree_root: Path) -> list[str]:
    applied = read_applied(paths)
    applied_set = set(applied)
    for item in discover_migrations(tree_root, scope=None):
        if item["id"] not in applied_set:
            applied.append(item["id"])
            applied_set.add(item["id"])
    write_applied(paths, applied)
    return applied


def run_pending_migrations(
    paths: UpdatePaths,
    tree_root: Path,
    scope: str,
    total_timeout: float = 60.0,
    logger: UpdateLogger | None = None,
) -> tuple[bool, list[str], str | None]:
    logger = logger or UpdateLogger(paths.log_file, paths.log_rotated_file)
    applied = read_applied(paths)
    applied_set = set(applied)
    pending = [m for m in discover_migrations(tree_root, scope=scope) if m["id"] not in applied_set]
    if not pending:
        return True, [], None

    ran: list[str] = []
    deadline = time.monotonic() + max(1.0, float(total_timeout))

    for mig in pending:
        mid = mig["id"]
        script_path = mig["path"]
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            logger.error(f"migration {mid} skipped: total timeout exceeded")
            return False, ran, mid

        backup_dir = paths.backups_dir / mid
        backup_dir.mkdir(parents=True, exist_ok=True)
        env = dict(os.environ)
        env["SERPANTINUM_DIR"] = str(Path(tree_root).resolve() / "src")
        env["SERPANTINUM_STATE_DIR"] = str(paths.state_dir)
        env["SERPANTINUM_CONFIG_DIR"] = str(paths.config_dir)
        env["SERPANTINUM_BACKUP_DIR"] = str(backup_dir)

        logger.info(f"running {scope} migration {mid}")
        try:
            proc = subprocess.run(
                ["bash", str(script_path)],
                env=env,
                capture_output=True,
                text=True,
                timeout=remaining,
            )
        except subprocess.TimeoutExpired:
            logger.error(f"migration {mid} timed out")
            return False, ran, mid
        except OSError as exc:
            logger.error(f"migration {mid} failed to launch: {exc}")
            return False, ran, mid

        if proc.returncode != 0:
            detail = (proc.stderr or proc.stdout).strip()
            logger.error(f"migration {mid} exited {proc.returncode}: {detail}")
            return False, ran, mid

        applied.append(mid)
        applied_set.add(mid)
        write_applied(paths, applied)
        ran.append(mid)
        logger.info(f"migration {mid} succeeded")

    return True, ran, None
