import errno
import hashlib
import http.client
import json
import os
import socket
import tempfile
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path
from typing import Callable

from store import HashMismatchError


DEFAULT_MANIFEST_URL = "https://github.com/ilyamiro/serpantinum/releases/latest/download/manifest.json"
DEFAULT_TIMEOUT = 15
DEFAULT_RETRIES = 3
DEFAULT_BACKOFF = (1.0, 3.0, 9.0)
ALLOWED_HTTP_HOSTS = {"127.0.0.1", "localhost", "::1", "10.0.2.2"}


class NetworkError(RuntimeError):
    def __init__(self, message: str, status_code: int | None = None):
        super().__init__(message)
        self.status_code = status_code

    @property
    def is_not_found(self) -> bool:
        return self.status_code == 404


def manifest_url() -> str:
    override = os.environ.get("SERPANTINUM_UPDATE_URL", "").strip()
    return override or DEFAULT_MANIFEST_URL


def user_agent(engine_version: str) -> str:
    ver = engine_version.strip() if engine_version else "0.0.0"
    return f"serpantinum-updater/{ver}"


def retry_backoff() -> tuple[float, ...]:
    raw = os.environ.get("SERPANTINUM_UPDATE_RETRY_DELAY", "").strip()
    if raw:
        try:
            val = max(0.0, float(raw))
            return (val, val, val)
        except ValueError:
            pass
    return DEFAULT_BACKOFF


def validate_download_url(url: str) -> None:
    parsed = urllib.parse.urlsplit(url)
    if parsed.scheme == "https":
        if not parsed.netloc:
            raise NetworkError(f"missing host in URL: {url}")
        return
    if parsed.scheme == "file":
        return
    if parsed.scheme == "http" and (parsed.hostname or "").lower() in ALLOWED_HTTP_HOSTS:
        return
    raise NetworkError(f"disallowed URL scheme or host: {url}")


def build_file_url(files_base: str, rel_path: str) -> str:
    base = files_base if files_base.endswith("/") else (files_base + "/")
    quoted = "/".join(urllib.parse.quote(seg, safe="") for seg in rel_path.split("/"))
    return base + quoted


def _open_url(url: str, engine_version: str, timeout: float, extra_headers: dict[str, str] | None = None):
    validate_download_url(url)
    headers = {"User-Agent": user_agent(engine_version)}
    if extra_headers:
        headers.update(extra_headers)
    req = urllib.request.Request(url, headers=headers)
    return urllib.request.urlopen(req, timeout=timeout)


def _write_cache_atomic(path: Path, data: bytes) -> None:
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        fd, tmp = tempfile.mkstemp(prefix="." + path.name + ".", suffix=".tmp", dir=str(path.parent))
        try:
            with os.fdopen(fd, "wb") as handle:
                handle.write(data)
            os.replace(tmp, path)
        except BaseException:
            try:
                os.unlink(tmp)
            except OSError:
                pass
            raise
    except OSError:
        pass


def _load_cached_manifest(url: str, cache_path: Path, meta_path: Path) -> tuple[bytes | None, dict[str, str]]:
    try:
        meta = json.loads(meta_path.read_text(encoding="utf-8"))
        if not isinstance(meta, dict) or meta.get("url") != url:
            return None, {}
        expected_hash = meta.get("sha256")
        if not isinstance(expected_hash, str) or not expected_hash:
            return None, {}
        cached = cache_path.read_bytes()
        if hashlib.sha256(cached).hexdigest() != expected_hash:
            return None, {}
        headers: dict[str, str] = {}
        etag = meta.get("etag")
        if isinstance(etag, str) and etag.strip():
            headers["If-None-Match"] = etag.strip()
        last_mod = meta.get("last_modified")
        if isinstance(last_mod, str) and last_mod.strip():
            headers["If-Modified-Since"] = last_mod.strip()
        if not headers:
            return None, {}
        return cached, headers
    except (OSError, ValueError, TypeError):
        return None, {}


