import os
import re
import shutil
import socket
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
OPEN_TERMINAL = REPO / "src" / "scripts" / "update" / "open_terminal.sh"
DAEMON = REPO / "bin" / "serpantinumd"
CACHING = REPO / "src" / "scripts" / "caching.sh"
WHATS_NEW = REPO / "src" / "scripts" / "whats_new.sh"


def make_tools_dir(root: Path) -> Path:
    tools = root / "tools"
    tools.mkdir()
    for name in ("bash", "setsid", "env", "cat"):
        found = shutil.which(name)
        if found:
            (tools / name).symlink_to(found)
    return tools


def make_fake_terminal(bin_dir: Path, name: str, log: Path) -> None:
    bin_dir.mkdir(parents=True, exist_ok=True)
    fake = bin_dir / name
    fake.write_text(
        "#!/usr/bin/env bash\n"
        f'{{ printf "%s" "{name}"; for a in "$@"; do printf " [%s]" "$a"; done; printf "\\n"; }} >> "{log}"\n',
        encoding="utf-8",
    )
    fake.chmod(0o755)


def wait_for(path: Path, timeout: float = 5.0) -> str:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if path.is_file() and path.read_text(encoding="utf-8").strip():
            return path.read_text(encoding="utf-8")
        time.sleep(0.05)
    return ""


class TestOpenTerminal(unittest.TestCase):
    def run_script(self, root: Path, fake_bins: list[str], prefix: str, extra_env: dict | None = None) -> tuple[int, str]:
        tools = make_tools_dir(root)
        fakes = root / "fakes"
        log = root / "terminal.log"
        for name in fake_bins:
            make_fake_terminal(fakes, name, log)
        env = {"PATH": f"{fakes}:{tools}", "HOME": str(root)}
        env.update(extra_env or {})
        proc = subprocess.run(
            [str(tools / "bash"), str(OPEN_TERMINAL), prefix, "Press Enter.", "serpantinum", "update"],
            env=env,
            capture_output=True,
            text=True,
            timeout=10,
        )
        return proc.returncode, wait_for(log) if proc.returncode == 0 else ""

    def test_uses_configured_launcher_terminal(self):
        with tempfile.TemporaryDirectory() as tmp:
            rc, out = self.run_script(Path(tmp), ["foot", "kitty"], "foot")
            self.assertEqual(rc, 0)
            self.assertTrue(out.startswith("foot [bash] [-c]"), out)
            self.assertIn("[Press Enter.] [serpantinum] [update]", out)

    def test_missing_configured_terminal_falls_back_to_installed_one(self):
        with tempfile.TemporaryDirectory() as tmp:
            rc, out = self.run_script(Path(tmp), ["alacritty"], "kitty -e")
            self.assertEqual(rc, 0)
            self.assertTrue(out.startswith("alacritty [-e] [bash] [-c]"), out)

    def test_terminal_env_is_preferred_over_detection(self):
        with tempfile.TemporaryDirectory() as tmp:
            rc, out = self.run_script(Path(tmp), ["wezterm", "xterm"], "", {"TERMINAL": "xterm"})
            self.assertEqual(rc, 0)
            self.assertTrue(out.startswith("xterm [-e] [bash]"), out)

    def test_wezterm_and_gnome_syntax(self):
        with tempfile.TemporaryDirectory() as tmp:
            rc, out = self.run_script(Path(tmp), ["wezterm"], "")
            self.assertEqual(rc, 0)
            self.assertTrue(out.startswith("wezterm [start] [--] [bash]"), out)
        with tempfile.TemporaryDirectory() as tmp:
            rc, out = self.run_script(Path(tmp), ["gnome-terminal"], "")
            self.assertEqual(rc, 0)
            self.assertTrue(out.startswith("gnome-terminal [--] [bash]"), out)

    def test_no_terminal_exits_nonzero(self):
        with tempfile.TemporaryDirectory() as tmp:
            rc, _ = self.run_script(Path(tmp), [], "kitty -e")
            self.assertEqual(rc, 127)


