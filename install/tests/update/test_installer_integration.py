import json
import os
import shutil
import stat
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
UPDATE_DIR = REPO / "src" / "scripts" / "update"
TEST_DIR = Path(__file__).resolve().parent
for extra in (str(UPDATE_DIR), str(TEST_DIR)):
    if extra not in sys.path:
        sys.path.insert(0, extra)

import lock
import test_stage_and_bootstrap as tsb


def make_stub_sudo(bin_dir: Path, fail_v: bool = False) -> Path:
    bin_dir.mkdir(parents=True, exist_ok=True)
    stub = bin_dir / "sudo"
    if fail_v:
        body = (
            "#!/usr/bin/env bash\n"
            'if [ "${1:-}" = "-v" ] || [ "${1:-}" = "-n" ]; then exit 1; fi\n'
            'exec "$@"\n'
        )
    else:
        body = (
            "#!/usr/bin/env bash\n"
            'if [ "${1:-}" = "-v" ] || [ "${1:-}" = "-n" ]; then exit 0; fi\n'
            'exec "$@"\n'
        )
    stub.write_text(body, encoding="utf-8")
    stub.chmod(0o755)
    return stub


def make_installer_repo(root: Path, version: str = "2.7.0", system_rev: int = 1) -> Path:
    repo = tsb.make_fixture_repo(root, version=version, system_rev=system_rev)
    for mod in (
        "daemons.sh",
        "deploy.sh",
        "version.sh",
        "uninstall.sh",
        "os_release.sh",
        "telemetry.sh",
        "core.sh",
        "audio.sh",
        "gamma.sh",
        "ski.sh",
        "deps.sh",
        "state.sh",
        "migrate.sh",
        "config.sh",
        "service.sh",
        "ui.sh",
        "pm.sh",
    ):
        src = REPO / "install" / "modules" / mod
        if src.is_file():
            shutil.copy2(src, repo / "install" / "modules" / mod)
    shutil.copy2(REPO / "install" / "install.sh", repo / "install" / "install.sh")
    (repo / "install" / "modules" / "pm").mkdir(parents=True, exist_ok=True)
    for pm_file in (REPO / "install" / "modules" / "pm").glob("*.sh"):
        shutil.copy2(pm_file, repo / "install" / "modules" / "pm" / pm_file.name)
    (repo / "src" / "scripts" / "i18n.sh").parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(REPO / "src" / "scripts" / "i18n.sh", repo / "src" / "scripts" / "i18n.sh")
    (repo / "src" / "assets" / "languages").mkdir(parents=True, exist_ok=True)
    shutil.copy2(REPO / "src" / "assets" / "languages" / "en.json", repo / "src" / "assets" / "languages" / "en.json")
    for p in UPDATE_DIR.glob("*.py"):
        shutil.copy2(p, repo / "src" / "scripts" / "update" / p.name)
    shutil.copy2(UPDATE_DIR / "migrate_lib.sh", repo / "src" / "scripts" / "update" / "migrate_lib.sh")
    (repo / "install" / "requirements.json").write_text(
        json.dumps({"system_rev": system_rev, "ski": "0.7.4"}) + "\n",
        encoding="utf-8",
    )
    tsb.run_git(repo, "add", "-A")
    tsb.run_git(repo, "commit", "-m", "chore: installer files")
    return repo


def make_fake_libexec(dest: Path) -> None:
    dest.mkdir(parents=True, exist_ok=True)
    for name in ("serpantinum-core", "serpantinum-audio", "serpantinum-gamma"):
        fp = dest / name
        fp.write_text(f"#!/usr/bin/env bash\necho '{name} 0.9.0'\n", encoding="utf-8")
        fp.chmod(0o755)