def fetch_bytes_conditional(
    url: str,
    engine_version: str,
    cache_path: Path,
    meta_path: Path,
    timeout: float = DEFAULT_TIMEOUT,
    retries: int = DEFAULT_RETRIES,
    backoff: tuple[float, ...] | None = None,
) -> bytes:
    validate_download_url(url)
    delays = backoff if backoff is not None else retry_backoff()
    cached_bytes, cond_headers = _load_cached_manifest(url, cache_path, meta_path)
    last_exc: Exception | None = None

    for attempt in range(retries):
        try:
            with _open_url(url, engine_version, timeout, extra_headers=cond_headers or None) as resp:
                data = resp.read()
                content_len = resp.headers.get("Content-Length") if hasattr(resp, "headers") and resp.headers else None
                if content_len is not None:
                    try:
                        expected = int(content_len)
                        if len(data) != expected:
                            raise NetworkError(f"truncated response for {url}: got {len(data)} of {expected} bytes")
                    except ValueError:
                        pass
                hdrs = resp.headers if hasattr(resp, "headers") and resp.headers else None
                etag = hdrs.get("ETag") if hdrs else None
                last_mod = hdrs.get("Last-Modified") if hdrs else None
                if etag or last_mod:
                    meta_obj = {
                        "url": url,
                        "etag": etag.strip() if isinstance(etag, str) else None,
                        "last_modified": last_mod.strip() if isinstance(last_mod, str) else None,
                        "sha256": hashlib.sha256(data).hexdigest(),
                    }
                    _write_cache_atomic(cache_path, data)
                    _write_cache_atomic(meta_path, (json.dumps(meta_obj, sort_keys=True) + "\n").encode("utf-8"))
                return data
        except urllib.error.HTTPError as exc:
            code = exc.code
            exc.close()
            if code == 304 and cached_bytes is not None:
                return cached_bytes
            if code == 404:
                raise NetworkError(f"HTTP 404 for {url}", status_code=404) from exc
            if 400 <= code < 500:
                raise NetworkError(f"HTTP {code} for {url}", status_code=code) from exc
            last_exc = NetworkError(f"HTTP {code} for {url}", status_code=code)
        except (urllib.error.URLError, http.client.HTTPException, TimeoutError, socket.timeout, OSError, NetworkError) as exc:
            last_exc = exc

        if attempt + 1 < retries:
            delay = delays[min(attempt, len(delays) - 1)] if delays else 0.0
            if delay > 0:
                time.sleep(delay)

    if isinstance(last_exc, NetworkError):
        raise last_exc
    raise NetworkError(f"failed to fetch {url}: {last_exc}") from last_exc


def fetch_bytes(
    url: str,
    engine_version: str,
    timeout: float = DEFAULT_TIMEOUT,
    retries: int = DEFAULT_RETRIES,
    backoff: tuple[float, ...] | None = None,
    cache_path: Path | None = None,
    meta_path: Path | None = None,
) -> bytes:
    if cache_path is not None and meta_path is not None:
        return fetch_bytes_conditional(
            url,
            engine_version=engine_version,
            cache_path=cache_path,
            meta_path=meta_path,
            timeout=timeout,
            retries=retries,
            backoff=backoff,
        )
    validate_download_url(url)
    delays = backoff if backoff is not None else retry_backoff()
    last_exc: Exception | None = None

    for attempt in range(retries):
        try:
            with _open_url(url, engine_version, timeout) as resp:
                data = resp.read()
                content_len = resp.headers.get("Content-Length") if hasattr(resp, "headers") and resp.headers else None
                if content_len is not None:
                    try:
                        expected = int(content_len)
                        if len(data) != expected:
                            raise NetworkError(f"truncated response for {url}: got {len(data)} of {expected} bytes")
                    except ValueError:
                        pass
                return data
        except urllib.error.HTTPError as exc:
            code = exc.code
            exc.close()
            if code == 404:
                raise NetworkError(f"HTTP 404 for {url}", status_code=404) from exc
            if 400 <= code < 500:
                raise NetworkError(f"HTTP {code} for {url}", status_code=code) from exc
            last_exc = NetworkError(f"HTTP {code} for {url}", status_code=code)
        except (urllib.error.URLError, http.client.HTTPException, TimeoutError, socket.timeout, OSError, NetworkError) as exc:
            last_exc = exc

        if attempt + 1 < retries:
            delay = delays[min(attempt, len(delays) - 1)] if delays else 0.0
            if delay > 0:
                time.sleep(delay)

    if isinstance(last_exc, NetworkError):
        raise last_exc
    raise NetworkError(f"failed to fetch {url}: {last_exc}") from last_exc