class TestCrashGuardSessionCheck(unittest.TestCase):
    def session_is_alive_src(self) -> str:
        body = DAEMON.read_text(encoding="utf-8")
        match = re.search(r"^    session_is_alive\(\) \{\n.*?^    \}\n", body, re.S | re.M)
        self.assertIsNotNone(match)
        return match.group(0)

    def check(self, env: dict) -> int:
        script = self.session_is_alive_src() + "session_is_alive\n"
        return subprocess.run(["bash", "-c", script], env=env).returncode

    def test_session_alive_only_while_wayland_socket_exists(self):
        with tempfile.TemporaryDirectory() as tmp:
            runtime = Path(tmp)
            sock_path = runtime / "wayland-1"
            base_env = {"PATH": os.environ.get("PATH", ""), "XDG_RUNTIME_DIR": str(runtime), "WAYLAND_DISPLAY": "wayland-1"}
            self.assertNotEqual(self.check(base_env), 0)
            srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            srv.bind(str(sock_path))
            try:
                self.assertEqual(self.check(base_env), 0)
                self.assertEqual(self.check({**base_env, "WAYLAND_DISPLAY": str(sock_path)}), 0)
            finally:
                srv.close()
                sock_path.unlink()
            self.assertEqual(self.check({"PATH": os.environ.get("PATH", "")}), 0)

    def test_crash_guard_waits_for_logout_signals_and_checks_session(self):
        body = DAEMON.read_text(encoding="utf-8")
        guard = body[body.index("QS_EXIT=$?"):]
        self.assertLess(guard.index("wait $!"), guard.index("rollback --reason start_failed"))
        self.assertLess(guard.index("! session_is_alive"), guard.index("rollback --reason start_failed"))
        self.assertLess(guard.index("stopped_by_signal"), guard.index("rollback --reason start_failed"))

    def test_clean_stop_marker_only_for_counted_unconfirmed_early_stops(self):
        body = DAEMON.read_text(encoding="utf-8")
        src = "".join(
            re.search(rf"^    {name}\(\) \{{\n.*?^    \}}\n", body, re.S | re.M).group(0)
            for name in ("within_crash_window", "mark_clean_stop")
        )
        cases = (
            ("true", "0", True, True),
            ("true", "", True, True),
            ("true", "31", True, False),
            ("false", "0", True, False),
            ("true", "0", False, False),
        )
        for counted, age, has_activation, expected in cases:
            with self.subTest(counted=counted, age=age, has_activation=has_activation):
                with tempfile.TemporaryDirectory() as tmp:
                    if has_activation:
                        (Path(tmp) / "activation.json").write_text("{}", encoding="utf-8")
                    began = f"$(( $(date +%s) - {age} ))" if age else ""
                    script = (
                        f'{src}START_COUNTED={counted}\nCRASH_WINDOW=30\nUPDATE_STATE_DIR="$1"\n'
                        f'QS_START_TIME={began}\nmark_clean_stop\n'
                    )
                    subprocess.run(["bash", "-c", script, "_", tmp], check=True)
                    self.assertEqual((Path(tmp) / "clean_stop").exists(), expected)


