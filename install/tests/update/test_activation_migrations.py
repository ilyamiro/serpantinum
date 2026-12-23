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

import activation
import deploy_local
import engine
import fixture
import migrations
import stage
import status
import test_stage_and_bootstrap as tsb


class TelemetrySink:
    def __init__(self):
        self.payloads: list[dict] = []
        outer = self

        class Handler(http.server.BaseHTTPRequestHandler):
            def log_message(self, fmt, *args):
                return

            def do_POST(self):
                length = int(self.headers.get("Content-Length", "0"))
                body = self.rfile.read(length)
                try:
                    outer.payloads.append(json.loads(body.decode("utf-8")))
                except ValueError:
                    outer.payloads.append({"raw": body.decode("utf-8", "replace")})
                self.send_response(200)
                self.end_headers()
                self.wfile.write(b"ok")

        class ReusableTCPServer(socketserver.ThreadingTCPServer):
            allow_reuse_address = True

        self._httpd = ReusableTCPServer(("127.0.0.1", 0), Handler)
        self.url = f"http://127.0.0.1:{self._httpd.server_address[1]}/event"
        self._thread = threading.Thread(target=self._httpd.serve_forever, daemon=True)

    def __enter__(self) -> "TelemetrySink":
        self._thread.start()
        return self

    def __exit__(self, exc_type, exc, tb) -> None:
        self._httpd.shutdown()
        self._httpd.server_close()
        self._thread.join(timeout=2)


def make_repo_with_telemetry(root: Path, version: str = "2.7.0", system_rev: int = 1) -> Path:
    repo = tsb.make_fixture_repo(root, version=version, system_rev=system_rev)
    shutil.copy2(REPO / "install" / "modules" / "telemetry.sh", repo / "install" / "modules" / "telemetry.sh")
    shutil.copy2(REPO / "install" / "modules" / "os_release.sh", repo / "install" / "modules" / "os_release.sh")
    shutil.copy2(UPDATE_DIR / "migrate_lib.sh", repo / "src" / "scripts" / "update" / "migrate_lib.sh")
    tsb.run_git(repo, "add", "-A")
    tsb.run_git(repo, "commit", "-m", "chore: add telemetry and migrate_lib")
    return repo


def stage_commit(upaths, repo: Path, root: Path, version: str, origin: str = "self", system_rev: int | None = None):
    serve_dir = root / f"serve_{version}_{origin}"
    with tsb.CountingServer(serve_dir) as srv:
        fixture.build_fixture_release(repo, "HEAD", version, serve_dir, srv.base_url, system_rev=system_rev)
        rc = stage.stage_manifest(
            upaths,
            serve_dir / "latest" / "manifest.json",
            origin=origin,
            qs_probe=False,
            ski_probe=False,
        )
        return rc