class TestInstallerIntegration(unittest.TestCase):
    def _base_env(self, root: Path, stub_bin: Path, sys_prefix: Path) -> dict:
        home = root / "home"
        home.mkdir(parents=True, exist_ok=True)
        env = dict(os.environ)
        env["HOME"] = str(home)
        env["XDG_DATA_HOME"] = str(home / ".local" / "share")
        env["XDG_STATE_HOME"] = str(home / ".local" / "state")
        env["XDG_CACHE_HOME"] = str(home / ".cache")
        env["XDG_CONFIG_HOME"] = str(home / ".config")
        runtime = root / "run"
        runtime.mkdir(parents=True, exist_ok=True)
        env["XDG_RUNTIME_DIR"] = str(runtime)
        env.pop("QS_STATE_DIR", None)
        env.pop("QS_CACHE_DIR", None)
        env.pop("QS_CONFIG_DIR", None)
        env.pop("QS_RUN_DIR", None)
        env["SERPANTINUM_SYSTEM_PREFIX"] = str(sys_prefix)
        env["SERPANTINUM_SKIP_DAEMON_RESTART"] = "1"
        env["SERPANTINUM_SKIP_SUDO_KEEPALIVE"] = "1"
        env["PATH"] = f"{stub_bin}:{env.get('PATH', '')}"
        env["GIT_TERMINAL_PROMPT"] = "0"
        env["GIT_ASKPASS"] = "/bin/false"
        return env

    def test_fresh_deploy_second_deploy_flat_migration_and_uninstall(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            stub_bin = root / "stub_bin"
            sys_prefix = root / "usr_local"
            make_stub_sudo(stub_bin)
            env = self._base_env(root, stub_bin, sys_prefix)

            repo = make_installer_repo(root, version="2.7.0", system_rev=1)
            mig_dir = repo / "src" / "scripts" / "update" / "migrations"
            mig_dir.mkdir(parents=True, exist_ok=True)
            (mig_dir / "0001-fresh-skip.sh").write_text(
                "#!/usr/bin/env bash\n# scope: user\nset -euo pipefail\necho ran >> \"$SERPANTINUM_STATE_DIR/ran\"\n",
                encoding="utf-8",
            )
            tsb.run_git(repo, "add", "-A")
            tsb.run_git(repo, "commit", "-m", "feat: add sample migration")

            libexec = root / "staged_libexec"
            make_fake_libexec(libexec)
            env["SERPANTINUM_STAGE_LIBEXEC_DIR"] = str(libexec)

            home = root / "home"
            base = home / ".local" / "share" / "serpantinum"
            (base / "bin").mkdir(parents=True)
            (base / "bin" / "old").write_text("old", encoding="utf-8")
            (base / "src").mkdir(parents=True)
            (base / "src" / "old").write_text("old", encoding="utf-8")
            (base / "tessdata").mkdir(parents=True)
            (base / "tessdata" / "eng.traineddata").write_text("keep", encoding="utf-8")

            (sys_prefix / "bin").mkdir(parents=True)
            (sys_prefix / "bin" / "serpantinum-core").write_text("old-regular-file", encoding="utf-8")
            (sys_prefix / "bin" / "foreign-tool").write_text("keep-me", encoding="utf-8")

            commit1 = tsb.run_git(repo, "rev-parse", "HEAD")
            deploy_script = (
                f'export PROJECT_ROOT="{repo}" SERPANTINUM_DIR="{repo}/src" I18N_DIR="{repo}/src/assets/languages"\n'
                f'source "{repo}/src/scripts/i18n.sh"\n'
                f'source "{repo}/install/modules/daemons.sh"\n'
                f'source "{repo}/install/modules/deploy.sh"\n'
                f'source "{repo}/install/modules/version.sh"\n'
                'remove_settings_desktop_entry() { :; }\n'
                'setup_pam_service() { :; }\n'
                'TARGET_VERSION="2.7.0"\n'
                f'deploy_package "{repo}" "" "{commit1}" "false" "fresh"\n'
                f'write_version_state "2.7.0" "{commit1[:7]}" "" "true" "hyprland" "true" "false" "true" "1"\n'
            )
            subprocess.check_call(["bash", "-euo", "pipefail", "-c", deploy_script], env=env)

            self.assertTrue((base / "current").is_symlink())
            self.assertFalse((base / "bin").exists())
            self.assertFalse((base / "src").exists())
            self.assertTrue((base / "tessdata" / "eng.traineddata").is_file())
            self.assertTrue((base / "current" / "libexec" / "serpantinum-core").is_file())
            self.assertTrue((sys_prefix / "bin" / "serpantinum-core").is_symlink())
            self.assertEqual(
                os.readlink(sys_prefix / "bin" / "serpantinum-core"),
                str(base / "current" / "libexec" / "serpantinum-core"),
            )
            self.assertTrue((home / ".local" / "bin" / "serpantinum").is_symlink())

            state_dir = home / ".local" / "state" / "serpantinum"
            applied = (state_dir / "update" / "migrations.applied").read_text(encoding="utf-8").splitlines()
            self.assertEqual(applied, ["0001-fresh-skip"])
            self.assertFalse((state_dir / "ran").exists())
            act = json.loads((state_dir / "update" / "activation.json").read_text(encoding="utf-8"))
            self.assertEqual(act["origin"], "installer")
            self.assertIn('SERPANTINUM_SYSTEM_REV="1"', (state_dir / "version").read_text(encoding="utf-8"))

            first_cur = os.readlink(base / "current")
            os.symlink(first_cur, base / "pending")
            (repo / "version.txt").write_text("2.7.1\n", encoding="utf-8")
            tsb.run_git(repo, "add", "-A")
            tsb.run_git(repo, "commit", "-m", "chore: bump 2.7.1")
            commit2 = tsb.run_git(repo, "rev-parse", "HEAD")

            deploy_script2 = (
                f'export PROJECT_ROOT="{repo}" SERPANTINUM_DIR="{repo}/src" I18N_DIR="{repo}/src/assets/languages"\n'
                f'source "{repo}/src/scripts/i18n.sh"\n'
                f'source "{repo}/install/modules/daemons.sh"\n'
                f'source "{repo}/install/modules/deploy.sh"\n'
                f'source "{repo}/install/modules/version.sh"\n'
                'remove_settings_desktop_entry() { :; }\n'
                'setup_pam_service() { :; }\n'
                'TARGET_VERSION="2.7.1"\n'
                f'deploy_package "{repo}" "{commit1[:7]}" "{commit2}" "false" "current"\n'
                f'write_version_state "2.7.1" "{commit2[:7]}" "" "true" "hyprland" "true" "false" "true" ""\n'
            )
            subprocess.check_call(["bash", "-euo", "pipefail", "-c", deploy_script2], env=env)
            self.assertNotEqual(os.readlink(base / "current"), first_cur)
            self.assertEqual(os.readlink(base / "previous"), first_cur)
            self.assertFalse((base / "pending").exists())
            self.assertIn('SERPANTINUM_SYSTEM_REV="1"', (state_dir / "version").read_text(encoding="utf-8"))

            uninstall_script = (
                f'export PROJECT_ROOT="{repo}" SERPANTINUM_DIR="{repo}/src" I18N_DIR="{repo}/src/assets/languages"\n'
                f'source "{repo}/src/scripts/i18n.sh"\n'
                f'source "{repo}/install/modules/uninstall.sh"\n'
                'remove_settings_desktop_entry() { :; }\n'
                f'uninstall_remove_files "{repo}"\n'
            )
            subprocess.check_call(["bash", "-euo", "pipefail", "-c", uninstall_script], env=env)
            self.assertFalse(base.exists())
            self.assertFalse((sys_prefix / "bin" / "serpantinum-core").exists())
            self.assertFalse((home / ".local" / "bin" / "serpantinum").exists())
            self.assertTrue((sys_prefix / "bin" / "foreign-tool").is_file())
            self.assertFalse((state_dir / "update").exists())

    def test_flat_migration_when_xdg_data_home_differs(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            stub_bin = root / "stub_bin"
            sys_prefix = root / "usr_local"
            make_stub_sudo(stub_bin)
            env = self._base_env(root, stub_bin, sys_prefix)
            env["XDG_DATA_HOME"] = str(root / "custom_data")

            repo = make_installer_repo(root, version="2.7.0", system_rev=1)
            libexec = root / "libexec"
            make_fake_libexec(libexec)
            env["SERPANTINUM_STAGE_LIBEXEC_DIR"] = str(libexec)

            legacy_dir = root / "home" / ".local" / "share" / "serpantinum"
            (legacy_dir / "bin").mkdir(parents=True)
            (legacy_dir / "src").mkdir(parents=True)

            commit1 = tsb.run_git(repo, "rev-parse", "HEAD")
            script = (
                f'export PROJECT_ROOT="{repo}" SERPANTINUM_DIR="{repo}/src" I18N_DIR="{repo}/src/assets/languages"\n'
                f'source "{repo}/src/scripts/i18n.sh"\n'
                f'source "{repo}/install/modules/daemons.sh"\n'
                f'source "{repo}/install/modules/deploy.sh"\n'
                'remove_settings_desktop_entry() { :; }\n'
                'setup_pam_service() { :; }\n'
                'TARGET_VERSION="2.7.0"\n'
                f'deploy_package "{repo}" "" "{commit1}" "false" "fresh"\n'
            )
            subprocess.check_call(["bash", "-euo", "pipefail", "-c", script], env=env)
            self.assertTrue((root / "custom_data" / "serpantinum" / "current").is_symlink())
            self.assertFalse(legacy_dir.exists())

    def _deploy(self, repo: Path, env: dict, version: str, old_commit: str, state: str) -> None:
        commit = tsb.run_git(repo, "rev-parse", "HEAD")
        script = (
            f'export PROJECT_ROOT="{repo}" SERPANTINUM_DIR="{repo}/src" I18N_DIR="{repo}/src/assets/languages"\n'
            f'source "{repo}/src/scripts/i18n.sh"\n'
            f'source "{repo}/install/modules/daemons.sh"\n'
            f'source "{repo}/install/modules/deploy.sh"\n'
            'remove_settings_desktop_entry() { :; }\n'
            'setup_pam_service() { :; }\n'
            f'TARGET_VERSION="{version}"\n'
            f'deploy_package "{repo}" "{old_commit}" "{commit}" "false" "{state}"\n'
        )
        subprocess.check_call(["bash", "-euo", "pipefail", "-c", script], env=env)

    def _prune(self, repo: Path, env: dict, base: Path) -> None:
        subprocess.check_call(
            ["python3", "-I", str(repo / "src" / "scripts" / "update" / "engine.py"), "prune", "--base", str(base)],
            env=env,
            stdout=subprocess.DEVNULL,
        )

    def _fake_shell(self, tree: Path) -> subprocess.Popen:
        return subprocess.Popen(["bash", "-c", "sleep 60; :", str(tree / "src" / "quickshell" / "Shell.qml")])

    def test_flat_layout_kept_while_running_shell_uses_it(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            stub_bin = root / "stub_bin"
            make_stub_sudo(stub_bin)
            env = self._base_env(root, stub_bin, root / "usr_local")
            repo = make_installer_repo(root, version="2.7.0", system_rev=1)
            libexec = root / "libexec"
            make_fake_libexec(libexec)
            env["SERPANTINUM_STAGE_LIBEXEC_DIR"] = str(libexec)

            base = root / "home" / ".local" / "share" / "serpantinum"
            (base / "bin").mkdir(parents=True)
            (base / "src" / "quickshell").mkdir(parents=True)
            (base / "src" / "quickshell" / "Shell.qml").write_text("old", encoding="utf-8")

            shell = self._fake_shell(base)
            try:
                self._deploy(repo, env, "2.7.0", "", "current")
                self.assertTrue((base / "current").is_symlink())
                self.assertTrue((base / "src" / "quickshell" / "Shell.qml").is_file())
            finally:
                shell.kill()
                shell.wait()

            self._prune(repo, env, base)
            self.assertFalse((base / "bin").exists())
            self.assertFalse((base / "src").exists())

    def test_version_kept_while_running_shell_uses_it(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            stub_bin = root / "stub_bin"
            make_stub_sudo(stub_bin)
            env = self._base_env(root, stub_bin, root / "usr_local")
            repo = make_installer_repo(root, version="2.7.0", system_rev=1)
            libexec = root / "libexec"
            make_fake_libexec(libexec)
            env["SERPANTINUM_STAGE_LIBEXEC_DIR"] = str(libexec)
            base = root / "home" / ".local" / "share" / "serpantinum"

            self._deploy(repo, env, "2.7.0", "", "fresh")
            running = (base / "current").resolve()
            shell = self._fake_shell(running)
            try:
                for version in ("2.7.1", "2.7.2"):
                    (repo / "version.txt").write_text(version + "\n", encoding="utf-8")
                    tsb.run_git(repo, "add", "-A")
                    tsb.run_git(repo, "commit", "-m", f"chore: bump {version}")
                    self._deploy(repo, env, version, "old", "current")
                self.assertNotEqual((base / "previous").resolve(), running)
                self.assertTrue(running.is_dir())
            finally:
                shell.kill()
                shell.wait()

            self._prune(repo, env, base)
            self.assertFalse(running.exists())

    def test_uninstall_from_unmigrated_flat_layout(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            stub_bin = root / "stub_bin"
            sys_prefix = root / "usr_local"
            make_stub_sudo(stub_bin)
            env = self._base_env(root, stub_bin, sys_prefix)
            home = root / "home"
            repo = make_installer_repo(root, version="2.7.0", system_rev=1)

            flat = home / ".local" / "share" / "serpantinum"
            (flat / "bin").mkdir(parents=True)
            (flat / "src").mkdir(parents=True)
            (flat / "tessdata").mkdir(parents=True)
            for name in ("serpantinum", "serpantinumd"):
                (flat / "bin" / name).write_text("#!/usr/bin/env bash\n", encoding="utf-8")
            user_bin = home / ".local" / "bin"
            user_bin.mkdir(parents=True)
            sys_bin = sys_prefix / "bin"
            sys_bin.mkdir(parents=True)
            for name in ("serpantinum", "serpantinumd"):
                (user_bin / name).symlink_to(flat / "bin" / name)
                (sys_bin / name).symlink_to(flat / "bin" / name)
            for name in ("serpantinum-core", "serpantinum-audio", "serpantinum-gamma"):
                (sys_bin / name).write_text("binary\n", encoding="utf-8")
                (sys_bin / name).chmod(0o755)
            (sys_bin / "foreign-tool").write_text("keep\n", encoding="utf-8")
            (user_bin / "foreign-link").symlink_to(sys_bin / "foreign-tool")
            legacy_state = home / ".local" / "state" / "serpantinum"
            legacy_state.mkdir(parents=True)
            env["XDG_STATE_HOME"] = str(root / "custom_state")
            env["XDG_DATA_HOME"] = str(root / "custom_data")

            script = (
                f'export PROJECT_ROOT="{repo}" SERPANTINUM_DIR="{repo}/src" I18N_DIR="{repo}/src/assets/languages"\n'
                f'source "{repo}/src/scripts/i18n.sh"\n'
                f'source "{repo}/install/modules/uninstall.sh"\n'
                'remove_settings_desktop_entry() { :; }\n'
                f'uninstall_remove_files "{repo}"\n'
            )
            subprocess.check_call(["bash", "-euo", "pipefail", "-c", script], env=env, stdout=subprocess.DEVNULL)
            for name in ("serpantinum", "serpantinumd", "serpantinum-core", "serpantinum-audio", "serpantinum-gamma"):
                self.assertFalse((sys_bin / name).exists() or (sys_bin / name).is_symlink(), name)
            for name in ("serpantinum", "serpantinumd"):
                self.assertFalse((user_bin / name).is_symlink(), name)
            self.assertTrue((sys_bin / "foreign-tool").is_file())
            self.assertTrue((user_bin / "foreign-link").is_symlink())
            self.assertFalse(flat.exists())
            self.assertFalse(legacy_state.exists())

    def test_failed_system_links_are_reported(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            stub_bin = root / "stub_bin"
            sys_prefix = root / "usr_local"
            stub_bin.mkdir(parents=True)
            sudo = stub_bin / "sudo"
            sudo.write_text(
                "#!/usr/bin/env bash\n"
                'if [ "${1:-}" = "ln" ]; then exit 1; fi\n'
                'exec "$@"\n',
                encoding="utf-8",
            )
            sudo.chmod(0o755)
            env = self._base_env(root, stub_bin, sys_prefix)
            repo = make_installer_repo(root, version="2.7.0", system_rev=1)
            libexec = root / "libexec"
            make_fake_libexec(libexec)
            env["SERPANTINUM_STAGE_LIBEXEC_DIR"] = str(libexec)
            commit1 = tsb.run_git(repo, "rev-parse", "HEAD")
            script = (
                f'export PROJECT_ROOT="{repo}" SERPANTINUM_DIR="{repo}/src" I18N_DIR="{repo}/src/assets/languages"\n'
                f'source "{repo}/src/scripts/i18n.sh"\n'
                f'source "{repo}/install/modules/daemons.sh"\n'
                f'source "{repo}/install/modules/deploy.sh"\n'
                'remove_settings_desktop_entry() { :; }\n'
                'setup_pam_service() { :; }\n'
                'FAILED_PKGS=()\n'
                'TARGET_VERSION="2.7.0"\n'
                f'deploy_package "{repo}" "" "{commit1}" "false" "fresh"\n'
                'printf "FAILED=%s\\n" "${FAILED_PKGS[*]}"\n'
            )
            proc = subprocess.run(["bash", "-euo", "pipefail", "-c", script], env=env, capture_output=True, text=True)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertIn("FAILED=serpantinum-links", proc.stdout)
            self.assertIn("Could not create the command links in", proc.stdout)
            self.assertTrue((root / "home" / ".local" / "bin" / "serpantinum").is_symlink())

    def test_self_update_mode_step_order_and_sudo_cancel(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            stub_bin = root / "stub_bin"
            sys_prefix = root / "usr_local"
            make_stub_sudo(stub_bin)
            env = self._base_env(root, stub_bin, sys_prefix)

            repo = make_installer_repo(root, version="2.8.0", system_rev=2)
            base = root / "home" / ".local" / "share" / "serpantinum"
            staged = base / "versions" / "2.8.0-111111111111"
            shutil.copytree(repo, staged, symlinks=True)
            make_fake_libexec(staged / "libexec")
            mig_dir = staged / "src" / "scripts" / "update" / "migrations"
            mig_dir.mkdir(parents=True, exist_ok=True)
            (mig_dir / "0001-sys.sh").write_text(
                "#!/usr/bin/env bash\n# scope: system\nset -euo pipefail\necho sys-mig >> \"$SERPANTINUM_STATE_DIR/calls.log\"\n",
                encoding="utf-8",
            )

            state_dir = root / "home" / ".local" / "state" / "serpantinum"
            state_dir.mkdir(parents=True, exist_ok=True)
            (state_dir / "version").write_text(
                'SERPANTINUM_VERSION="2.7.0"\nSELECTED_COMPOSITORS="hyprland"\nOPT_SDDM="true"\nSERPANTINUM_SYSTEM_REV="1"\n',
                encoding="utf-8",
            )

            hook = root / "hook.sh"
            calls_log = state_dir / "calls.log"
            hook.write_text(
                f'install_dependencies() {{ echo "deps:$*" >> "{calls_log}"; }}\n'
                f'ensure_quickshell_version() {{ echo "quickshell" >> "{calls_log}"; }}\n'
                f'ski_installed_version() {{ echo "0.7.0"; }}\n'
                f'install_ski() {{ echo "ski" >> "{calls_log}"; }}\n'
                f'setup_sddm() {{ echo "sddm" >> "{calls_log}"; }}\n'
                f'setup_services() {{ echo "services" >> "{calls_log}"; }}\n'
                f'setup_pam_service() {{ echo "pam" >> "{calls_log}"; }}\n',
                encoding="utf-8",
            )
            env["SERPANTINUM_SELF_UPDATE_TEST_HOOK"] = str(hook)

            proc = subprocess.run(
                ["bash", str(staged / "install" / "install.sh"), "--self-update", "--staged", staged.name],
                env=env,
                capture_output=True,
                text=True,
            )
            self.assertEqual(proc.returncode, 0, proc.stderr + proc.stdout)
            calls = calls_log.read_text(encoding="utf-8").splitlines()
            self.assertEqual(
                calls,
                ["deps:current false hyprland", "quickshell", "ski", "sddm", "services", "pam", "sys-mig"],
            )
            self.assertIn('SERPANTINUM_SYSTEM_REV="2"', (state_dir / "version").read_text(encoding="utf-8"))

            fail_bin = root / "fail_bin"
            make_stub_sudo(fail_bin, fail_v=True)
            env_cancel = dict(env)
            env_cancel["PATH"] = f"{fail_bin}:{os.environ.get('PATH', '')}"
            proc2 = subprocess.run(
                ["bash", str(staged / "install" / "install.sh"), "--self-update", "--staged", staged.name],
                env=env_cancel,
                capture_output=True,
                text=True,
            )
            self.assertEqual(proc2.returncode, 4)

    def test_deploy_local_waits_for_lock(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            stub_bin = root / "stub_bin"
            sys_prefix = root / "usr_local"
            make_stub_sudo(stub_bin)
            env = self._base_env(root, stub_bin, sys_prefix)
            repo = make_installer_repo(root, version="2.7.0", system_rev=1)
            state_dir = root / "home" / ".local" / "state" / "serpantinum"
            lock_path = state_dir / "update" / "lock"
            base = root / "home" / ".local" / "share" / "serpantinum"

            holder = lock.UpdateLock(lock_path, blocking=False).acquire()

            def release_soon():
                time.sleep(0.3)
                holder.release()

            t = threading.Thread(target=release_soon)
            t.start()
            proc = subprocess.run(
                [
                    sys.executable,
                    "-I",
                    str(repo / "src" / "scripts" / "update" / "engine.py"),
                    "deploy-local",
                    "--root",
                    str(repo),
                    "--version",
                    "2.7.0",
                    "--base",
                    str(base),
                    "--state",
                    str(state_dir),
                    "--wait-message",
                    "Waiting for background update",
                    "--activate",
                ],
                env=env,
                capture_output=True,
                text=True,
            )
            t.join()
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertIn("Waiting for background update", proc.stderr)
            self.assertTrue((base / "current").is_symlink())


if __name__ == "__main__":
    unittest.main()
