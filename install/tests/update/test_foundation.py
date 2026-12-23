import errno
import hashlib
import json
import os
import stat
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from pathlib import Path
from unittest import mock

REPO = Path(__file__).resolve().parents[3]
ENGINE_DIR = REPO / "src" / "scripts" / "update"
if str(ENGINE_DIR) not in sys.path:
    sys.path.insert(0, str(ENGINE_DIR))

import kind
import lock
import manifest
import paths
import stage
import status
import store
import tree
import versions


def make_sample_manifest(files_map: dict, version: str = "2.7.0", commit: str | None = None, fmt: int = 1) -> dict:
    commit = commit or ("a" * 40)
    return {
        "format": fmt,
        "name": "serpantinum",
        "version": version,
        "tag": f"v{version}",
        "commit": commit,
        "created": "2026-12-02T12:00:00Z",
        "files_base": f"https://example.invalid/v{version}/",
        "engine": {
            "entry": "src/scripts/update/engine.py",
            "files": ["src/scripts/update/engine.py"],
        },
        "requires": {
            "system_rev": 1,
            "quickshell": "0.3.0",
            "ski": "0.7.4",
        },
        "binaries": {},
        "migrations": [],
        "files": files_map,
    }


def file_entry(content: bytes, mode: str = "644") -> dict:
    return {
        "sha256": hashlib.sha256(content).hexdigest(),
        "size": len(content),
        "mode": mode,
    }


class TestVersions(unittest.TestCase):
    def test_parse_and_compare(self):
        self.assertEqual(versions.parse_version("0.0.0"), (0, 0, 0))
        self.assertEqual(versions.parse_version("2.6.4"), (2, 6, 4))
        self.assertEqual(versions.parse_version("2.10.0"), (2, 10, 0))
        self.assertTrue(versions.is_newer("2.10.0", "2.9.9"))
        self.assertFalse(versions.is_newer("2.6.4", "2.6.4"))
        self.assertFalse(versions.is_newer("2.6.3", "2.6.4"))
        self.assertEqual(versions.compare_versions("2.6.4", "2.6.4"), 0)
        self.assertEqual(versions.compare_versions("2.6.3", "2.6.4"), -1)
        self.assertEqual(versions.compare_versions("2.6.5", "2.6.4"), 1)
        self.assertTrue(versions.is_at_least("0.3.2", "0.3.0"))
        self.assertFalse(versions.is_at_least("0.2.9", "0.3.0"))

    def test_reject_invalid_versions(self):
        bad = [
            "",
            "2.6",
            "2.6.4.1",
            "v2.6.4",
            "2.6.4-rc1",
            "2.6.4+meta",
            "02.6.4",
            "2.06.4",
            "abc",
            "2.6.4 ",
            None,
            123,
        ]
        for item in bad:
            with self.subTest(item=item):
                with self.assertRaises(ValueError):
                    versions.parse_version(item)
                self.assertFalse(versions.is_valid_version(item))


class TestManifestValidation(unittest.TestCase):
    def setUp(self):
        self.eng_bytes = b"print('ok')\n"
        self.ver_bytes = b"2.7.0\n"
        self.base_files = {
            "version.txt": file_entry(self.ver_bytes, "644"),
            "src/version.txt": {"symlink": "../version.txt"},
            "src/scripts/update/engine.py": file_entry(self.eng_bytes, "755"),
            "bin/serpantinum": file_entry(b"#!/usr/bin/env bash\n", "755"),
        }

    def test_valid_manifest(self):
        m = make_sample_manifest(dict(self.base_files))
        validated = manifest.validate_manifest(m)
        self.assertEqual(validated["version"], "2.7.0")

    def test_reject_parent_traversal(self):
        files = dict(self.base_files)
        files["src/../evil"] = file_entry(b"x")
        with self.assertRaises(manifest.ManifestError):
            manifest.validate_manifest(make_sample_manifest(files))

    def test_reject_absolute_path(self):
        files = dict(self.base_files)
        files["/etc/passwd"] = file_entry(b"x")
        with self.assertRaises(manifest.ManifestError):
            manifest.validate_manifest(make_sample_manifest(files))

    def test_reject_out_of_scope_path(self):
        files = dict(self.base_files)
        files["docs/readme.md"] = file_entry(b"x")
        with self.assertRaises(manifest.ManifestError):
            manifest.validate_manifest(make_sample_manifest(files))

    def test_reject_escaping_symlink(self):
        files = dict(self.base_files)
        files["src/escape"] = {"symlink": "../../outside"}
        with self.assertRaises(manifest.ManifestError):
            manifest.validate_manifest(make_sample_manifest(files))

    def test_reject_absolute_symlink(self):
        files = dict(self.base_files)
        files["src/abs"] = {"symlink": "/etc/passwd"}
        with self.assertRaises(manifest.ManifestError):
            manifest.validate_manifest(make_sample_manifest(files))

    def test_reject_duplicate_json_keys(self):
        raw = '{"format": 1, "files": {"bin/a": {"symlink": "b"}, "bin/a": {"symlink": "c"}}}'
        with self.assertRaises(manifest.ManifestError):
            manifest.parse_manifest_json(raw)

    def test_format_greater_than_supported(self):
        m = make_sample_manifest(dict(self.base_files), fmt=99)
        manifest.validate_bootstrap_manifest(m)
        with self.assertRaises(manifest.UnsupportedFormatError):
            manifest.validate_manifest(m)


