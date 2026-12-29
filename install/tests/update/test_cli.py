import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
UPDATE_DIR = REPO / "src" / "scripts" / "update"
TEST_DIR = Path(__file__).resolve().parent
for extra in (str(UPDATE_DIR), str(TEST_DIR)):
    if extra not in sys.path:
        sys.path.insert(0, extra)

import activation
import fixture
import test_stage_and_bootstrap as tsb
import tree


class TestUpdateCli(unittest.TestCase):
    def _cli_env(self, root: Path, upaths, os_rel: Path, lang: str = "en_US.UTF-8", update_url: str = "") -> dict:
        home = root / "home"
        env = dict(os.environ)
        env["HOME"] = str(home)
        env["XDG_DATA_HOME"] = str(home / ".local" / "share")
        env["XDG_STATE_HOME"] = str(home / ".local" / "state")
        env["XDG_CACHE_HOME"] = str(home / ".cache")
        env["XDG_CONFIG_HOME"] = str(home / ".config")
        env.pop("QS_STATE_DIR", None)
        env.pop("QS_CACHE_DIR", None)
        env.pop("QS_CONFIG_DIR", None)
        env.pop("SERPANTINUM_DIR", None)
        env.pop("I18N_DIR", None)
        env["SERPANTINUM_SYSTEM_PREFIX"] = str(upaths.system_prefix)
        env["SERPANTINUM_OS_RELEASE"] = str(os_rel)
        env["SERPANTINUM_DAEMON_PID_FILE"] = str(root / "no_daemon.pid")
        env["SERPANTINUM_UPDATE_RETRY_DELAY"] = "0.01"
        env["LANG"] = lang
        env["LC_ALL"] = lang
        guard_bin = root / "guard_bin"
        guard_bin.mkdir(exist_ok=True)
        guard_sudo = guard_bin / "sudo"
        if not guard_sudo.exists():
            guard_sudo.write_text("#!/usr/bin/env bash\nexit 1\n", encoding="utf-8")
            guard_sudo.chmod(0o755)
        env["PATH"] = f"{guard_bin}:{env.get('PATH', '')}"
        if update_url:
            env["SERPANTINUM_UPDATE_URL"] = update_url
        return env

    def _make_full_repo(self, root: Path, version: str = "2.7.0") -> Path:
        repo = tsb.make_fixture_repo(root, version=version, system_rev=1)
        shutil.copy2(REPO / "bin" / "serpantinum", repo / "bin" / "serpantinum")
        (repo / "bin" / "serpantinum").chmod(0o755)
        for s in ("caching.sh", "config.sh", "i18n.sh"):
            shutil.copy2(REPO / "src" / "scripts" / s, repo / "src" / "scripts" / s)
        (repo / "src" / "assets" / "languages").mkdir(parents=True, exist_ok=True)
        shutil.copy2(REPO / "src" / "assets" / "languages" / "en.json", repo / "src" / "assets" / "languages" / "en.json")
        shutil.copy2(REPO / "src" / "assets" / "languages" / "ru.json", repo / "src" / "assets" / "languages" / "ru.json")
        for p in UPDATE_DIR.glob("*.py"):
            shutil.copy2(p, repo / "src" / "scripts" / "update" / p.name)
        tsb.run_git(repo, "add", "-A")
        tsb.run_git(repo, "commit", "-m", "chore: full cli files")
        return repo

    def test_cli_ignores_inherited_dir_from_old_layout(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            os_rel = root / "os-release"
            os_rel.write_text("ID=cachyos\n", encoding="utf-8")

            repo = self._make_full_repo(root, version="2.7.0")
            upaths, _ = tsb.install_initial_tree(root, repo, version="2.7.0", system_rev=1)
            cli_bin = upaths.user_bin_dir / "serpantinum"

            for stale in (upaths.base / "src", upaths.versions_dir / "2.6.4-000000000000" / "src"):
                env = self._cli_env(root, upaths, os_rel)
                env["SERPANTINUM_DIR"] = str(stale)
                proc = subprocess.run([str(cli_bin), "update", "status", "--json"], env=env, capture_output=True, text=True)
                self.assertEqual(proc.returncode, 0, proc.stderr)
                self.assertEqual(json.loads(proc.stdout)["current"], "2.7.0")

    def test_update_check_status_apply_and_rollback(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            os_rel = root / "os-release"
            os_rel.write_text("ID=cachyos\n", encoding="utf-8")

            repo = self._make_full_repo(root, version="2.7.0")
            upaths, _ = tsb.install_initial_tree(root, repo, version="2.7.0", system_rev=1)
            cli_bin = upaths.user_bin_dir / "serpantinum"

            serve_same = root / "serve_same"
            with tsb.CountingServer(serve_same) as srv:
                fixture.build_fixture_release(repo, "HEAD", "2.7.0", serve_same, srv.base_url)
                env = self._cli_env(root, upaths, os_rel, update_url=f"{srv.base_url}/latest/manifest.json")
                proc = subprocess.run([str(cli_bin), "update", "check", "--json"], env=env, capture_output=True, text=True)
                self.assertEqual(proc.returncode, 0, proc.stderr)
                parsed = json.loads(proc.stdout)
                self.assertEqual(parsed["current"], "2.7.0")
                self.assertIsNone(parsed["available"])

            serve_none = root / "serve_none"
            serve_none.mkdir()
            with tsb.CountingServer(serve_none) as srv:
                env = self._cli_env(root, upaths, os_rel, update_url=f"{srv.base_url}/latest/manifest.json")
                proc = subprocess.run([str(cli_bin), "update", "check", "--json"], env=env, capture_output=True, text=True)
                self.assertEqual(proc.returncode, 0, proc.stderr)
                self.assertEqual(json.loads(proc.stdout)["state"], "idle")
                proc = subprocess.run([str(cli_bin), "update", "check"], env=env, capture_output=True, text=True)
                self.assertEqual(proc.returncode, 0, proc.stderr)
                self.assertIn("2.7.0", proc.stdout)
                proc = subprocess.run([str(cli_bin), "update", "--yes"], env=env, capture_output=True, text=True)
                self.assertEqual(proc.returncode, 0, proc.stderr)
                self.assertIn("2.7.0", proc.stdout)

            proc_rb = subprocess.run(
                [str(cli_bin), "update", "rollback"],
                env=self._cli_env(root, upaths, os_rel),
                capture_output=True,
                text=True,
            )
            self.assertEqual(proc_rb.returncode, 1)

            (repo / "version.txt").write_text("2.7.1\n", encoding="utf-8")
            (repo / "src" / "a.txt").write_text("updated\n", encoding="utf-8")
            tsb.run_git(repo, "add", "-A")
            tsb.run_git(repo, "commit", "-m", "feat: 2.7.1")

            serve_new = root / "serve_new"
            with tsb.CountingServer(serve_new) as srv:
                fixture.build_fixture_release(repo, "HEAD", "2.7.1", serve_new, srv.base_url)
                env = self._cli_env(root, upaths, os_rel, update_url=f"{srv.base_url}/latest/manifest.json")

                proc_chk = subprocess.run([str(cli_bin), "update", "check", "--json"], env=env, capture_output=True, text=True)
                self.assertEqual(proc_chk.returncode, 10, proc_chk.stderr)
                chk_data = json.loads(proc_chk.stdout)
                self.assertEqual(chk_data["available"], "2.7.1")
                self.assertEqual(chk_data["tier"], "simple")

                proc_upd = subprocess.run([str(cli_bin), "update", "--yes"], env=env, capture_output=True, text=True)
                self.assertEqual(proc_upd.returncode, 0, proc_upd.stderr + proc_upd.stdout)
                self.assertIn("next login", proc_upd.stdout.lower())
                self.assertTrue(upaths.pending_link.is_symlink())

                proc_st = subprocess.run([str(cli_bin), "update", "status", "--json"], env=env, capture_output=True, text=True)
                self.assertEqual(proc_st.returncode, 0, proc_st.stderr)
                st_data = json.loads(proc_st.stdout)
                self.assertEqual(st_data["state"], "ready")
                self.assertEqual(st_data["target"], "2.7.1")

                proc_info = subprocess.run([str(cli_bin), "info", "updates", "--json"], env=env, capture_output=True, text=True)
                self.assertEqual(proc_info.returncode, 0, proc_info.stderr)
                info_data = json.loads(proc_info.stdout)
                self.assertEqual(info_data["local"], "2.7.0")
                self.assertEqual(info_data["remote"], "2.7.1")
                self.assertTrue(info_data["has_update"])

            self.assertEqual(activation.preflight(upaths, qs_probe=False, ski_probe=False), "activate")
            proc_rb2 = subprocess.run(
                [str(cli_bin), "update", "rollback", "--no-restart"],
                env=self._cli_env(root, upaths, os_rel),
                capture_output=True,
                text=True,
            )
            self.assertEqual(proc_rb2.returncode, 0, proc_rb2.stderr)
            self.assertIn("2.7.1", proc_rb2.stdout)
            self.assertIn("2.7.0", proc_rb2.stdout)

    def test_external_legacy_and_localized_help(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            os_rel = root / "os-release"
            os_rel.write_text("ID=cachyos\n", encoding="utf-8")
            repo = self._make_full_repo(root, version="2.7.0")
            upaths, _ = tsb.install_initial_tree(root, repo, version="2.7.0", system_rev=1)
            cli_bin = upaths.user_bin_dir / "serpantinum"

            env_en = self._cli_env(root, upaths, os_rel, lang="en_US.UTF-8")
            p_en = subprocess.run([str(cli_bin), "update", "--help"], env=env_en, capture_output=True, text=True)
            self.assertEqual(p_en.returncode, 0)
            self.assertIn("serpantinum update rollback", p_en.stdout)

            cfg_file = upaths.config_dir / "settings.json"
            cfg_file.parent.mkdir(parents=True, exist_ok=True)
            cfg_file.write_text('{"general": {"language": "ru"}}\n', encoding="utf-8")
            env_ru = self._cli_env(root, upaths, os_rel, lang="ru_RU.UTF-8")
            p_ru = subprocess.run([str(cli_bin), "update", "--help"], env=env_ru, capture_output=True, text=True)
            self.assertEqual(p_ru.returncode, 0)
            self.assertIn("Использование:", p_ru.stdout)

            nix_os = root / "nixos-release"
            nix_os.write_text("ID=nixos\n", encoding="utf-8")
            env_nix = self._cli_env(root, upaths, nix_os, lang="en_US.UTF-8")
            p_nix = subprocess.run([str(cli_bin), "update"], env=env_nix, capture_output=True, text=True)
            self.assertEqual(p_nix.returncode, 2)
            self.assertIn("Nix", p_nix.stdout)

            nix_share = root / "nix" / "share" / "serpantinum"
            shutil.copytree(REPO / "src", nix_share, symlinks=True)
            (nix_share / "version.txt").unlink()
            (nix_share / "version.txt").write_text("2.7.0\n", encoding="utf-8")
            env_store = dict(env_nix, HOME=str(root / "nix-home"), XDG_DATA_HOME=str(root / "nix-home" / "data"))
            engine = ["python3", "-I", str(nix_share / "scripts" / "update" / "engine.py"), "cli"]
            p_store = subprocess.run(engine, env=env_store, capture_output=True, text=True)
            self.assertEqual(p_store.returncode, 2)
            self.assertIn("Nix", p_store.stdout)
            p_status = subprocess.run([*engine, "status"], env=env_store, capture_output=True, text=True)
            self.assertIn("2.7.0", p_status.stdout)
            self.assertNotIn("cli.update.", p_status.stdout)

            (upaths.system_bin_dir / "serpantinum-core").unlink()
            no_sudo_bin = root / "no_sudo_bin"
            no_sudo_bin.mkdir()
            (no_sudo_bin / "sudo").write_text("#!/usr/bin/env bash\nexit 1\n", encoding="utf-8")
            (no_sudo_bin / "sudo").chmod(0o755)
            env_broken = dict(env_en)
            env_broken["PATH"] = f"{no_sudo_bin}:{env_en.get('PATH', '')}"
            p_broken = subprocess.run([str(cli_bin), "update"], env=env_broken, capture_output=True, text=True)
            self.assertEqual(p_broken.returncode, 3)
            self.assertIn("curl -fsSL", p_broken.stdout)

            cfg_file.write_text('{"general": {"language": "en"}}\n', encoding="utf-8")
            pkg_tree = root / "opt-serp"
            shutil.copytree(upaths.current_link.resolve(), pkg_tree, symlinks=True)
            (pkg_tree / "package-managed").write_text("", encoding="utf-8")
            p_pkg_check = subprocess.run(
                ["python3", "-I", str(pkg_tree / "src" / "scripts" / "update" / "engine.py"), "check", "--json"],
                env=env_en,
                capture_output=True,
                text=True,
            )
            self.assertEqual(p_pkg_check.returncode, 0, p_pkg_check.stderr)
            pkg_data = json.loads(p_pkg_check.stdout)
            self.assertEqual(pkg_data["kind"], "package")
            p_pkg_cli = subprocess.run([str(pkg_tree / "bin" / "serpantinum"), "update"], env=env_en, capture_output=True, text=True)
            self.assertEqual(p_pkg_cli.returncode, 2)
            self.assertIn("package manager", p_pkg_cli.stdout.lower())


    def test_update_repairs_broken_command_links(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            os_rel = root / "os-release"
            os_rel.write_text("ID=cachyos\n", encoding="utf-8")
            repo = self._make_full_repo(root, version="2.7.0")
            upaths, _ = tsb.install_initial_tree(root, repo, version="2.7.0", system_rev=1)
            cli_bin = upaths.user_bin_dir / "serpantinum"

            sys_bin = upaths.system_bin_dir
            (sys_bin / "serpantinum-core").unlink()
            (sys_bin / "serpantinum-core").write_text("old binary\n", encoding="utf-8")
            (sys_bin / "serpantinumd").unlink()

            stub_bin = root / "stub_bin"
            stub_bin.mkdir()
            sudo_log = root / "sudo.log"
            sudo = stub_bin / "sudo"
            sudo.write_text(f'#!/usr/bin/env bash\necho "$*" >> "{sudo_log}"\nexec "$@"\n', encoding="utf-8")
            sudo.chmod(0o755)

            serve = root / "serve"
            with tsb.CountingServer(serve) as srv:
                fixture.build_fixture_release(repo, "HEAD", "2.7.0", serve, srv.base_url)
                env = self._cli_env(root, upaths, os_rel, update_url=f"{srv.base_url}/latest/manifest.json")
                env["PATH"] = f"{stub_bin}:{env.get('PATH', '')}"

                chk = subprocess.run([str(cli_bin), "update", "check", "--json"], env=env, capture_output=True, text=True)
                self.assertEqual(chk.returncode, 3, chk.stderr)
                self.assertEqual(json.loads(chk.stdout)["reasons"], ["broken_links"])

                (upaths.status_file).parent.mkdir(parents=True, exist_ok=True)
                upaths.status_file.write_text(json.dumps({"state": "needs_installer", "reasons": ["broken_links"]}), encoding="utf-8")
                proc = subprocess.run([str(cli_bin), "update", "--yes"], env=env, capture_output=True, text=True)
                self.assertEqual(proc.returncode, 0, proc.stderr + proc.stdout)
                self.assertIn("Command links repaired.", proc.stdout)
                self.assertIn("already up to date", proc.stdout)

            self.assertTrue((sys_bin / "serpantinum-core").is_symlink())
            self.assertTrue((sys_bin / "serpantinumd").is_symlink())
            self.assertIn("ln -sfn", sudo_log.read_text(encoding="utf-8"))
            self.assertEqual(json.loads(upaths.status_file.read_text(encoding="utf-8"))["state"], "idle")

    def test_update_reports_failed_link_repair(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            os_rel = root / "os-release"
            os_rel.write_text("ID=cachyos\n", encoding="utf-8")
            repo = self._make_full_repo(root, version="2.7.0")
            upaths, _ = tsb.install_initial_tree(root, repo, version="2.7.0", system_rev=1)
            cli_bin = upaths.user_bin_dir / "serpantinum"
            (upaths.system_bin_dir / "serpantinumd").unlink()

            stub_bin = root / "stub_bin"
            stub_bin.mkdir()
            sudo = stub_bin / "sudo"
            sudo.write_text("#!/usr/bin/env bash\nexit 1\n", encoding="utf-8")
            sudo.chmod(0o755)
            env = self._cli_env(root, upaths, os_rel, update_url="http://127.0.0.1:1/latest/manifest.json")
            env["PATH"] = f"{stub_bin}:{env.get('PATH', '')}"
            proc = subprocess.run([str(cli_bin), "update", "--yes"], env=env, capture_output=True, text=True)
            self.assertEqual(proc.returncode, 3, proc.stderr + proc.stdout)
            self.assertIn("Could not repair the command links.", proc.stderr)
            self.assertFalse((upaths.system_bin_dir / "serpantinumd").exists())

    def test_update_reports_system_steps_that_left_ski_outdated(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            os_rel = root / "os-release"
            os_rel.write_text("ID=cachyos\n", encoding="utf-8")
            repo = self._make_full_repo(root, version="2.7.0")
            upaths, _ = tsb.install_initial_tree(root, repo, version="2.7.0", system_rev=1)
            cli_bin = upaths.user_bin_dir / "serpantinum"
            stamp = upaths.state_dir / "ski-version"
            stamp.parent.mkdir(parents=True, exist_ok=True)
            stamp.write_text("0.7.4\n", encoding="utf-8")

            (repo / "install" / "install.sh").write_text(
                '#!/usr/bin/env bash\n[ -n "$SKI_NEW" ] && echo "$SKI_NEW" > "$XDG_STATE_HOME/serpantinum/ski-version"\nexit 0\n',
                encoding="utf-8",
            )
            (repo / "version.txt").write_text("2.7.1\n", encoding="utf-8")
            tsb.run_git(repo, "add", "-A")
            tsb.run_git(repo, "commit", "-m", "feat: 2.7.1")

            serve = root / "serve"
            with tsb.CountingServer(serve) as srv:
                fixture.build_fixture_release(repo, "HEAD", "2.7.1", serve, srv.base_url, ski_min="0.7.9")
                env = self._cli_env(root, upaths, os_rel, update_url=f"{srv.base_url}/latest/manifest.json")
                ski = root / "guard_bin" / "ski"
                ski.write_text("#!/usr/bin/env bash\n", encoding="utf-8")
                ski.chmod(0o755)

                proc = subprocess.run([str(cli_bin), "update", "--yes"], env=env, capture_output=True, text=True)
                self.assertEqual(proc.returncode, 1, proc.stderr + proc.stdout)
                self.assertIn("still needs system components", proc.stderr)
                self.assertNotIn("is ready", proc.stdout)
                self.assertTrue(upaths.pending_link.is_symlink())

                env["SKI_NEW"] = "0.7.9"
                proc = subprocess.run([str(cli_bin), "update", "--yes"], env=env, capture_output=True, text=True)
                self.assertEqual(proc.returncode, 0, proc.stderr + proc.stdout)
                self.assertIn("Serpantinum 2.7.1 is ready.", proc.stdout)

if __name__ == "__main__":
    unittest.main()