class TestDaemonSingleInstance(unittest.TestCase):
    def helpers_src(self) -> str:
        body = DAEMON.read_text(encoding="utf-8")
        parts = []
        for name in ("is_alive", "is_daemon", "lock_holder"):
            match = re.search(rf"^{name}\(\) \{{\n.*?^\}}\n", body, re.S | re.M)
            self.assertIsNotNone(match, name)
            parts.append(match.group(0))
        return "".join(parts)

    def run_helpers(self, script: str, lock: Path) -> str:
        proc = subprocess.run(
            ["bash", "-c", self.helpers_src() + script, "_", str(lock)],
            capture_output=True,
            text=True,
            timeout=10,
        )
        self.assertEqual(proc.returncode, 0, proc.stderr)
        return proc.stdout.strip()

    def test_lock_holder_finds_the_daemon_holding_the_lock(self):
        with tempfile.TemporaryDirectory() as tmp:
            lock = Path(tmp) / "serpantinumd.lock"
            fake_daemon = Path(tmp) / "serpantinumd"
            fake_daemon.write_text('exec 9>"$1"\nflock -n 9 || exit 1\nwhile :; do sleep 0.1 9>&-; done\n', encoding="utf-8")
            holder = subprocess.Popen(["bash", str(fake_daemon), str(lock)])
            opener = None
            try:
                deadline = time.monotonic() + 5
                while time.monotonic() < deadline and self.run_helpers('lock_holder "$1"', lock) != str(holder.pid):
                    time.sleep(0.05)
                opener = subprocess.Popen(["bash", "-c", 'exec 9>"$1"; exec sleep 30', "_", str(lock)])
                time.sleep(0.2)
                self.assertEqual(self.run_helpers('lock_holder "$1"', lock), str(holder.pid))
                self.assertEqual(self.run_helpers(f"is_daemon {holder.pid} && echo yes || echo no", lock), "yes")
                self.assertEqual(self.run_helpers(f"is_daemon {opener.pid} && echo yes || echo no", lock), "no")
            finally:
                holder.kill()
                holder.wait()
                if opener is not None:
                    opener.kill()
                    opener.wait()
            self.assertEqual(self.run_helpers('lock_holder "$1"', lock), "")

    def test_lock_file_is_never_deleted_while_a_daemon_may_hold_it(self):
        for script in (DAEMON, REPO / "bin" / "serpantinum"):
            self.assertNotRegex(script.read_text(encoding="utf-8"), r'rm -f "[^"]*(serpantinumd\.lock|DAEMON_LOCK_FILE)', script.name)


class TestFirstLaunchOnUsedInstalls(unittest.TestCase):
    def run_helper(self, home: Path, action: str) -> str:
        env = {"PATH": os.environ.get("PATH", ""), "HOME": str(home), "XDG_RUNTIME_DIR": str(home / "run")}
        script = REPO / "src" / "scripts" / "first_launch.sh"
        return subprocess.run(["bash", str(script), action], env=env, capture_output=True, text=True).stdout.strip()

    def first_start(self, existing: tuple) -> tuple[Path, Path, str]:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        home = Path(tmp.name)
        state = home / ".local" / "state" / "serpantinum"
        state.mkdir(parents=True)
        for name in existing:
            (state / name).touch()
        self.run_helper(home, "--skip-if-already-used")
        self.assertTrue((state / "first-launch-checked").exists())
        return home, state, self.run_helper(home, "--check").split("|")[0]

    def test_used_install_without_the_done_marker_is_skipped(self):
        for marker in ("niri-overview-migrated", "easyeffects-migrated", "cliphist-migrated"):
            with self.subTest(marker=marker):
                self.assertEqual(self.first_start((marker,))[2], "SKIP")

    def test_fresh_install_still_gets_the_first_launch(self):
        self.assertEqual(self.first_start(())[2], "FIRST")
        self.assertEqual(self.first_start(("cliphist-migrated", "first-launch-checked"))[2], "FIRST")

    def test_first_launch_can_still_be_replayed_after_the_check(self):
        home, state, result = self.first_start(("cliphist-migrated",))
        self.assertEqual(result, "SKIP")
        self.run_helper(home, "--reset")
        self.run_helper(home, "--skip-if-already-used")
        self.assertEqual(self.run_helper(home, "--check").split("|")[0], "FIRST")

    def test_installer_marks_the_check_done_when_it_requests_a_first_launch(self):
        for name in ("install.sh", "modules/step_runner.sh"):
            body = (REPO / "install" / name).read_text(encoding="utf-8")
            block = body[body.index("/first_launch.done"):]
            self.assertIn("serpantinum/first-launch-checked", block[: block.index("fi\n")], name)