class TestStoreAndTree(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.base = self.root / "data" / "serpantinum"
        self.state = self.root / "state" / "serpantinum"
        self.cache = self.root / "cache" / "serpantinum"
        self.config = self.root / "config" / "serpantinum"
        self.upaths = paths.UpdatePaths(
            base=self.base,
            state_dir=self.state,
            cache_dir=self.cache,
            config_dir=self.config,
            tree_root=self.base / "versions" / "2.7.0-aaaaaaaaaaaa",
            system_prefix=self.root / "usr_local",
            user_bin_dir=self.root / "home_bin",
        )
        self.obj_store = store.ObjectStore(self.upaths.objects_dir, self.upaths.objects_tmp_dir)

    def tearDown(self):
        tree.rmtree_readonly(self.root)
        self.tmp.cleanup()

    def _populate_and_build(self, version: str, commit: str, bin_body: bytes, extra: dict | None = None) -> tuple[Path, dict]:
        eng = b"#!/usr/bin/env python3\nprint('ok')\n"
        ver = f"{version}\n".encode("utf-8")
        blobs = {
            "version.txt": (ver, "644"),
            "src/scripts/update/engine.py": (eng, "755"),
            "bin/serpantinum": (bin_body, "755"),
        }
        if extra:
            blobs.update(extra)

        files_map = {"src/version.txt": {"symlink": "../version.txt"}}
        for rel, (data, mode) in blobs.items():
            entry = file_entry(data, mode)
            self.obj_store.put_bytes(data, entry["sha256"], mode)
            files_map[rel] = entry

        m = make_sample_manifest(files_map, version=version, commit=commit)
        manifest.validate_manifest(m)
        vid = paths.make_version_id(version, commit)
        tdir = tree.build_tree(self.upaths, self.obj_store, m, vid)
        return tdir, m

    def test_tree_build_realpath_symlink_and_readonly(self):
        tdir, m = self._populate_and_build("2.7.0", "a" * 40, b"#!/usr/bin/env bash\necho hi\n")
        bin_file = tdir / "bin" / "serpantinum"
        self.assertTrue(bin_file.is_file())
        self.assertFalse(bin_file.is_symlink())
        self.assertEqual(bin_file.resolve(), tdir.resolve() / "bin" / "serpantinum")
        self.assertEqual(bin_file.resolve().parents[1], tdir.resolve())

        ver_link = tdir / "src" / "version.txt"
        self.assertTrue(ver_link.is_symlink())
        self.assertEqual(os.readlink(ver_link), "../version.txt")
        self.assertEqual(ver_link.resolve(), tdir.resolve() / "version.txt")
        self.assertEqual(ver_link.read_text(encoding="utf-8").strip(), "2.7.0")

        obj_mode = stat.S_IMODE(bin_file.stat().st_mode)
        self.assertEqual(obj_mode, 0o555)
        ver_mode = stat.S_IMODE((tdir / "version.txt").stat().st_mode)
        self.assertEqual(ver_mode, 0o444)
        with self.assertRaises(PermissionError):
            open(tdir / "version.txt", "wb")

        self.assertTrue(tree.verify_tree(tdir, self.obj_store, m))

    def test_copy_fallback_when_hardlink_fails(self):
        orig_link = os.link

        def fail_eperm(src, dst):
            raise OSError(errno.EPERM, "Operation not permitted")

        logger = status.UpdateLogger(self.upaths.log_file, self.upaths.log_rotated_file)
        eng = b"#!/usr/bin/env python3\nprint('ok')\n"
        ver = b"2.7.0\n"
        e_eng = file_entry(eng, "755")
        e_ver = file_entry(ver, "644")
        self.obj_store.put_bytes(eng, e_eng["sha256"], "755")
        self.obj_store.put_bytes(ver, e_ver["sha256"], "644")
        m = make_sample_manifest(
            {
                "version.txt": e_ver,
                "src/version.txt": {"symlink": "../version.txt"},
                "src/scripts/update/engine.py": e_eng,
            },
            version="2.7.0",
            commit="b" * 40,
        )
        with mock.patch("os.link", side_effect=fail_eperm):
            tdir = tree.build_tree(self.upaths, self.obj_store, m, "2.7.0-bbbbbbbbbbbb", logger=logger)
        self.assertNotEqual((tdir / "version.txt").stat().st_ino, self.obj_store.object_path(e_ver["sha256"], "644").stat().st_ino)
        self.assertTrue(tree.verify_tree(tdir, self.obj_store, m, allow_copy=True))
        self.assertIn("falling back to file copy", self.upaths.log_file.read_text(encoding="utf-8"))
        self.assertIsNotNone(orig_link)

    def test_atomic_symlink_under_concurrent_reader(self):
        link = self.base / "current"
        tree.atomic_symlink(link, "versions/v1")
        stop = threading.Event()
        errors: list[BaseException] = []

        def reader():
            while not stop.is_set():
                try:
                    val = os.readlink(link)
                    if val not in ("versions/v1", "versions/v2"):
                        errors.append(AssertionError(f"unexpected target: {val}"))
                except BaseException as exc:
                    errors.append(exc)

        t = threading.Thread(target=reader)
        t.start()
        try:
            for idx in range(200):
                target = "versions/v1" if idx % 2 == 0 else "versions/v2"
                tree.atomic_symlink(link, target)
        finally:
            stop.set()
            t.join()

        self.assertEqual(errors, [])

    def test_gc_and_prune(self):
        t1, _ = self._populate_and_build("2.7.0", "1" * 40, b"v1\n", {"src/only_v1": (b"unique1", "644")})
        t2, _ = self._populate_and_build("2.7.1", "2" * 40, b"v2\n", {"src/only_v2": (b"unique2", "644")})
        t3, _ = self._populate_and_build("2.7.2", "3" * 40, b"v3\n", {"src/only_v3": (b"unique3", "644")})
        tree.atomic_symlink(self.upaths.current_link, f"versions/{t3.name}")
        tree.atomic_symlink(self.upaths.previous_link, f"versions/{t2.name}")

        stale_part = self.upaths.versions_dir / "2.7.9-999999999999.part"
        stale_part.mkdir(parents=True)
        (stale_part / "junk").write_text("x", encoding="utf-8")

        self.upaths.objects_tmp_dir.mkdir(parents=True, exist_ok=True)
        (self.upaths.objects_tmp_dir / "abandoned").write_text("y", encoding="utf-8")

        (self.upaths.update_cache_dir / "engine-2.7.0").mkdir(parents=True)
        time.sleep(0.02)
        (self.upaths.update_cache_dir / "engine-2.7.2").mkdir(parents=True)

        self.upaths.log_file.parent.mkdir(parents=True, exist_ok=True)
        self.upaths.log_file.write_bytes(b"x" * (1024 * 1024 + 10))

        summary = tree.prune_base(self.upaths, self.obj_store)
        self.assertEqual(summary["removed_versions"], 2)
        self.assertFalse(t1.exists())
        self.assertFalse(stale_part.exists())
        self.assertTrue(t2.exists())
        self.assertTrue(t3.exists())
        self.assertGreaterEqual(summary["removed_objects"], 1)
        self.assertFalse(self.obj_store.exists(hashlib.sha256(b"unique1").hexdigest(), "644"))
        self.assertTrue(self.obj_store.exists(hashlib.sha256(b"unique2").hexdigest(), "644"))
        self.assertTrue(self.obj_store.exists(hashlib.sha256(b"unique3").hexdigest(), "644"))
        self.assertFalse((self.upaths.update_cache_dir / "engine-2.7.0").exists())
        self.assertTrue((self.upaths.update_cache_dir / "engine-2.7.2").exists())
        self.assertTrue(self.upaths.log_rotated_file.exists())


class TestLock(unittest.TestCase):
    def test_nonblocking_busy_and_timeout(self):
        with tempfile.TemporaryDirectory() as tmp:
            lpath = Path(tmp) / "lock"
            with lock.UpdateLock(lpath, blocking=False):
                with self.assertRaises(lock.LockBusyError):
                    with lock.UpdateLock(lpath, blocking=False):
                        pass
                with self.assertRaises(lock.LockBusyError):
                    with lock.UpdateLock(lpath, blocking=True, timeout=0.1):
                        pass
            with lock.UpdateLock(lpath, blocking=False):
                pass


class TestKindAndEngineCli(unittest.TestCase):
    def test_detect_kinds(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            fake_os = root / "os-release"
            fake_os.write_text('ID=arch\n', encoding="utf-8")

            dev_tree = root / "repo"
            dev_tree.mkdir()
            self.assertEqual(kind.detect_kind(dev_tree, os_release_path=fake_os), "dev")

            pkg_tree = root / "pkg"
            pkg_tree.mkdir()
            (pkg_tree / "package-managed").write_text("pacman\n", encoding="utf-8")
            self.assertEqual(kind.detect_kind(pkg_tree, os_release_path=fake_os), "package")

            nixos_os = root / "nixos-release"
            nixos_os.write_text('ID=nixos\n', encoding="utf-8")
            self.assertEqual(kind.detect_kind(dev_tree, os_release_path=nixos_os), "nix")

            base = root / "serpantinum"
            vtree = base / "versions" / "2.7.0-aaaaaaaaaaaa"
            vtree.mkdir(parents=True)
            tree.atomic_symlink(base / "current", "versions/2.7.0-aaaaaaaaaaaa")
            self.assertEqual(kind.detect_kind(vtree, base=base, os_release_path=fake_os), "script")

            legacy_base = root / "legacy_serp"
            (legacy_base / "bin").mkdir(parents=True)
            (legacy_base / "src").mkdir(parents=True)
            self.assertEqual(kind.detect_kind(legacy_base, base=legacy_base, os_release_path=fake_os), "legacy")

    def test_check_layout_links(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            base = root / "serpantinum"
            vtree = base / "versions" / "2.7.0-aaaaaaaaaaaa"
            (vtree / "bin").mkdir(parents=True)
            (vtree / "libexec").mkdir(parents=True)
            tree.atomic_symlink(base / "current", "versions/2.7.0-aaaaaaaaaaaa")
            up = paths.UpdatePaths(
                base=base,
                state_dir=root / "state",
                cache_dir=root / "cache",
                config_dir=root / "config",
                tree_root=vtree,
                system_prefix=root / "usr_local",
                user_bin_dir=root / "home_bin",
            )
            ok, issues = kind.check_layout_links(up)
            self.assertFalse(ok)
            self.assertTrue(issues)

            for name, rel in kind.REQUIRED_USER_LINKS:
                tree.atomic_symlink(up.user_bin_dir / name, str(up.current_link / rel))
            for name, rel in kind.REQUIRED_SYSTEM_LINKS:
                tree.atomic_symlink(up.system_bin_dir / name, str(up.current_link / rel))

            ok, issues = kind.check_layout_links(up)
            self.assertTrue(ok, issues)

            (up.system_bin_dir / "serpantinum-core").unlink()
            (up.system_bin_dir / "serpantinum-core").write_text("binary", encoding="utf-8")
            ok, issues = kind.check_layout_links(up)
            self.assertFalse(ok)
            self.assertTrue(any("serpantinum-core" in item for item in issues))

    def test_engine_status_isolated_mode(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ)
            env["HOME"] = tmp
            env["XDG_DATA_HOME"] = os.path.join(tmp, "share")
            env["XDG_STATE_HOME"] = os.path.join(tmp, "state")
            env["XDG_CACHE_HOME"] = os.path.join(tmp, "cache")
            env["XDG_CONFIG_HOME"] = os.path.join(tmp, "config")
            env.pop("QS_STATE_DIR", None)
            env.pop("QS_CACHE_DIR", None)
            env.pop("QS_CONFIG_DIR", None)
            out = subprocess.check_output(
                [sys.executable, "-I", str(ENGINE_DIR / "engine.py"), "status", "--json"],
                env=env,
                text=True,
            )
            parsed = json.loads(out)
            self.assertIn("state", parsed)
            self.assertIn("kind", parsed)
            self.assertIn("current", parsed)


class TestStatusWritesAndDurability(unittest.TestCase):
    def test_atomic_write_durable_flag_controls_fsync(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            with mock.patch.object(status.os, "fsync", wraps=os.fsync) as fsync_mock:
                status.atomic_write_text(root / "durable.txt", "hello\n")
                self.assertEqual(fsync_mock.call_count, 1)
                status.atomic_write_text(root / "nondurable.txt", "world\n", durable=False)
                self.assertEqual(fsync_mock.call_count, 1)
            self.assertEqual((root / "durable.txt").read_text(encoding="utf-8"), "hello\n")
            self.assertEqual((root / "nondurable.txt").read_text(encoding="utf-8"), "world\n")

    def test_write_status_noop_when_unchanged_and_writes_on_semantic_change(self):
        with tempfile.TemporaryDirectory() as tmp:
            st_path = Path(tmp) / "status.json"
            first = status.write_status(st_path, {"state": "idle", "kind": "script", "current": "2.6.0"})
            self.assertTrue(st_path.is_file())
            first_stat = st_path.stat()

            with mock.patch.object(status, "atomic_write_json", wraps=status.atomic_write_json) as write_mock:
                second = status.write_status(st_path, {"state": "idle", "kind": "script", "current": "2.6.0"})
                self.assertEqual(write_mock.call_count, 0)
                self.assertEqual(second["updated_at"], first["updated_at"])
                self.assertEqual(st_path.stat().st_ino, first_stat.st_ino)

                third = status.write_status(
                    st_path,
                    {"state": "available", "kind": "script", "current": "2.6.0", "target": "2.7.0"},
                )
                self.assertEqual(write_mock.call_count, 1)
                self.assertEqual(third["state"], "available")
                self.assertEqual(third["target"], "2.7.0")
                on_disk = json.loads(st_path.read_text(encoding="utf-8"))
                self.assertEqual(on_disk["state"], "available")
                self.assertEqual(on_disk["target"], "2.7.0")

    def test_check_last_check_and_progress_skip_fsync_while_durable_paths_fsync(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            base = root / "base"
            state = root / "state"
            vtree = base / "versions" / "2.6.0-aaaaaaaaaaaa"
            vtree.mkdir(parents=True)
            (vtree / "version.txt").write_text("2.6.0\n", encoding="utf-8")
            tree.atomic_symlink(base / "current", "versions/2.6.0-aaaaaaaaaaaa")
            up = paths.UpdatePaths.resolve(base=base, state_dir=state, tree_root=vtree)

            manifest_data = make_sample_manifest(
                {
                    "version.txt": file_entry(b"2.6.0\n", "644"),
                    "src/scripts/update/engine.py": file_entry(b"print('ok')\n", "755"),
                },
                version="2.6.0",
            )
            raw_manifest = json.dumps(manifest_data).encode("utf-8")

            with mock.patch.object(stage, "detect_kind", return_value="script"), \
                 mock.patch.object(stage, "check_layout_links", return_value=(True, [])), \
                 mock.patch.object(stage, "fetch_bytes", return_value=raw_manifest), \
                 mock.patch.object(status.os, "fsync", wraps=os.fsync) as fsync_mock:
                res1, rc1 = stage.check_for_update(up, qs_probe=False, ski_probe=False)
                self.assertEqual(rc1, 0)
                self.assertEqual(res1["state"], "idle")
                self.assertEqual(fsync_mock.call_count, 1)

                res2, rc2 = stage.check_for_update(up, qs_probe=False, ski_probe=False)
                self.assertEqual(rc2, 0)
                self.assertEqual(res2["state"], "idle")
                self.assertEqual(fsync_mock.call_count, 1)

            with mock.patch.object(status.os, "fsync", wraps=os.fsync) as fsync_mock:
                status.write_status(
                    up.status_file,
                    {
                        "state": "downloading",
                        "kind": "script",
                        "current": "2.6.0",
                        "target": "2.7.0",
                        "progress": {"files_done": 1, "files_total": 2, "bytes_done": 10, "bytes_total": 20},
                    },
                    durable=False,
                )
                self.assertEqual(fsync_mock.call_count, 0)
                status.write_status(
                    up.status_file,
                    {"state": "ready", "kind": "script", "current": "2.6.0", "target": "2.7.0"},
                )
                self.assertEqual(fsync_mock.call_count, 1)


if __name__ == "__main__":
    unittest.main()
