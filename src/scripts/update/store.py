import ctypes
import hashlib
import os
import shutil
import stat
import tempfile
from pathlib import Path


MODE_BITS = {
    "644": 0o444,
    "755": 0o555,
}
COPY_BUF_SIZE = 1048576


def _syncfs_dir(path: Path) -> bool:
    try:
        libc = ctypes.CDLL(None, use_errno=True)
        syncfs_fn = getattr(libc, "syncfs", None)
        if syncfs_fn is None:
            return False
        syncfs_fn.argtypes = [ctypes.c_int]
        syncfs_fn.restype = ctypes.c_int
        fd = os.open(str(path), os.O_RDONLY)
        try:
            return syncfs_fn(fd) == 0
        finally:
            os.close(fd)
    except OSError:
        return False


def _fsync_dir(path: Path) -> None:
    try:
        fd = os.open(str(path), os.O_RDONLY)
        try:
            os.fsync(fd)
        finally:
            os.close(fd)
    except OSError:
        pass


class HashMismatchError(ValueError):
    def __init__(self, message: str, expected: str = "", actual: str = ""):
        super().__init__(message)
        self.expected = expected
        self.actual = actual


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as handle:
        while True:
            chunk = handle.read(65536)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


class ObjectStore:
    def __init__(self, objects_dir: Path, tmp_dir: Path | None = None):
        self.objects_dir = Path(objects_dir)
        self.tmp_dir = Path(tmp_dir) if tmp_dir is not None else (self.objects_dir / "tmp")

    def ensure_dirs(self) -> None:
        self.objects_dir.mkdir(parents=True, exist_ok=True)
        self.tmp_dir.mkdir(parents=True, exist_ok=True)

    def object_path(self, sha256: str, mode: str) -> Path:
        if mode not in MODE_BITS:
            raise ValueError(f"invalid object mode: {mode!r}")
        return self.objects_dir / f"{sha256}-{mode}"

    def exists(self, sha256: str, mode: str) -> bool:
        return self.object_path(sha256, mode).is_file()

    def get(self, sha256: str, mode: str) -> Path:
        path = self.object_path(sha256, mode)
        if not path.is_file():
            raise FileNotFoundError(f"missing object {sha256}-{mode}")
        return path

    def put_bytes(self, data: bytes, expected_sha256: str, mode: str) -> Path:
        target = self.object_path(expected_sha256, mode)
        if target.is_file():
            return target
        actual = hashlib.sha256(data).hexdigest()
        if actual != expected_sha256:
            raise HashMismatchError(
                f"hash mismatch: expected {expected_sha256}, got {actual}",
                expected=expected_sha256,
                actual=actual,
            )
        self.ensure_dirs()
        fd, tmp_name = tempfile.mkstemp(prefix="obj-", dir=str(self.tmp_dir))
        tmp_path = Path(tmp_name)
        try:
            with os.fdopen(fd, "wb") as handle:
                handle.write(data)
                handle.flush()
                os.fsync(handle.fileno())
            os.chmod(tmp_path, MODE_BITS[mode])
            os.replace(tmp_path, target)
            return target
        except BaseException:
            try:
                tmp_path.unlink(missing_ok=True)
            except OSError:
                pass
            raise

    def put_file(
        self,
        src_path: Path,
        expected_sha256: str | None,
        mode: str,
        try_hardlink: bool = False,
    ) -> tuple[Path, str]:
        src_path = Path(src_path)
        self.ensure_dirs()
        bits = MODE_BITS[mode]

        if expected_sha256 is not None:
            target = self.object_path(expected_sha256, mode)
            if target.is_file():
                return target, expected_sha256

        if try_hardlink:
            actual = sha256_file(src_path)
            if expected_sha256 is not None and actual != expected_sha256:
                raise HashMismatchError(
                    f"hash mismatch for {src_path}: expected {expected_sha256}, got {actual}",
                    expected=expected_sha256,
                    actual=actual,
                )
            target = self.object_path(actual, mode)
            if target.is_file():
                return target, actual
            try:
                st = src_path.stat()
                if stat.S_IMODE(st.st_mode) == bits:
                    tmp_link = self.tmp_dir / f"lnk-{os.getpid()}-{os.urandom(6).hex()}"
                    try:
                        os.link(src_path, tmp_link)
                        os.replace(tmp_link, target)
                        return target, actual
                    except OSError:
                        tmp_link.unlink(missing_ok=True)
            except OSError:
                pass

        fd, tmp_name = tempfile.mkstemp(prefix="obj-", dir=str(self.tmp_dir))
        tmp_path = Path(tmp_name)
        try:
            h = hashlib.sha256()
            with open(src_path, "rb") as src_handle, os.fdopen(fd, "wb") as dst_handle:
                while True:
                    chunk = src_handle.read(65536)
                    if not chunk:
                        break
                    h.update(chunk)
                    dst_handle.write(chunk)
                dst_handle.flush()
                os.fsync(dst_handle.fileno())
            actual = h.hexdigest()
            if expected_sha256 is not None and actual != expected_sha256:
                raise HashMismatchError(
                    f"hash mismatch for {src_path}: expected {expected_sha256}, got {actual}",
                    expected=expected_sha256,
                    actual=actual,
                )
            target = self.object_path(actual, mode)
            if target.is_file():
                tmp_path.unlink(missing_ok=True)
                return target, actual
            os.chmod(tmp_path, bits)
            os.replace(tmp_path, target)
            return target, actual
        except BaseException:
            try:
                tmp_path.unlink(missing_ok=True)
            except OSError:
                pass
            raise

    def put_files_batch(
        self,
        items: list[tuple[Path, str | None, str]],
    ) -> list[tuple[Path, str]]:
        if not items:
            return []
        self.ensure_dirs()
        results: list[tuple[Path, str]] = []
        staged: list[tuple[Path, Path]] = []
        staged_targets: set[Path] = set()
        try:
            for src_path, expected_sha256, mode in items:
                src_path = Path(src_path)
                bits = MODE_BITS[mode]
                if expected_sha256 is not None:
                    target = self.object_path(expected_sha256, mode)
                    if target in staged_targets or target.is_file():
                        results.append((target, expected_sha256))
                        continue

                fd, tmp_name = tempfile.mkstemp(prefix="obj-", dir=str(self.tmp_dir))
                tmp_path = Path(tmp_name)
                try:
                    h = hashlib.sha256()
                    with open(src_path, "rb") as src_handle, os.fdopen(fd, "wb") as dst_handle:
                        while True:
                            chunk = src_handle.read(COPY_BUF_SIZE)
                            if not chunk:
                                break
                            h.update(chunk)
                            dst_handle.write(chunk)
                    actual = h.hexdigest()
                    if expected_sha256 is not None and actual != expected_sha256:
                        raise HashMismatchError(
                            f"hash mismatch for {src_path}: expected {expected_sha256}, got {actual}",
                            expected=expected_sha256,
                            actual=actual,
                        )
                    target = self.object_path(actual, mode)
                    if target in staged_targets or target.is_file():
                        tmp_path.unlink(missing_ok=True)
                        results.append((target, actual))
                        continue
                    os.chmod(tmp_path, bits)
                    staged.append((tmp_path, target))
                    staged_targets.add(target)
                    results.append((target, actual))
                except BaseException:
                    try:
                        tmp_path.unlink(missing_ok=True)
                    except OSError:
                        pass
                    raise

            if staged:
                if not _syncfs_dir(self.tmp_dir):
                    for tmp_path, _ in staged:
                        rfd = os.open(str(tmp_path), os.O_RDONLY)
                        try:
                            os.fsync(rfd)
                        finally:
                            os.close(rfd)
                for tmp_path, target in staged:
                    os.replace(tmp_path, target)
                _fsync_dir(self.objects_dir)

            return results
        except BaseException:
            for tmp_path, _ in staged:
                try:
                    tmp_path.unlink(missing_ok=True)
                except OSError:
                    pass
            raise

    def verify_object(self, sha256: str, mode: str) -> bool:
        path = self.object_path(sha256, mode)
        if not path.is_file():
            return False
        try:
            st = path.stat()
            if stat.S_IMODE(st.st_mode) != MODE_BITS[mode]:
                return False
            return sha256_file(path) == sha256
        except OSError:
            return False

    def clean_tmp(self) -> int:
        if not self.tmp_dir.is_dir():
            return 0
        removed = 0
        for entry in list(self.tmp_dir.iterdir()):
            try:
                if entry.is_dir() and not entry.is_symlink():
                    shutil.rmtree(entry, ignore_errors=True)
                else:
                    entry.unlink(missing_ok=True)
                removed += 1
            except OSError:
                pass
        return removed

    def gc_unreferenced(self) -> int:
        if not self.objects_dir.is_dir():
            return 0
        removed = 0
        for entry in list(self.objects_dir.iterdir()):
            if entry.name == "tmp":
                continue
            try:
                st = os.lstat(entry)
                if stat.S_ISREG(st.st_mode) and st.st_nlink == 1:
                    entry.unlink()
                    removed += 1
            except OSError:
                pass
        return removed
