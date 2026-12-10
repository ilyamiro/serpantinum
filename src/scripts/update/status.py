import json
import os
import tempfile
from datetime import datetime, timezone
from pathlib import Path


MAX_LOG_BYTES = 1024 * 1024


def utc_now_iso() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def atomic_write_bytes(path: Path, data: bytes, mode: int | None = None, durable: bool = True) -> None:
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", suffix=".tmp", dir=str(path.parent))
    tmp_path = Path(tmp_name)
    try:
        with os.fdopen(fd, "wb") as handle:
            handle.write(data)
            handle.flush()
            if durable:
                os.fsync(handle.fileno())
        if mode is not None:
            os.chmod(tmp_path, mode)
        os.replace(tmp_path, path)
    except BaseException:
        try:
            tmp_path.unlink(missing_ok=True)
        except OSError:
            pass
        raise


def atomic_write_text(path: Path, text: str, mode: int | None = None, durable: bool = True) -> None:
    atomic_write_bytes(path, text.encode("utf-8"), mode=mode, durable=durable)


def atomic_write_json(path: Path, payload: dict, mode: int | None = None, durable: bool = True) -> None:
    rendered = json.dumps(payload, indent=2, sort_keys=True) + "\n"
    atomic_write_text(path, rendered, mode=mode, durable=durable)


def default_status() -> dict:
    return {
        "state": "idle",
        "kind": "unknown",
        "current": None,
        "target": None,
        "tier": None,
        "reasons": [],
        "progress": None,
        "error_code": None,
        "error_message": None,
        "rolled_back_from": None,
        "rolled_back_to": None,
        "rollback_reason": None,
        "updated_at": None,
    }


def read_status(path: Path) -> dict:
    base = default_status()
    try:
        raw = json.loads(Path(path).read_text(encoding="utf-8"))
        if isinstance(raw, dict):
            base.update(raw)
    except (OSError, ValueError):
        pass
    return base


def write_status(path: Path, updates: dict, durable: bool = True) -> dict:
    payload = default_status()
    payload.update(updates)
    target_path = Path(path)
    try:
        raw = json.loads(target_path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        raw = None
    if isinstance(raw, dict) and raw.get("updated_at"):
        existing_cmp = {k: v for k, v in raw.items() if k != "updated_at"}
        new_cmp = {k: v for k, v in payload.items() if k != "updated_at"}
        if existing_cmp == new_cmp:
            return raw
    payload["updated_at"] = utc_now_iso()
    atomic_write_json(target_path, payload, durable=durable)
    return payload


class UpdateLogger:
    def __init__(self, log_path: Path, rotated_path: Path, max_bytes: int = MAX_LOG_BYTES):
        self.log_path = Path(log_path)
        self.rotated_path = Path(rotated_path)
        self.max_bytes = max_bytes

    def rotate_if_needed(self) -> None:
        try:
            if self.log_path.exists() and self.log_path.stat().st_size >= self.max_bytes:
                os.replace(self.log_path, self.rotated_path)
        except OSError:
            pass

    def log(self, level: str, message: str) -> None:
        try:
            self.log_path.parent.mkdir(parents=True, exist_ok=True)
            self.rotate_if_needed()
            line = f"[{utc_now_iso()}] [{level.upper()}] {message}\n"
            with open(self.log_path, "a", encoding="utf-8") as handle:
                handle.write(line)
        except OSError:
            pass

    def info(self, message: str) -> None:
        self.log("INFO", message)

    def warn(self, message: str) -> None:
        self.log("WARN", message)

    def error(self, message: str) -> None:
        self.log("ERROR", message)
