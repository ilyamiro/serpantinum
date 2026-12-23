import errno
import hashlib
import http.server
import json
import os
import shutil
import socketserver
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from pathlib import Path
from unittest import mock

REPO = Path(__file__).resolve().parents[3]
INSTALL_DIR = REPO / "install"
UPDATE_DIR = REPO / "src" / "scripts" / "update"
TEST_DIR = Path(__file__).resolve().parent
for extra in (str(INSTALL_DIR), str(UPDATE_DIR), str(TEST_DIR)):
    if extra not in sys.path:
        sys.path.insert(0, extra)

import fixture
import kind
import lock
import manifest as manifest_mod
import net
import paths
import stage
import status
import store
import tree


def git_env() -> dict:
    env = dict(os.environ)
    env["GIT_TERMINAL_PROMPT"] = "0"
    env["GIT_ASKPASS"] = "/bin/false"
    env["GIT_AUTHOR_NAME"] = "Test"
    env["GIT_AUTHOR_EMAIL"] = "test@example.invalid"
    env["GIT_COMMITTER_NAME"] = "Test"
    env["GIT_COMMITTER_EMAIL"] = "test@example.invalid"
    return env


def run_git(repo: Path, *args: str) -> str:
    return subprocess.check_output(["git", "-C", str(repo), *args], env=git_env(), text=True).strip()


class CountingServer:
    def __init__(self, root_dir: Path, truncate_paths: set[str] | None = None, slow_paths: dict[str, float] | None = None):
        self.root_dir = Path(root_dir)
        self.requests: list[str] = []
        self.truncate_paths = truncate_paths or set()
        self.slow_paths = slow_paths or {}
        outer = self

        class Handler(http.server.SimpleHTTPRequestHandler):
            def __init__(self, *args, **kwargs):
                super().__init__(*args, directory=str(outer.root_dir), **kwargs)

            def log_message(self, fmt, *args):
                return

            def do_GET(self):
                outer.requests.append(self.path)
                if self.path in outer.slow_paths:
                    time.sleep(outer.slow_paths[self.path])
                if self.path in outer.truncate_paths:
                    self.send_response(200)
                    self.send_header("Content-Length", "100")
                    self.end_headers()
                    self.wfile.write(b"short")
                    return
                super().do_GET()

        class ReusableTCPServer(socketserver.ThreadingTCPServer):
            allow_reuse_address = True

        self._httpd = ReusableTCPServer(("127.0.0.1", 0), Handler)
        self.port = self._httpd.server_address[1]
        self.base_url = f"http://127.0.0.1:{self.port}"
        self._thread = threading.Thread(target=self._httpd.serve_forever, daemon=True)

    def __enter__(self) -> "CountingServer":
        self._thread.start()
        return self

    def __exit__(self, exc_type, exc, tb) -> None:
        self._httpd.shutdown()
        self._httpd.server_close()
        self._thread.join(timeout=2)


def make_fixture_repo(root: Path, version: str = "2.7.0", system_rev: int = 1) -> Path:
    repo = root / "repo"
    repo.mkdir(parents=True)
    run_git(repo, "init", "-b", "master")
    (repo / "version.txt").write_text(f"{version}\n", encoding="utf-8")
    (repo / "LICENSE.md").write_text("MIT\n", encoding="utf-8")
    (repo / "bin").mkdir()
    for bname in ("serpantinum", "serpantinumd"):
        bp = repo / "bin" / bname
        bp.write_text(f"#!/usr/bin/env bash\necho {bname}\n", encoding="utf-8")
        bp.chmod(0o755)
    (repo / "src" / "scripts" / "update").mkdir(parents=True)
    os.symlink("../version.txt", repo / "src" / "version.txt")
    for p in UPDATE_DIR.glob("*.py"):
        shutil.copy2(p, repo / "src" / "scripts" / "update" / p.name)
    (repo / "src" / "scripts" / "update" / "engine.py").chmod(0o755)
    (repo / "src" / "a.txt").write_text("alpha-1\n", encoding="utf-8")
    (repo / "src" / "b.txt").write_text("beta-1\n", encoding="utf-8")
    (repo / "src" / "c.txt").write_text("gamma-1\n", encoding="utf-8")
    (repo / "src" / "keep.txt").write_text("unchanged-payload\n" * 100, encoding="utf-8")

    (repo / "install" / "modules").mkdir(parents=True)
    (repo / "install" / "requirements.json").write_text(
        json.dumps({"system_rev": system_rev, "ski": "0.7.4"}) + "\n",
        encoding="utf-8",
    )
    (repo / "install" / "modules" / "deps.sh").write_text(
        '#!/usr/bin/env bash\nMIN_QUICKSHELL_VERSION="0.3.0"\n',
        encoding="utf-8",
    )
    (repo / "nix").mkdir()
    (repo / "nix" / "core.nix").write_text('version = "0.9.0";\n', encoding="utf-8")
    (repo / "nix" / "audio.nix").write_text('version = "0.4.1";\n', encoding="utf-8")
    (repo / "nix" / "gamma.nix").write_text('version = "0.7.0";\n', encoding="utf-8")

    run_git(repo, "add", "-A")
    run_git(repo, "commit", "-m", "chore: initial")
    return repo


