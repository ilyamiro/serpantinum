import re
import subprocess
import uuid
from pathlib import Path

from paths import UpdatePaths
from stage import read_state_kv
from status import UpdateLogger


def format_uuid(raw: str) -> str:
    cleaned = re.sub(r"[^0-9a-f]", "", raw.lower())
    if len(cleaned) == 32:
        return f"{cleaned[0:8]}-{cleaned[8:12]}-{cleaned[12:16]}-{cleaned[16:20]}-{cleaned[20:32]}"
    return raw


def read_telemetry_config(paths: UpdatePaths) -> tuple[bool, str, str]:
    kv = read_state_kv(paths.version_state_file)
    enabled = kv.get("ENABLE_TELEMETRY", "true").lower() != "false"
    raw_id = kv.get("TELEMETRY_ID", "").strip()
    tel_id = format_uuid(raw_id) if raw_id else str(uuid.uuid4())
    compositors = kv.get("SELECTED_COMPOSITORS", "").strip()
    return enabled, tel_id, compositors


def send_update_done(
    paths: UpdatePaths,
    tree_root: Path,
    new_version: str,
    old_version: str | None,
    method: str,
    logger: UpdateLogger | None = None,
) -> bool:
    logger = logger or UpdateLogger(paths.log_file, paths.log_rotated_file)
    enabled, tel_id, compositors = read_telemetry_config(paths)
    if not enabled:
        logger.info("telemetry disabled; skipping update done event")
        return False

    script = Path(tree_root) / "install" / "modules" / "telemetry.sh"
    if not script.is_file():
        logger.warn(f"telemetry script not found at {script}")
        return False

    cmd = [
        "bash",
        str(script),
        "--mode",
        "done",
        "--version",
        new_version,
        "--old-version",
        old_version or "",
        "--install-state",
        "current",
        "--compositor",
        compositors,
        "--id",
        tel_id,
        "--enabled",
        "true",
        "--method",
        method,
    ]
    try:
        proc = subprocess.run(cmd, capture_output=True, text=True, timeout=15)
        if proc.returncode != 0:
            logger.warn(f"telemetry.sh exited {proc.returncode}: {proc.stderr.strip()}")
            return False
        logger.info(f"sent update telemetry (method={method}, {old_version} -> {new_version})")
        return True
    except (OSError, subprocess.SubprocessError) as exc:
        logger.warn(f"telemetry dispatch failed: {exc}")
        return False
