import errno
import fcntl
import os
import time
from pathlib import Path


EXIT_LOCK_BUSY = 75


class LockBusyError(RuntimeError):
    pass


class UpdateLock:
    def __init__(self, path: Path, blocking: bool = True, timeout: float | None = None):
        self.path = Path(path)
        self.blocking = blocking
        self.timeout = timeout
        self._fd: int | None = None

    def acquire(self) -> "UpdateLock":
        self.path.parent.mkdir(parents=True, exist_ok=True)
        fd = os.open(str(self.path), os.O_CREAT | os.O_RDWR, 0o600)
        try:
            if not self.blocking:
                self._try_lock_nb(fd)
            elif self.timeout is None:
                fcntl.flock(fd, fcntl.LOCK_EX)
            else:
                deadline = time.monotonic() + max(0.0, float(self.timeout))
                while True:
                    try:
                        self._try_lock_nb(fd)
                        break
                    except LockBusyError:
                        if time.monotonic() >= deadline:
                            raise
                        time.sleep(0.05)
        except BaseException:
            os.close(fd)
            raise
        self._fd = fd
        return self

    @staticmethod
    def _try_lock_nb(fd: int) -> None:
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError as exc:
            if exc.errno in (errno.EAGAIN, errno.EWOULDBLOCK, errno.EACCES):
                raise LockBusyError("update lock is held by another process") from exc
            raise

    def release(self) -> None:
        if self._fd is not None:
            fd = self._fd
            self._fd = None
            try:
                fcntl.flock(fd, fcntl.LOCK_UN)
            finally:
                os.close(fd)

    def __enter__(self) -> "UpdateLock":
        return self.acquire()

    def __exit__(self, exc_type, exc, tb) -> None:
        self.release()