def install_initial_tree(root: Path, repo: Path, version: str = "2.7.0", system_rev: int = 1, populate_store: bool = True) -> tuple[paths.UpdatePaths, dict]:
    base = root / "home" / ".local" / "share" / "serpantinum"
    state_dir = root / "home" / ".local" / "state" / "serpantinum"
    cache_dir = root / "home" / ".cache" / "serpantinum"
    config_dir = root / "home" / ".config" / "serpantinum"
    sys_prefix = root / "usr_local"
    user_bin = root / "home" / ".local" / "bin"

    tmp_fix = root / "init_fix"
    m = fixture.build_fixture_release(
        repo_root=repo,
        ref="HEAD",
        version=version,
        out_dir=tmp_fix,
        base_url="http://127.0.0.1:1",
    )
    vid = paths.make_version_id(version, m["commit"])
    upaths = paths.UpdatePaths(
        base=base,
        state_dir=state_dir,
        cache_dir=cache_dir,
        config_dir=config_dir,
        tree_root=base / "versions" / vid,
        system_prefix=sys_prefix,
        user_bin_dir=user_bin,
    )
    obj_store = store.ObjectStore(upaths.objects_dir, upaths.objects_tmp_dir)
    obj_store.ensure_dirs()

    files_src = tmp_fix / "files" / f"v{version}"
    for rel, entry in m["files"].items():
        if "symlink" in entry:
            continue
        obj_store.put_file(files_src / rel, entry["sha256"], entry["mode"])

    libexec_objs: dict[str, tuple[str, str]] = {}
    for bname, binfo in m["binaries"].items():
        asset = binfo["assets"]["x86_64"]
        arch_file = tmp_fix / "bin" / os.path.basename(asset["url"])
        stage._extract_verified_binary(arch_file, asset["member"], asset["binary_sha256"], obj_store)
        libexec_objs[bname] = (asset["binary_sha256"], "755")

    tdir = tree.build_tree(upaths, obj_store, m, vid, libexec_objects=libexec_objs)
    if not populate_store:
        for entry in list(upaths.objects_dir.iterdir()):
            if entry.name != "tmp" and entry.is_file():
                entry.unlink()

    tree.atomic_symlink(upaths.current_link, f"versions/{vid}")
    for name, rel in kind.REQUIRED_USER_LINKS:
        tree.atomic_symlink(upaths.user_bin_dir / name, str(upaths.current_link / rel))
    for name, rel in kind.REQUIRED_SYSTEM_LINKS:
        tree.atomic_symlink(upaths.system_bin_dir / name, str(upaths.current_link / rel))

    state_dir.mkdir(parents=True, exist_ok=True)
    upaths.version_state_file.write_text(
        f'SERPANTINUM_VERSION="{version}"\nSERPANTINUM_SYSTEM_REV="{system_rev}"\n',
        encoding="utf-8",
    )
    tree.rmtree_readonly(tmp_fix)
    return upaths, m