class TestActivationMigrationsTelemetry(unittest.TestCase):
    def setUp(self):
        self._old_retry = os.environ.get("SERPANTINUM_UPDATE_RETRY_DELAY")
        self._old_os_rel = os.environ.get("SERPANTINUM_OS_RELEASE")
        self._os_tmp = tempfile.TemporaryDirectory()
        self._os_rel = Path(self._os_tmp.name) / "os-release"
        self._os_rel.write_text('ID=cachyos\nPRETTY_NAME="CachyOS Linux"\n', encoding="utf-8")
        os.environ["SERPANTINUM_UPDATE_RETRY_DELAY"] = "0.01"
        os.environ["SERPANTINUM_OS_RELEASE"] = str(self._os_rel)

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

    def test_activate_preserves_state_keys_and_confirm_sends_telemetry_once(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_repo_with_telemetry(root, version="2.7.0", system_rev=1)
            upaths, _ = tsb.install_initial_tree(root, repo, version="2.7.0", system_rev=1)
            upaths.version_state_file.write_text(
                'SERPANTINUM_VERSION="2.7.0"\n'
                'PREVIOUS_VERSION="2.6.4"\n'
                'SERPANTINUM_COMMIT="oldcommit"\n'
                'TELEMETRY_ID="1033a555-8580-43ba-893a-07abbb58f633"\n'
                'ENABLE_TELEMETRY="true"\n'
                'SELECTED_COMPOSITORS="hyprland niri"\n'
                'OPT_SDDM="true"\n'
                'SDDM_WAYLAND="false"\n'
                'INSTALL_FULL_WALLPAPERS="true"\n'
                'SERPANTINUM_SYSTEM_REV="1"\n',
                encoding="utf-8",
            )

            (repo / "version.txt").write_text("2.7.1\n", encoding="utf-8")
            tsb.run_git(repo, "add", "-A")
            tsb.run_git(repo, "commit", "-m", "v2.7.1")

            self.assertEqual(stage_commit(upaths, repo, root, "2.7.1", origin="self"), 0)
            old_cur = os.readlink(upaths.current_link)
            pend_target = os.readlink(upaths.pending_link)

            act = activation.preflight(upaths, qs_probe=False, ski_probe=False)
            self.assertEqual(act, "activate")
            self.assertEqual(os.readlink(upaths.current_link), pend_target)
            self.assertEqual(os.readlink(upaths.previous_link), old_cur)
            self.assertFalse(upaths.pending_link.exists())

            state_text = upaths.version_state_file.read_text(encoding="utf-8")
            self.assertIn('SERPANTINUM_VERSION="2.7.1"', state_text)
            self.assertIn('PREVIOUS_VERSION="2.7.0"', state_text)
            self.assertIn('TELEMETRY_ID="1033a555-8580-43ba-893a-07abbb58f633"', state_text)
            self.assertIn('SELECTED_COMPOSITORS="hyprland niri"', state_text)
            self.assertIn('OPT_SDDM="true"', state_text)
            self.assertIn('INSTALL_FULL_WALLPAPERS="true"', state_text)
            self.assertIn('SERPANTINUM_SYSTEM_REV="1"', state_text)

            self.assertEqual(activation.preflight(upaths, qs_probe=False, ski_probe=False), "run")
            self.assertEqual(activation.post_activate(upaths), "ok")
            act_data = activation.read_activation(upaths)
            self.assertEqual(act_data["started"], 1)

            with TelemetrySink() as sink:
                with mock.patch.dict(
                    os.environ,
                    {"SERPANTINUM_TELEMETRY_URL": sink.url, "OS_RELEASE_FILE": str(self._os_rel)},
                ):
                    self.assertEqual(activation.confirm(upaths), 0)
                    deadline = time.monotonic() + 5.0
                    while not sink.payloads and time.monotonic() < deadline:
                        time.sleep(0.05)
                    self.assertEqual(len(sink.payloads), 1)
                    payload = sink.payloads[0]
                    self.assertEqual(payload["type"], "done")
                    self.assertEqual(payload["method"], "self")
                    self.assertEqual(payload["version"], "2.7.1")
                    self.assertEqual(payload["old_version"], "2.7.0")
                    self.assertEqual(activation.confirm(upaths), 0)
                    time.sleep(0.15)
                    self.assertEqual(len(sink.payloads), 1)

            self.assertIsNone(activation.read_activation(upaths))
            st = status.read_status(upaths.status_file)
            self.assertEqual(st["state"], "idle")

    def test_started_threshold_and_no_telemetry_when_disabled_or_rollback(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_repo_with_telemetry(root, version="2.7.0", system_rev=1)
            upaths, _ = tsb.install_initial_tree(root, repo, version="2.7.0", system_rev=1)
            upaths.version_state_file.write_text(
                'SERPANTINUM_VERSION="2.7.0"\nENABLE_TELEMETRY="false"\nSERPANTINUM_SYSTEM_REV="1"\n',
                encoding="utf-8",
            )

            self.assertEqual(activation.rollback(upaths), 1)

            (repo / "version.txt").write_text("2.7.1\n", encoding="utf-8")
            tsb.run_git(repo, "add", "-A")
            tsb.run_git(repo, "commit", "-m", "v2.7.1")
            self.assertEqual(stage_commit(upaths, repo, root, "2.7.1", origin="cli"), 0)

            old_cur = os.readlink(upaths.current_link)
            self.assertEqual(activation.preflight(upaths, qs_probe=False, ski_probe=False), "activate")
            self.assertEqual(activation.post_activate(upaths), "ok")
            self.assertEqual(activation.preflight(upaths, qs_probe=False, ski_probe=False), "run")
            self.assertEqual(activation.post_activate(upaths), "ok")

            with TelemetrySink() as sink:
                with mock.patch.dict(os.environ, {"SERPANTINUM_TELEMETRY_URL": sink.url}):
                    self.assertEqual(activation.preflight(upaths, qs_probe=False, ski_probe=False), "rollback")
                    time.sleep(0.15)
                    self.assertEqual(sink.payloads, [])

            self.assertEqual(os.readlink(upaths.current_link), old_cur)
            self.assertEqual(upaths.blocked_file.read_text(encoding="utf-8").strip(), "2.7.1")
            st = status.read_status(upaths.status_file)
            self.assertEqual(st["state"], "rolled_back")
            self.assertEqual(st["rolled_back_from"], "2.7.1")
            self.assertEqual(st["rolled_back_to"], "2.7.0")
            self.assertEqual(st["rollback_reason"], "never_confirmed")

    def deploy_two_builds_of_one_version(self, root: Path):
        repo = make_repo_with_telemetry(root, version="2.7.3", system_rev=1)
        upaths, _ = tsb.install_initial_tree(root, repo, version="2.7.3", system_rev=1)
        commits = []
        for name in ("first", "second"):
            (repo / "src" / "build.txt").write_text(name, encoding="utf-8")
            tsb.run_git(repo, "add", "-A")
            tsb.run_git(repo, "commit", "-m", f"chore: {name}")
            commits.append(tsb.run_git(repo, "rev-parse", "HEAD"))
            deploy_local.deploy_local(upaths, repo, "2.7.3", commits[-1])
        return upaths, commits

    def start(self, upaths) -> str:
        action = activation.preflight(upaths, qs_probe=False, ski_probe=False)
        if action != "rollback":
            activation.post_activate(upaths)
        return action

    def test_clean_stops_do_not_count_as_failed_starts(self):
        with tempfile.TemporaryDirectory() as tmp:
            upaths, _ = self.deploy_two_builds_of_one_version(Path(tmp))
            current = os.readlink(upaths.current_link)
            for _ in range(5):
                self.assertEqual(self.start(upaths), "run")
                self.assertFalse(upaths.clean_stop_file.exists())
                upaths.clean_stop_file.touch()
            self.assertEqual(self.start(upaths), "run")
            self.assertEqual(activation.read_activation(upaths)["started"], 1)
            self.assertEqual(self.start(upaths), "run")
            self.assertEqual(self.start(upaths), "rollback")
            self.assertNotEqual(os.readlink(upaths.current_link), current)

    def test_stale_clean_stop_marker_never_goes_below_zero(self):
        with tempfile.TemporaryDirectory() as tmp:
            upaths, _ = self.deploy_two_builds_of_one_version(Path(tmp))
            upaths.clean_stop_file.touch()
            self.assertEqual(activation.preflight(upaths, qs_probe=False, ski_probe=False), "run")
            self.assertEqual(activation.read_activation(upaths)["started"], 0)
            self.assertFalse(upaths.clean_stop_file.exists())
            activation.clear_activation(upaths)
            upaths.clean_stop_file.touch()
            self.assertEqual(activation.preflight(upaths, qs_probe=False, ski_probe=False), "run")
            self.assertFalse(upaths.clean_stop_file.exists())

    def test_same_version_rollback_names_commits_and_exit_code(self):
        with tempfile.TemporaryDirectory() as tmp:
            upaths, (good, bad) = self.deploy_two_builds_of_one_version(Path(tmp))
            args = ["rollback", "--reason", "start_failed", "--exit-code", "139"]
            args += ["--base", str(upaths.base), "--state", str(upaths.state_dir)]
            self.assertEqual(engine.main(args), 0)
            st = status.read_status(upaths.status_file)
            self.assertEqual(st["rolled_back_from"], f"2.7.3 ({bad[:7]})")
            self.assertEqual(st["rolled_back_to"], f"2.7.3 ({good[:7]})")
            self.assertEqual(st["current"], "2.7.3")
            self.assertIn(
                f"rolled back from 2.7.3 ({bad[:7]}) to 2.7.3 ({good[:7]}) (reason=start_failed, exit_code=139)",
                upaths.log_file.read_text(encoding="utf-8"),
            )
            self.assertEqual(upaths.blocked_file.read_text(encoding="utf-8").strip(), "2.7.3")
            self.assertIn('SERPANTINUM_VERSION="2.7.3"', upaths.version_state_file.read_text(encoding="utf-8"))

    def test_system_tier_blocks_activation_until_satisfied(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_repo_with_telemetry(root, version="2.7.0", system_rev=1)
            upaths, _ = tsb.install_initial_tree(root, repo, version="2.7.0", system_rev=1)

            (repo / "version.txt").write_text("2.8.0\n", encoding="utf-8")
            tsb.run_git(repo, "add", "-A")
            tsb.run_git(repo, "commit", "-m", "v2.8.0")
            self.assertEqual(stage_commit(upaths, repo, root, "2.8.0", system_rev=2), 0)

            self.assertEqual(activation.preflight(upaths, qs_probe=False, ski_probe=False), "run")
            self.assertTrue(upaths.pending_link.is_symlink())

            activation.update_version_state_file(upaths.version_state_file, system_rev=2)
            self.assertEqual(activation.preflight(upaths, qs_probe=False, ski_probe=False), "activate")
            self.assertFalse(upaths.pending_link.exists())

    def test_apply_restart_drops_tree_paths_inherited_from_another_version(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_repo_with_telemetry(root, version="2.7.0", system_rev=1)
            upaths, _ = tsb.install_initial_tree(root, repo, version="2.7.0", system_rev=1)
            old_src = str(upaths.versions_dir / "2.6.9-0000000" / "src")
            inherited = {
                "SERPANTINUM_DIR": old_src,
                "MAIN_QML": old_src + "/quickshell/Shell.qml",
                "SERPANTINUM_UPDATE_URL": "http://127.0.0.1:1/latest/manifest.json",
            }
            with mock.patch.dict(os.environ, inherited), mock.patch.object(activation.subprocess, "Popen") as popen:
                self.assertEqual(activation.apply_update(upaths), 0)
            env = popen.call_args.kwargs["env"]
            self.assertNotIn("SERPANTINUM_DIR", env)
            self.assertNotIn("MAIN_QML", env)
            self.assertEqual(env["SERPANTINUM_UPDATE_URL"], inherited["SERPANTINUM_UPDATE_URL"])

            dev_dir = str(root / "checkout" / "src")
            with mock.patch.dict(os.environ, {"SERPANTINUM_DIR": dev_dir}), mock.patch.object(activation.subprocess, "Popen") as popen:
                self.assertEqual(activation.apply_update(upaths), 0)
            self.assertEqual(popen.call_args.kwargs["env"]["SERPANTINUM_DIR"], dev_dir)

    def test_migrations_order_idempotency_backups_scope_and_failure_rollback(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_repo_with_telemetry(root, version="2.7.0", system_rev=1)
            upaths, _ = tsb.install_initial_tree(root, repo, version="2.7.0", system_rev=1)

            upaths.config_dir.mkdir(parents=True, exist_ok=True)
            cfg = upaths.config_dir / "settings.json"
            cfg.write_text('{"v": 0}\n', encoding="utf-8")
            order_log = upaths.state_dir / "mig_order.log"

            mig_dir = repo / "src" / "scripts" / "update" / "migrations"
            mig_dir.mkdir(parents=True, exist_ok=True)
            (mig_dir / "0001-first.sh").write_text(
                "#!/usr/bin/env bash\n"
                "# scope: user\n"
                "set -euo pipefail\n"
                'source "$SERPANTINUM_DIR/scripts/update/migrate_lib.sh"\n'
                'backup_file "$SERPANTINUM_CONFIG_DIR/settings.json"\n'
                'echo "0001" >> "$SERPANTINUM_STATE_DIR/mig_order.log"\n'
                'echo \'{"v": 1}\' > "$SERPANTINUM_CONFIG_DIR/settings.json"\n',
                encoding="utf-8",
            )
            (mig_dir / "0002-sys.sh").write_text(
                "#!/usr/bin/env bash\n"
                "# scope: system\n"
                "set -euo pipefail\n"
                'echo "0002" >> "$SERPANTINUM_STATE_DIR/mig_order.log"\n',
                encoding="utf-8",
            )
            (mig_dir / "0003-second.sh").write_text(
                "#!/usr/bin/env bash\n"
                "# scope: user\n"
                "set -euo pipefail\n"
                'echo "0003" >> "$SERPANTINUM_STATE_DIR/mig_order.log"\n',
                encoding="utf-8",
            )

            ok, ran, failed = migrations.run_pending_migrations(upaths, repo, scope="user")
            self.assertTrue(ok)
            self.assertIsNone(failed)
            self.assertEqual(ran, ["0001-first", "0003-second"])
            self.assertEqual(order_log.read_text(encoding="utf-8").splitlines(), ["0001", "0003"])
            backup_rel = str(cfg).lstrip("/")
            backup_copy = upaths.backups_dir / "0001-first" / backup_rel
            self.assertTrue(backup_copy.is_file())
            self.assertEqual(backup_copy.read_text(encoding="utf-8"), '{"v": 0}\n')

            ok2, ran2, _ = migrations.run_pending_migrations(upaths, repo, scope="user")
            self.assertTrue(ok2)
            self.assertEqual(ran2, [])

            ok_sys, ran_sys, _ = migrations.run_pending_migrations(upaths, repo, scope="system")
            self.assertTrue(ok_sys)
            self.assertEqual(ran_sys, ["0002-sys"])

            upaths2, _ = tsb.install_initial_tree(root / "fresh", repo, version="2.7.0", system_rev=1)
            marked = migrations.mark_all_applied(upaths2, repo)
            self.assertEqual(marked, ["0001-first", "0002-sys", "0003-second"])
            ok_none, ran_none, _ = migrations.run_pending_migrations(upaths2, repo, scope="user")
            self.assertTrue(ok_none)
            self.assertEqual(ran_none, [])

            (repo / "version.txt").write_text("2.7.5\n", encoding="utf-8")
            (mig_dir / "0004-broken.sh").write_text(
                "#!/usr/bin/env bash\n"
                "# scope: user\n"
                "set -euo pipefail\n"
                'source "$SERPANTINUM_DIR/scripts/update/migrate_lib.sh"\n'
                'backup_file "$SERPANTINUM_CONFIG_DIR/settings.json"\n'
                "exit 1\n",
                encoding="utf-8",
            )
            tsb.run_git(repo, "add", "-A")
            tsb.run_git(repo, "commit", "-m", "v2.7.5 broken migration")
            self.assertEqual(stage_commit(upaths, repo, root, "2.7.5"), 0)
            old_cur = os.readlink(upaths.current_link)
            self.assertEqual(activation.preflight(upaths, qs_probe=False, ski_probe=False), "activate")
            self.assertEqual(activation.post_activate(upaths), "rollback")
            self.assertEqual(os.readlink(upaths.current_link), old_cur)
            st = status.read_status(upaths.status_file)
            self.assertEqual(st["state"], "rolled_back")
            self.assertEqual(st["error_code"], "migration")
            self.assertIn("0004-broken", st["error_message"])
            self.assertTrue((upaths.backups_dir / "0004-broken" / backup_rel).is_file())

    def test_serpantinumd_static_checks(self):
        daemon_path = REPO / "bin" / "serpantinumd"
        subprocess.check_call(["bash", "-n", str(daemon_path)])
        subprocess.check_call(["bash", "-n", str(UPDATE_DIR / "migrate_lib.sh")])
        subprocess.check_call(["bash", "-n", str(REPO / "install" / "modules" / "telemetry.sh")])
        body = daemon_path.read_text(encoding="utf-8")
        self.assertIn("unset SERPANTINUM_DIR MAIN_QML", body)
        self.assertIn('exec "$BASE_DIR/current/bin/serpantinumd"', body)
        self.assertIn("preflight", body)
        self.assertIn("post-activate", body)
        self.assertIn("rollback --reason start_failed", body)


if __name__ == "__main__":
    unittest.main()
