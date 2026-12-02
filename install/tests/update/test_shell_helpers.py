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
        guard = body[body.index('crash_window="${SERPANTINUM_UPDATE_CRASH_WINDOW:-30}"'):]
        self.assertLess(guard.index("wait $!"), guard.index("rollback --reason start_failed"))
        self.assertIn('[ "$STOP_REQUESTED" = false ] && session_is_alive', guard)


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


if __name__ == "__main__":
    unittest.main()