def download_verified_to_temp(
    url: str,
    tmp_dir: Path,
    expected_sha256: str,
    engine_version: str,
    expected_size: int | None = None,
    timeout: float = DEFAULT_TIMEOUT,
    retries: int = DEFAULT_RETRIES,
    backoff: tuple[float, ...] | None = None,
    chunk_cb: Callable[[int], None] | None = None,
) -> Path:
    validate_download_url(url)
    tmp_dir.mkdir(parents=True, exist_ok=True)
    delays = backoff if backoff is not None else retry_backoff()
    last_exc: Exception | None = None

    for attempt in range(retries):
        fd, tmp_name = tempfile.mkstemp(prefix="dl-", dir=str(tmp_dir))
        tmp_path = Path(tmp_name)
        read_total = 0
        try:
            h = hashlib.sha256()
            with os.fdopen(fd, "wb") as out:
                with _open_url(url, engine_version, timeout) as resp:
                    content_len_hdr = resp.headers.get("Content-Length") if hasattr(resp, "headers") and resp.headers else None
                    hdr_len: int | None = None
                    if content_len_hdr is not None:
                        try:
                            hdr_len = int(content_len_hdr)
                        except ValueError:
                            hdr_len = None

                    while True:
                        chunk = resp.read(65536)
                        if not chunk:
                            break
                        h.update(chunk)
                        out.write(chunk)
                        read_total += len(chunk)
                        if chunk_cb is not None:
                            chunk_cb(len(chunk))

                out.flush()
                os.fsync(out.fileno())

            if hdr_len is not None and read_total != hdr_len:
                raise NetworkError(f"truncated download for {url}: got {read_total} of {hdr_len} bytes")
            if expected_size is not None and read_total != expected_size:
                if read_total < expected_size:
                    raise NetworkError(f"truncated download for {url}: got {read_total} of {expected_size} bytes")

            actual_sha = h.hexdigest()
            if actual_sha != expected_sha256:
                raise HashMismatchError(
                    f"hash mismatch for {url}: expected {expected_sha256}, got {actual_sha}",
                    expected=expected_sha256,
                    actual=actual_sha,
                )
            return tmp_path
        except urllib.error.HTTPError as exc:
            code = exc.code
            exc.close()
            tmp_path.unlink(missing_ok=True)
            if chunk_cb is not None and read_total > 0:
                chunk_cb(-read_total)
            if 400 <= code < 500:
                raise NetworkError(f"HTTP {code} for {url}", status_code=code) from exc
            last_exc = NetworkError(f"HTTP {code} for {url}", status_code=code)
        except HashMismatchError as exc:
            tmp_path.unlink(missing_ok=True)
            if chunk_cb is not None and read_total > 0:
                chunk_cb(-read_total)
            last_exc = exc
        except OSError as exc:
            tmp_path.unlink(missing_ok=True)
            if chunk_cb is not None and read_total > 0:
                chunk_cb(-read_total)
            if exc.errno == errno.ENOSPC:
                raise
            last_exc = exc
        except (urllib.error.URLError, http.client.HTTPException, TimeoutError, socket.timeout, NetworkError) as exc:
            tmp_path.unlink(missing_ok=True)
            if chunk_cb is not None and read_total > 0:
                chunk_cb(-read_total)
            last_exc = exc
        except BaseException:
            tmp_path.unlink(missing_ok=True)
            raise

        if attempt + 1 < retries:
            delay = delays[min(attempt, len(delays) - 1)] if delays else 0.0
            if delay > 0:
                time.sleep(delay)

    if isinstance(last_exc, (HashMismatchError, NetworkError)):
        raise last_exc
    raise NetworkError(f"failed to download {url}: {last_exc}") from last_exc


def run_parallel_downloads(
    items: list[dict],
    worker_fn: Callable[[dict, Callable[[int], None]], None],
    total_bytes: int,
    progress_cb: Callable[[int, int, int, int], None] | None = None,
    max_workers: int = 6,
    min_interval_sec: float = 0.25,
) -> None:
    total_files = len(items)
    if total_files == 0:
        if progress_cb is not None:
            progress_cb(0, 0, 0, 0)
        return

    lock = threading.Lock()
    state = {
        "files_done": 0,
        "bytes_done": 0,
        "peak_bytes": 0,
        "last_emit": 0.0,
    }

    def emit(force: bool = False) -> None:
        if progress_cb is None:
            return
        now = time.monotonic()
        if not force and (now - state["last_emit"]) < min_interval_sec:
            return
        state["last_emit"] = now
        clamped_bytes = min(total_bytes, max(state["peak_bytes"], state["bytes_done"]))
        state["peak_bytes"] = clamped_bytes
        progress_cb(state["files_done"], total_files, clamped_bytes, total_bytes)

    def on_bytes(delta: int) -> None:
        with lock:
            state["bytes_done"] = max(0, state["bytes_done"] + delta)
            if state["bytes_done"] > state["peak_bytes"]:
                state["peak_bytes"] = state["bytes_done"]
            emit(force=False)

    def run_one(item: dict) -> None:
        worker_fn(item, on_bytes)
        with lock:
            state["files_done"] += 1
            emit(force=False)

    emit(force=True)
    with ThreadPoolExecutor(max_workers=max(1, min(max_workers, total_files))) as pool:
        futures = [pool.submit(run_one, item) for item in items]
        try:
            for fut in as_completed(futures):
                fut.result()
        except BaseException:
            for fut in futures:
                fut.cancel()
            raise

    with lock:
        state["files_done"] = total_files
        state["peak_bytes"] = max(state["peak_bytes"], total_bytes)
        emit(force=True)