class TestWhatsNewCheck(unittest.TestCase):
    def check(self, installed: str, release: str, seen: str | None) -> str:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            scripts = root / "src" / "scripts"
            scripts.mkdir(parents=True)
            shutil.copy2(WHATS_NEW, scripts / "whats_new.sh")
            (root / "version.txt").write_text(installed + "\n", encoding="utf-8")
            state = root / "state"
            state.mkdir()
            if seen is not None:
                (state / "whats_new.seen").write_text(seen + "\n", encoding="utf-8")
            env = dict(os.environ)
            env["QS_STATE_DIR"] = str(state)
            proc = subprocess.run(
                ["bash", str(scripts / "whats_new.sh"), "--check", release],
                env=env,
                capture_output=True,
                text=True,
            )
            self.assertEqual(proc.returncode, 0, proc.stderr)
            return proc.stdout.strip().split("|")[0]

    def test_shows_once_after_update(self):
        self.assertEqual(self.check("2.8.0", "2.8.0", None), "SHOW")
        self.assertEqual(self.check("2.8.0", "2.8.0", "2.7.0"), "SHOW")
        self.assertEqual(self.check("2.8.0", "2.8.0", "2.8.0"), "SKIP")

    def test_skips_after_rollback_to_older_release(self):
        self.assertEqual(self.check("2.8.0", "2.8.0", "2.9.0"), "SKIP")
        self.assertEqual(self.check("2.8.0", "2.8.0", "2.8.10"), "SKIP")


class TestVersionStateSync(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.base = self.home / ".local" / "share" / "serpantinum"
        self.state = self.home / ".local" / "state" / "serpantinum" / "version"
        for ver in ("2.8.3", "2.8.0"):
            self.make_tree(self.base / "versions" / ver, ver)
        self.switch("2.8.3")

    def make_tree(self, tree: Path, ver: str) -> None:
        (tree / "src" / "quickshell" / "quickactions").mkdir(parents=True)
        (tree / "src" / "scripts").mkdir()
        shutil.copy(CACHING, tree / "src" / "scripts" / "caching.sh")
        (tree / "src" / "version.txt").write_text(f"{ver}\n", encoding="utf-8")

    def switch(self, ver: str) -> None:
        current = self.base / "current"
        current.unlink(missing_ok=True)
        current.symlink_to(f"versions/{ver}")

    def source(self, tree: Path) -> str:
        subprocess.run(
            ["bash", "-euc", 'source "$1/src/scripts/caching.sh"', "_", str(tree)],
            env={"PATH": os.environ["PATH"], "HOME": str(self.home), "XDG_RUNTIME_DIR": str(self.home)},
            check=True,
            capture_output=True,
            timeout=10,
        )
        return self.state.read_text(encoding="utf-8") if self.state.is_file() else ""

    def test_inactive_tree_leaves_the_saved_version_alone(self):
        self.source(self.base / "versions" / "2.8.0")
        self.assertFalse(self.state.exists())
        before = self.source(self.base / "current")
        self.assertEqual(before, 'SERPANTINUM_VERSION="2.8.3"\n')
        self.assertEqual(self.source(self.base / "versions" / "2.8.0"), before)

    def test_switching_current_updates_the_saved_version(self):
        self.source(self.base / "versions" / "2.8.3")
        self.switch("2.8.0")
        self.assertEqual(
            self.source(self.base / "versions" / "2.8.0"),
            'SERPANTINUM_VERSION="2.8.0"\nPREVIOUS_VERSION="2.8.3"\n',
        )

    def test_tree_outside_the_managed_versions_still_syncs(self):
        self.source(self.base / "current")
        package = self.home / "package"
        self.make_tree(package, "2.9.0")
        self.assertIn('SERPANTINUM_VERSION="2.9.0"', self.source(package))


if __name__ == "__main__":
    unittest.main()