class TestStageAndBootstrap(unittest.TestCase):
    def setUp(self):
        self._old_retry = os.environ.get("SERPANTINUM_UPDATE_RETRY_DELAY")
        self._old_os_rel = os.environ.get("SERPANTINUM_OS_RELEASE")
        self._os_tmp = tempfile.TemporaryDirectory()
        os_rel = Path(self._os_tmp.name) / "os-release"
        os_rel.write_text("ID=cachyos\n", encoding="utf-8")
        os.environ["SERPANTINUM_UPDATE_RETRY_DELAY"] = "0.01"
        os.environ["SERPANTINUM_OS_RELEASE"] = str(os_rel)

    def tearDown(self):
        if self._old_retry is None:
            os.environ.pop("SERPANTINUM_UPDATE_RETRY_DELAY", None)
        else:
            os.environ["SERPANTINUM_UPDATE_RETRY_DELAY"] = self._old_retry
        if self._old_os_rel is None:
            os.environ.pop("SERPANTINUM_OS_RELEASE", None)
        else:
            os.environ["SERPANTINUM_OS_RELEASE"] = self._old_os_rel
        self._os_tmp.cleanup()

    def test_reuse_existing_files_and_download_only_changed(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_fixture_repo(root, version="2.7.0")
            upaths, _ = install_initial_tree(root, repo, version="2.7.0", populate_store=False)

            (repo / "version.txt").write_text("2.7.1\n", encoding="utf-8")
            (repo / "src" / "a.txt").write_text("alpha-2\n", encoding="utf-8")
            (repo / "src" / "b.txt").write_text("beta-2\n", encoding="utf-8")
            run_git(repo, "add", "-A")
            run_git(repo, "commit", "-m", "feat: change 3 files")

            serve_dir = root / "serve"
            with CountingServer(serve_dir) as srv:
                m = fixture.build_fixture_release(
                    repo_root=repo,
                    ref="HEAD",
                    version="2.7.1",
                    out_dir=serve_dir,
                    base_url=srv.base_url,
                )
                rc = stage.stage_manifest(
                    upaths,
                    serve_dir / "latest" / "manifest.json",
                    qs_probe=False,
                    ski_probe=False,
                )
                self.assertEqual(rc, 0)
                file_reqs = [r for r in srv.requests if r.startswith("/files/")]
                bin_reqs = [r for r in srv.requests if r.startswith("/bin/")]
                self.assertEqual(len(file_reqs), 3, file_reqs)
                self.assertEqual(
                    sorted(file_reqs),
                    [
                        "/files/v2.7.1/src/a.txt",
                        "/files/v2.7.1/src/b.txt",
                        "/files/v2.7.1/version.txt",
                    ],
                )
                self.assertEqual(len(bin_reqs), 3)
                self.assertTrue(upaths.pending_link.is_symlink())
                st = status.read_status(upaths.status_file)
                self.assertEqual(st["state"], "ready")
                self.assertEqual(st["tier"], "simple")
                self.assertEqual(st["target"], "2.7.1")

            self.assertEqual(
                (upaths.current_link / "src" / "keep.txt").stat().st_ino,
                (upaths.pending_link / "src" / "keep.txt").stat().st_ino,
            )

    def test_binary_pin_bump_downloads_only_changed_archive(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_fixture_repo(root, version="2.7.0")
            upaths, _ = install_initial_tree(root, repo, version="2.7.0", populate_store=True)

            (repo / "version.txt").write_text("2.7.1\n", encoding="utf-8")
            (repo / "nix" / "core.nix").write_text('version = "0.9.1";\n', encoding="utf-8")
            run_git(repo, "add", "-A")
            run_git(repo, "commit", "-m", "chore: bump core")

            serve_dir = root / "serve"
            with CountingServer(serve_dir) as srv:
                fixture.build_fixture_release(
                    repo_root=repo,
                    ref="HEAD",
                    version="2.7.1",
                    out_dir=serve_dir,
                    base_url=srv.base_url,
                )
                rc = stage.stage_manifest(
                    upaths,
                    serve_dir / "latest" / "manifest.json",
                    qs_probe=False,
                    ski_probe=False,
                )
                self.assertEqual(rc, 0)
                bin_reqs = [r for r in srv.requests if r.startswith("/bin/")]
                self.assertEqual(bin_reqs, ["/bin/serpantinum-core-0.9.1-x86_64-linux.tar.gz"])
                st = status.read_status(upaths.status_file)
                self.assertEqual(st["tier"], "simple")

    def test_hash_mismatch_404_and_truncated_errors(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_fixture_repo(root, version="2.7.0")
            upaths, _ = install_initial_tree(root, repo, version="2.7.0")
            orig_current = os.readlink(upaths.current_link)

            (repo / "version.txt").write_text("2.7.1\n", encoding="utf-8")
            (repo / "src" / "a.txt").write_text("new-a\n", encoding="utf-8")
            run_git(repo, "add", "-A")
            run_git(repo, "commit", "-m", "feat: bump")

            serve_bad = root / "serve_hash"
            with CountingServer(serve_bad) as srv:
                fixture.build_fixture_release(
                    repo_root=repo,
                    ref="HEAD",
                    version="2.7.1",
                    out_dir=serve_bad,
                    base_url=srv.base_url,
                    break_kind="hash_mismatch",
                )
                rc = stage.stage_manifest(upaths, serve_bad / "latest" / "manifest.json", qs_probe=False, ski_probe=False)
                self.assertNotEqual(rc, 0)
                st = status.read_status(upaths.status_file)
                self.assertEqual(st["state"], "error")
                self.assertEqual(st["error_code"], "hash_mismatch")
                self.assertIn("version.txt", st["error_message"])
                self.assertEqual(os.readlink(upaths.current_link), orig_current)

            serve_404 = root / "serve_404"
            with CountingServer(serve_404) as srv:
                fixture.build_fixture_release(
                    repo_root=repo,
                    ref="HEAD",
                    version="2.7.1",
                    out_dir=serve_404,
                    base_url=srv.base_url,
                    break_kind="missing_file",
                )
                rc = stage.stage_manifest(upaths, serve_404 / "latest" / "manifest.json", qs_probe=False, ski_probe=False)
                self.assertNotEqual(rc, 0)
                st = status.read_status(upaths.status_file)
                self.assertEqual(st["state"], "error")
                self.assertEqual(st["error_code"], "network")

            serve_trunc = root / "serve_trunc"
            with CountingServer(serve_trunc, truncate_paths={"/files/v2.7.1/version.txt"}) as srv:
                fixture.build_fixture_release(
                    repo_root=repo,
                    ref="HEAD",
                    version="2.7.1",
                    out_dir=serve_trunc,
                    base_url=srv.base_url,
                )
                rc = stage.stage_manifest(upaths, serve_trunc / "latest" / "manifest.json", qs_probe=False, ski_probe=False)
                self.assertNotEqual(rc, 0)
                st = status.read_status(upaths.status_file)
                self.assertEqual(st["state"], "error")
                self.assertEqual(st["error_code"], "network")

    def test_newer_release_replaces_pending_and_prunes_old(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_fixture_repo(root, version="2.7.0")
            upaths, _ = install_initial_tree(root, repo, version="2.7.0")

            (repo / "version.txt").write_text("2.7.1\n", encoding="utf-8")
            (repo / "src" / "a.txt").write_text("a-271\n", encoding="utf-8")
            run_git(repo, "add", "-A")
            run_git(repo, "commit", "-m", "v2.7.1")

            serve1 = root / "s1"
            with CountingServer(serve1) as srv:
                fixture.build_fixture_release(repo, "HEAD", "2.7.1", serve1, srv.base_url)
                self.assertEqual(stage.stage_manifest(upaths, serve1 / "latest" / "manifest.json", qs_probe=False, ski_probe=False), 0)
            first_pending = upaths.pending_link.resolve()
            self.assertTrue(first_pending.is_dir())

            (repo / "version.txt").write_text("2.7.2\n", encoding="utf-8")
            (repo / "src" / "a.txt").write_text("a-272\n", encoding="utf-8")
            run_git(repo, "add", "-A")
            run_git(repo, "commit", "-m", "v2.7.2")

            serve2 = root / "s2"
            with CountingServer(serve2) as srv:
                fixture.build_fixture_release(repo, "HEAD", "2.7.2", serve2, srv.base_url)
                self.assertEqual(stage.stage_manifest(upaths, serve2 / "latest" / "manifest.json", qs_probe=False, ski_probe=False), 0)
            second_pending = upaths.pending_link.resolve()
            self.assertNotEqual(first_pending, second_pending)
            self.assertFalse(first_pending.exists())
            self.assertTrue(second_pending.is_dir())

    def test_blocked_and_system_tier_reasons(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_fixture_repo(root, version="2.7.0", system_rev=1)
            upaths, cur_m = install_initial_tree(root, repo, version="2.7.0", system_rev=1)

            (repo / "version.txt").write_text("2.8.0\n", encoding="utf-8")
            (repo / "src" / "scripts" / "update" / "migrations").mkdir(parents=True, exist_ok=True)
            (repo / "src" / "scripts" / "update" / "migrations" / "0001-sys.sh").write_text(
                "#!/usr/bin/env bash\n# scope: system\nset -euo pipefail\n",
                encoding="utf-8",
            )
            (repo / "nix" / "core.nix").write_text('version = "0.9.5";\n', encoding="utf-8")
            run_git(repo, "add", "-A")
            run_git(repo, "commit", "-m", "v2.8.0")

            out = root / "out"
            m = fixture.build_fixture_release(
                repo, "HEAD", "2.8.0", out, "http://127.0.0.1:1", system_rev=2, quickshell_min="0.4.0", ski_min="0.8.0"
            )

            cls = stage.classify_manifest(
                upaths,
                m,
                kind_name="script",
                current_version="2.7.0",
                current_manifest=cur_m,
                arch_name="aarch64",
                qs_version="0.3.2",
                ski_version="0.7.4",
            )
            self.assertEqual(cls["tier"], "system")
            self.assertIn("system_rev", cls["reasons"])
            self.assertIn("quickshell", cls["reasons"])
            self.assertIn("ski", cls["reasons"])
            self.assertIn("migration:0001-sys", cls["reasons"])
            self.assertIn("build:serpantinum-core", cls["reasons"])

            upaths.blocked_file.parent.mkdir(parents=True, exist_ok=True)
            upaths.blocked_file.write_text("2.8.0\n", encoding="utf-8")
            cls_blocked = stage.classify_manifest(
                upaths, m, kind_name="script", current_version="2.7.0", current_manifest=cur_m, qs_probe=False, ski_probe=False
            )
            self.assertEqual(cls_blocked["state"], "blocked")
            cls_cli = stage.classify_manifest(
                upaths, m, kind_name="script", current_version="2.7.0", current_manifest=cur_m, ignore_blocked=True, qs_probe=False, ski_probe=False
            )
            self.assertEqual(cls_cli["action"], "stage")

    def test_bootstrap_runs_different_engine_and_format_99(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_fixture_repo(root, version="2.7.0")
            upaths, _ = install_initial_tree(root, repo, version="2.7.0")
            marker = root / "bootstrapped.marker"

            (repo / "version.txt").write_text("2.9.0\n", encoding="utf-8")
            (repo / "src" / "scripts" / "update" / "engine.py").write_text(
                "#!/usr/bin/env python3\n"
                "import pathlib, sys\n"
                f"pathlib.Path({str(marker)!r}).write_text(' '.join(sys.argv[1:]), encoding='utf-8')\n"
                "sys.exit(0)\n",
                encoding="utf-8",
            )
            run_git(repo, "add", "-A")
            run_git(repo, "commit", "-m", "v2.9.0 custom engine")

            serve_dir = root / "serve_boot"
            with CountingServer(serve_dir) as srv:
                fixture.build_fixture_release(repo, "HEAD", "2.9.0", serve_dir, srv.base_url, break_kind="format_99")
                mbytes = (serve_dir / "latest" / "manifest.json").read_bytes()
                rc = stage.bootstrap_and_stage(upaths, mbytes, origin="self")
                self.assertEqual(rc, 0)
                self.assertTrue(marker.is_file())
                argv_seen = marker.read_text(encoding="utf-8")
                self.assertIn("stage", argv_seen)
                self.assertIn("--manifest", argv_seen)
                self.assertIn("--base", argv_seen)
                self.assertIn("--state", argv_seen)
                self.assertIn("--origin self", argv_seen)

            (repo / "version.txt").write_text("2.9.1\n", encoding="utf-8")
            (repo / "src" / "scripts" / "update" / "engine.py").write_text(
                "#!/usr/bin/env python3\nimport sys\nsys.exit(42)\n",
                encoding="utf-8",
            )
            run_git(repo, "add", "-A")
            run_git(repo, "commit", "-m", "v2.9.1 failing engine")

            serve_fail = root / "serve_boot_fail"
            with CountingServer(serve_fail) as srv:
                fixture.build_fixture_release(repo, "HEAD", "2.9.1", serve_fail, srv.base_url, break_kind="format_99")
                mbytes = (serve_fail / "latest" / "manifest.json").read_bytes()
                rc = stage.bootstrap_and_stage(upaths, mbytes, origin="self")
                self.assertEqual(rc, 1)
                st = status.read_status(upaths.status_file)
                self.assertEqual(st["state"], "error")
                self.assertEqual(st["error_code"], "unsupported")

    def test_lock_contention_exits_75_and_monotonic_progress(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_fixture_repo(root, version="2.7.0")
            upaths, _ = install_initial_tree(root, repo, version="2.7.0")

            (repo / "version.txt").write_text("2.7.1\n", encoding="utf-8")
            (repo / "src" / "a.txt").write_text("a" * 50000, encoding="utf-8")
            (repo / "src" / "b.txt").write_text("b" * 50000, encoding="utf-8")
            (repo / "src" / "c.txt").write_text("c" * 50000, encoding="utf-8")
            run_git(repo, "add", "-A")
            run_git(repo, "commit", "-m", "v2.7.1 big")

            serve_dir = root / "serve_lock"
            with CountingServer(serve_dir) as srv:
                fixture.build_fixture_release(repo, "HEAD", "2.7.1", serve_dir, srv.base_url)
                with lock.UpdateLock(upaths.lock_file, blocking=False):
                    rc = stage.stage_manifest(upaths, serve_dir / "latest" / "manifest.json", qs_probe=False, ski_probe=False)
                    self.assertEqual(rc, 75)

                seen: list[tuple[int, int]] = []

                def on_prog(fd, ft, bd, bt):
                    seen.append((fd, bd))

                rc = stage.stage_manifest(
                    upaths,
                    serve_dir / "latest" / "manifest.json",
                    progress_cb=on_prog,
                    qs_probe=False,
                    ski_probe=False,
                )
                self.assertEqual(rc, 0)
                self.assertTrue(len(seen) >= 2)
                for prev, nxt in zip(seen, seen[1:]):
                    self.assertLessEqual(prev[0], nxt[0])
                    self.assertLessEqual(prev[1], nxt[1])

    def test_offline_and_404_check_stay_quiet(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_fixture_repo(root, version="2.7.0")
            upaths, _ = install_initial_tree(root, repo, version="2.7.0")

            empty_dir = root / "empty"
            empty_dir.mkdir()
            with CountingServer(empty_dir) as srv:
                with mock.patch.dict(os.environ, {"SERPANTINUM_UPDATE_URL": f"{srv.base_url}/latest/manifest.json"}):
                    res, rc = stage.check_for_update(upaths, qs_probe=False, ski_probe=False)
                    self.assertEqual(rc, 0)
                    self.assertEqual(res["state"], "idle")

            with mock.patch.dict(os.environ, {"SERPANTINUM_UPDATE_URL": "http://127.0.0.1:1/latest/manifest.json"}):
                res, rc = stage.check_for_update(upaths, qs_probe=False, ski_probe=False)
                self.assertEqual(rc, 0)
                self.assertEqual(res["state"], "idle")

    def test_no_space_precheck_and_enospc(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_fixture_repo(root, version="2.7.0")
            upaths, _ = install_initial_tree(root, repo, version="2.7.0")

            (repo / "version.txt").write_text("2.7.1\n", encoding="utf-8")
            (repo / "src" / "a.txt").write_text("new\n", encoding="utf-8")
            run_git(repo, "add", "-A")
            run_git(repo, "commit", "-m", "v2.7.1")

            serve_dir = root / "serve_space"
            with CountingServer(serve_dir) as srv:
                fixture.build_fixture_release(repo, "HEAD", "2.7.1", serve_dir, srv.base_url)
                with mock.patch.object(stage, "_check_free_space", return_value=False):
                    rc = stage.stage_manifest(upaths, serve_dir / "latest" / "manifest.json", qs_probe=False, ski_probe=False)
                    self.assertEqual(rc, 1)
                    st = status.read_status(upaths.status_file)
                    self.assertEqual(st["error_code"], "no_space")

                with mock.patch.object(
                    stage,
                    "download_verified_to_temp",
                    side_effect=OSError(errno.ENOSPC, "No space left on device"),
                ):
                    rc = stage.stage_manifest(upaths, serve_dir / "latest" / "manifest.json", qs_probe=False, ski_probe=False)
                    self.assertEqual(rc, 1)
                    st = status.read_status(upaths.status_file)
                    self.assertEqual(st["error_code"], "no_space")


if __name__ == "__main__":
    unittest.main()
