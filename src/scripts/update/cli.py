import argparse
import json
import os
import subprocess
import sys
import threading
import time
from pathlib import Path

from activation import apply_update, is_pending_activatable, rollback
from kind import REQUIRED_SYSTEM_LINKS, REQUIRED_USER_LINKS, check_layout_links, detect_kind, resolve_running_tree
from lock import EXIT_LOCK_BUSY
from manifest import ManifestError, SUPPORTED_FORMAT, parse_manifest_json, validate_bootstrap_manifest, validate_manifest
from net import NetworkError, fetch_bytes, manifest_url
from paths import UpdatePaths, read_auto_update_setting
from stage import (
    bootstrap_and_stage,
    classify_manifest,
    read_current_version_and_manifest,
)
from status import UpdateLogger, read_status, write_status
from store import ObjectStore
from tree import read_link_target, read_tree_manifest, verify_tree
from versions import is_newer, is_valid_version


CURL_INSTALL_CMD = "curl -fsSL https://raw.githubusercontent.com/ilyamiro/serpantinum/master/install/get.sh | bash"


class Translator:
    def __init__(self, paths: UpdatePaths):
        self.paths = paths
        self.lang_dir = self._find_lang_dir(paths)
        self.lang = self._detect_lang(paths)
        self._en = self._load("en")
        self._cur = self._load(self.lang) if self.lang != "en" else self._en

    @staticmethod
    def _find_lang_dir(paths: UpdatePaths) -> Path:
        env_dir = os.environ.get("I18N_DIR", "").strip()
        if env_dir and Path(env_dir).is_dir():
            return Path(env_dir)
        for base in (paths.current_link if paths.current_link.is_symlink() else None, paths.tree_root):
            if base is None:
                continue
            cand = base / "src" / "assets" / "languages"
            if cand.is_dir():
                return cand
        return Path(__file__).resolve().parents[2] / "assets" / "languages"

    def _detect_lang(self, paths: UpdatePaths) -> str:
        try:
            cfg = json.loads(paths.settings_file.read_text(encoding="utf-8"))
            lang = (cfg.get("general") or {}).get("language")
            if isinstance(lang, str) and lang.strip():
                if (self.lang_dir / f"{lang.strip()}.json").is_file():
                    return lang.strip()
        except (OSError, ValueError, TypeError):
            pass

        locale = os.environ.get("LC_ALL") or os.environ.get("LC_MESSAGES") or os.environ.get("LANG") or ""
        low = locale.lower()
        code = low.split(".")[0].split("@")[0].split("_")[0]
        if code == "uk":
            code = "ua"
        if low.startswith(("zh_tw", "zh_hk", "zh_mo")):
            code = "zh_tw"
        if code and (self.lang_dir / f"{code}.json").is_file():
            return code
        return "en"

    def _load(self, lang: str) -> dict:
        try:
            return json.loads((self.lang_dir / f"{lang}.json").read_text(encoding="utf-8"))
        except (OSError, ValueError):
            return {}

    @staticmethod
    def _lookup(tree_obj: dict, key: str) -> str | None:
        cur = tree_obj
        for part in key.split("."):
            if not isinstance(cur, dict) or part not in cur:
                return None
            cur = cur[part]
        return cur if isinstance(cur, str) else None

    def t(self, key: str, **kwargs) -> str:
        val = self._lookup(self._cur, key) or self._lookup(self._en, key) or key
        for k, v in kwargs.items():
            val = val.replace("{" + k + "}", str(v))
        return val


def _daemon_pid_files() -> list[Path]:
    override = os.environ.get("SERPANTINUM_DAEMON_PID_FILE", "").strip()
    if override:
        return [Path(override)]
    run_dir = Path(os.environ.get("XDG_RUNTIME_DIR", "").strip() or "/tmp")
    if not run_dir.is_dir():
        run_dir = Path("/tmp")
    return [run_dir / "serpantinumd.pid", Path("/tmp/serpantinumd.pid")]


def _is_daemon_running() -> bool:
    for pid_file in _daemon_pid_files():
        try:
            pid = int(pid_file.read_text(encoding="utf-8").strip())
            os.kill(pid, 0)
            stat_txt = Path(f"/proc/{pid}/stat").read_text(encoding="utf-8")
            if ") Z" not in stat_txt:
                return True
        except (OSError, ValueError):
            continue
    return False


def _prompt_restart(paths: UpdatePaths, tr: Translator, yes: bool, no_restart: bool, logger: UpdateLogger) -> int:
    if no_restart or not _is_daemon_running():
        print(tr.t("cli.update.next_login"))
        return 0
    if not yes:
        if not sys.stdin.isatty():
            print(tr.t("cli.update.next_login"))
            return 0
        try:
            answer = input(f"{tr.t('cli.update.restart_prompt')} ").strip().lower()
        except (EOFError, KeyboardInterrupt):
            print()
            print(tr.t("cli.update.next_login"))
            return 0
        if answer not in ("", "y", "yes", "д", "да"):
            print(tr.t("cli.update.next_login"))
            return 0
    rc = apply_update(paths, logger=logger)
    if rc == 0:
        print(tr.t("cli.update.restarting"))
    return rc


def _render_progress_bar(done: int, total: int, bdone: int, btotal: int) -> str:
    ratio = (bdone / btotal) if btotal > 0 else ((done / total) if total > 0 else 0.0)
    ratio = max(0.0, min(1.0, ratio))
    width = 24
    filled = int(ratio * width)
    bar = "#" * filled + "-" * (width - filled)
    pct = int(ratio * 100)
    return f"\r[{bar}] {pct:3d}% ({done}/{total})"


def _stage_with_progress(paths: UpdatePaths, manifest_raw: bytes, logger: UpdateLogger) -> int:
    is_tty = sys.stderr.isatty()
    stop_evt = threading.Event()

    def poller():
        last_line = ""
        while not stop_evt.wait(0.15):
            st = read_status(paths.status_file)
            prog = st.get("progress")
            if st.get("state") == "downloading" and isinstance(prog, dict):
                line = _render_progress_bar(
                    int(prog.get("files_done", 0)),
                    int(prog.get("files_total", 0)),
                    int(prog.get("bytes_done", 0)),
                    int(prog.get("bytes_total", 0)),
                )
                if line != last_line:
                    sys.stderr.write(line)
                    sys.stderr.flush()
                    last_line = line

    t = None
    if is_tty:
        t = threading.Thread(target=poller, daemon=True)
        t.start()
    try:
        return bootstrap_and_stage(paths, manifest_raw, origin="cli", logger=logger)
    finally:
        if t is not None:
            stop_evt.set()
            t.join(timeout=1.0)
            sys.stderr.write("\r" + (" " * 50) + "\r")
            sys.stderr.flush()


def _print_help(tr: Translator) -> None:
    print(tr.t("cli.update.help_usage"))
    print("")
    print(tr.t("cli.update.help_desc"))
    print("")
    print(f"  serpantinum update [--yes] [--no-restart]    {tr.t('cli.update.help_cmd_update')}")
    print(f"  serpantinum update check [--json]            {tr.t('cli.update.help_cmd_check')}")
    print(f"  serpantinum update status [--json]           {tr.t('cli.update.help_cmd_status')}")
    print(f"  serpantinum update rollback [--yes]          {tr.t('cli.update.help_cmd_rollback')}")


def _current_tree_valid(paths: UpdatePaths) -> bool:
    if not paths.current_link.is_symlink():
        return False
    try:
        if not os.readlink(paths.current_link).startswith("versions/"):
            return False
        resolved = paths.current_link.resolve()
    except OSError:
        return False
    return resolved.is_dir() and resolved.parent == paths.versions_dir.resolve()


def _repair_links(paths: UpdatePaths, tr: Translator) -> bool:
    if not _current_tree_valid(paths):
        return False
    print(tr.t("cli.update.repairing_links"))
    current_norm = os.path.normpath(str(paths.current_link))
    for link_dir, entries, use_sudo in (
        (paths.user_bin_dir, REQUIRED_USER_LINKS, False),
        (paths.system_bin_dir, REQUIRED_SYSTEM_LINKS, True),
    ):
        for name, rel_target in entries:
            link = link_dir / name
            target = os.path.normpath(os.path.join(current_norm, rel_target))
            try:
                if link.is_symlink() and os.path.normpath(os.path.join(str(link_dir), os.readlink(link))) == target:
                    continue
            except OSError:
                pass
            if use_sudo:
                proc = subprocess.run(["sudo", "mkdir", "-p", str(link_dir)])
                if proc.returncode == 0:
                    proc = subprocess.run(["sudo", "ln", "-sfn", target, str(link)])
                if proc.returncode != 0:
                    return False
            else:
                try:
                    link_dir.mkdir(parents=True, exist_ok=True)
                    tmp = link_dir / f".{name}.serpantinum-tmp"
                    if tmp.is_symlink() or tmp.exists():
                        tmp.unlink()
                    os.symlink(target, tmp)
                    os.replace(tmp, link)
                except OSError:
                    return False
    if not check_layout_links(paths)[0]:
        return False
    if read_status(paths.status_file).get("state") == "needs_installer":
        current_ver, _ = read_current_version_and_manifest(paths)
        write_status(paths.status_file, {"state": "idle", "kind": "script", "current": current_ver})
    print(tr.t("cli.update.links_repaired"))
    return True


def _check_kind_gate(
    paths: UpdatePaths,
    tr: Translator,
    kind_name: str,
    emit_text: bool = True,
    repair: bool = False,
) -> int | None:
    if kind_name == "nix":
        if emit_text:
            print(tr.t("cli.update.external_nix"))
        return 2
    if kind_name == "package":
        if emit_text:
            print(tr.t("cli.update.external_package"))
        return 2
    if kind_name == "dev":
        if emit_text:
            print(tr.t("cli.update.external_dev"))
        return 2
    if kind_name == "legacy":
        if emit_text:
            print(tr.t("cli.update.needs_installer", cmd=CURL_INSTALL_CMD))
        return 3
    links_ok, _ = check_layout_links(paths)
    if not links_ok:
        if repair and _repair_links(paths, tr):
            return None
        if emit_text:
            if repair and _current_tree_valid(paths):
                print(tr.t("cli.update.repair_failed"), file=sys.stderr)
            print(tr.t("cli.update.needs_installer", cmd=CURL_INSTALL_CMD))
        return 3
    return None


def _cmd_check(paths: UpdatePaths, tr: Translator, as_json: bool) -> int:
    current_ver, current_manifest = read_current_version_and_manifest(paths)
    running_tree = resolve_running_tree(paths)
    kind_name = detect_kind(running_tree, base=paths.base)
    auto_update = read_auto_update_setting(paths)

    if kind_name in ("nix", "package", "dev"):
        payload = {
            "kind": kind_name,
            "current": current_ver,
            "available": None,
            "tier": None,
            "reasons": [],
            "state": "dev" if kind_name == "dev" else "external",
            "auto": auto_update,
        }
        if as_json:
            print(json.dumps(payload, indent=2, sort_keys=True))
        else:
            _check_kind_gate(paths, tr, kind_name, emit_text=True)
        return 2

    if kind_name == "legacy" or not check_layout_links(paths)[0]:
        links_only = kind_name != "legacy" and _current_tree_valid(paths)
        payload = {
            "kind": kind_name,
            "current": current_ver,
            "available": None,
            "tier": None,
            "reasons": ["broken_links"] if links_only else ["needs_installer"],
            "state": "needs_installer",
            "auto": auto_update,
        }
        if as_json:
            print(json.dumps(payload, indent=2, sort_keys=True))
        else:
            print(tr.t("cli.update.needs_installer", cmd=CURL_INSTALL_CMD))
        return 3

    try:
        raw = fetch_bytes(
            manifest_url(),
            engine_version=current_ver or "0.0.0",
            cache_path=paths.manifest_cache_file,
            meta_path=paths.manifest_cache_meta_file,
        )
        parsed = parse_manifest_json(raw)
        validate_bootstrap_manifest(parsed)
    except (NetworkError, ManifestError) as exc:
        if isinstance(exc, NetworkError) and exc.is_not_found:
            payload = {
                "kind": kind_name,
                "current": current_ver,
                "available": None,
                "tier": None,
                "reasons": [],
                "state": "idle",
                "auto": auto_update,
            }
            if as_json:
                print(json.dumps(payload, indent=2, sort_keys=True))
            else:
                print(tr.t("cli.update.up_to_date", version=current_ver or "?"))
            return 0
        if as_json:
            print(json.dumps({"error": str(exc), "kind": kind_name, "current": current_ver}, indent=2, sort_keys=True))
        else:
            print(tr.t("cli.update.check_failed", error=str(exc)), file=sys.stderr)
        return 1

    target_ver = parsed["version"]
    if parsed["format"] > SUPPORTED_FORMAT:
        has_upd = not (current_ver and is_valid_version(current_ver) and not is_newer(target_ver, current_ver))
        payload = {
            "kind": kind_name,
            "current": current_ver,
            "available": target_ver if has_upd else None,
            "tier": None,
            "reasons": [],
            "state": "available" if has_upd else "idle",
            "auto": auto_update,
        }
        if as_json:
            print(json.dumps(payload, indent=2, sort_keys=True))
        elif has_upd:
            print(tr.t("cli.update.available_simple", current=current_ver or "?", version=target_ver))
        else:
            print(tr.t("cli.update.up_to_date", version=current_ver or "?"))
        return 10 if has_upd else 0

    try:
        manifest_data = validate_manifest(parsed)
    except ManifestError as exc:
        if as_json:
            print(json.dumps({"error": str(exc), "kind": kind_name, "current": current_ver}, indent=2, sort_keys=True))
        else:
            print(tr.t("cli.update.check_failed", error=str(exc)), file=sys.stderr)
        return 1

    cls = classify_manifest(
        paths,
        manifest_data,
        kind_name=kind_name,
        current_version=current_ver,
        current_manifest=current_manifest,
        ignore_blocked=True,
    )
    has_upd = bool(cls.get("update_available"))
    tier = cls.get("tier")
    reasons = cls.get("reasons", [])
    payload = {
        "kind": kind_name,
        "current": current_ver,
        "available": target_ver if has_upd else None,
        "tier": tier,
        "reasons": reasons,
        "state": cls["state"],
        "auto": auto_update,
    }
    if as_json:
        print(json.dumps(payload, indent=2, sort_keys=True))
    else:
        if not has_upd:
            print(tr.t("cli.update.up_to_date", version=current_ver or "?"))
        elif tier == "system":
            print(tr.t("cli.update.available_system", current=current_ver or "?", version=target_ver, reasons=", ".join(reasons)))
        else:
            print(tr.t("cli.update.available_simple", current=current_ver or "?", version=target_ver))
    return 10 if has_upd else 0


def _cmd_status(paths: UpdatePaths, tr: Translator, as_json: bool, verify: bool) -> int:
    running_tree = resolve_running_tree(paths)
    kind_name = detect_kind(running_tree, base=paths.base)
    st = read_status(paths.status_file)
    current_ver, _ = read_current_version_and_manifest(paths)
    pending_ver = None
    if paths.pending_link.is_symlink():
        pm = read_tree_manifest(paths.pending_link)
        if isinstance(pm, dict) and isinstance(pm.get("version"), str):
            pending_ver = pm["version"]

    st["kind"] = kind_name
    if current_ver is not None:
        st["current"] = current_ver
    st["auto_update"] = read_auto_update_setting(paths)
    st["pending"] = pending_ver
    st["current_id"] = (read_link_target(paths.current_link) or "").removeprefix("versions/") or None
    st["previous_id"] = (read_link_target(paths.previous_link) or "").removeprefix("versions/") or None
    st["pending_id"] = (read_link_target(paths.pending_link) or "").removeprefix("versions/") or None
    st["log_path"] = str(paths.log_file)

    if kind_name == "script":
        links_ok, link_issues = check_layout_links(paths)
        st["links_ok"] = links_ok
        if not links_ok:
            st["link_issues"] = link_issues
            st["state"] = "needs_installer"
    elif kind_name == "legacy":
        st["state"] = "needs_installer"
    elif kind_name in ("nix", "package"):
        if st.get("state") == "idle":
            st["state"] = "external"
    elif kind_name == "dev":
        st["state"] = "dev"

    verify_ok = True
    if verify:
        store = ObjectStore(paths.objects_dir, paths.objects_tmp_dir)
        verified: dict[str, bool] = {}
        for label, link in (
            ("current", paths.current_link),
            ("previous", paths.previous_link),
            ("pending", paths.pending_link),
        ):
            if link.is_symlink():
                tree_dir = link.resolve()
                m = read_tree_manifest(tree_dir)
                ok = bool(m and verify_tree(tree_dir, store, m, allow_copy=True))
                verified[label] = ok
                if not ok:
                    verify_ok = False
        st["verified"] = verified

    if as_json:
        print(json.dumps(st, indent=2, sort_keys=True))
    else:
        print(tr.t("cli.update.status_state", state=st["state"]))
        print(tr.t("cli.update.status_kind", kind=st["kind"]))
        print(tr.t("cli.update.status_current", version=st["current"] or "?"))
        if st.get("target"):
            print(tr.t("cli.update.status_target", version=st["target"]))
        if st.get("tier"):
            print(tr.t("cli.update.status_tier", tier=st["tier"]))
        if st.get("error_code"):
            print(tr.t("cli.update.status_error", code=st["error_code"], message=st.get("error_message") or ""))
        print(tr.t("cli.update.status_log", path=st["log_path"]))
    return 0 if verify_ok else 1


def _cmd_rollback(paths: UpdatePaths, tr: Translator, yes: bool, no_restart: bool) -> int:
    running_tree = resolve_running_tree(paths)
    kind_name = detect_kind(running_tree, base=paths.base)
    gate = _check_kind_gate(paths, tr, kind_name, emit_text=True)
    if gate is not None:
        return gate

    logger = UpdateLogger(paths.log_file, paths.log_rotated_file)
    rc = rollback(paths, reason="manual", logger=logger)
    if rc != 0:
        print(tr.t("cli.update.no_previous"), file=sys.stderr)
        return 1
    st = read_status(paths.status_file)
    print(tr.t("cli.update.rolled_back", old=st.get("rolled_back_from") or "?", new=st.get("rolled_back_to") or "?"))
    return _prompt_restart(paths, tr, yes=yes, no_restart=no_restart, logger=logger)


def _cmd_update(paths: UpdatePaths, tr: Translator, yes: bool, no_restart: bool) -> int:
    logger = UpdateLogger(paths.log_file, paths.log_rotated_file)
    current_ver, current_manifest = read_current_version_and_manifest(paths)
    running_tree = resolve_running_tree(paths)
    kind_name = detect_kind(running_tree, base=paths.base)

    gate = _check_kind_gate(paths, tr, kind_name, emit_text=True, repair=True)
    if gate is not None:
        return gate

    print(tr.t("cli.update.checking"))
    try:
        manifest_raw = fetch_bytes(
            manifest_url(),
            engine_version=current_ver or "0.0.0",
            cache_path=paths.manifest_cache_file,
            meta_path=paths.manifest_cache_meta_file,
        )
        parsed = parse_manifest_json(manifest_raw)
        validate_bootstrap_manifest(parsed)
    except (NetworkError, ManifestError) as exc:
        if isinstance(exc, NetworkError) and exc.is_not_found:
            print(tr.t("cli.update.up_to_date", version=current_ver or "?"))
            return 0
        print(tr.t("cli.update.check_failed", error=str(exc)), file=sys.stderr)
        return 1

    target_ver = parsed["version"]
    if current_ver and is_valid_version(current_ver) and not is_newer(target_ver, current_ver):
        print(tr.t("cli.update.up_to_date", version=current_ver))
        return 0

    need_stage = True
    if paths.pending_link.is_symlink():
        pm = read_tree_manifest(paths.pending_link)
        if isinstance(pm, dict) and pm.get("version") == target_ver and pm.get("commit") == parsed.get("commit"):
            store = ObjectStore(paths.objects_dir, paths.objects_tmp_dir)
            if verify_tree(paths.pending_link.resolve(), store, pm, allow_copy=True):
                need_stage = False

    if need_stage:
        print(tr.t("cli.update.downloading", version=target_ver))
        rc = _stage_with_progress(paths, manifest_raw, logger=logger)
        if rc == EXIT_LOCK_BUSY:
            print(tr.t("cli.update.busy"), file=sys.stderr)
            return 1
        if rc != 0:
            st = read_status(paths.status_file)
            print(
                tr.t("cli.update.stage_failed", error=st.get("error_message") or st.get("error_code") or "unknown"),
                file=sys.stderr,
            )
            return 1

    if not paths.pending_link.is_symlink():
        print(tr.t("cli.update.stage_failed", error="pending tree missing"), file=sys.stderr)
        return 1

    pending_dir = paths.pending_link.resolve()
    pending_id = pending_dir.name
    st = read_status(paths.status_file)

    if st.get("tier") == "system" or not is_pending_activatable(paths, pending_dir):
        print(tr.t("cli.update.running_system_steps", version=target_ver))
        installer = pending_dir / "install" / "install.sh"
        if not installer.is_file():
            print(tr.t("cli.update.system_failed", error="install.sh missing in staged release"), file=sys.stderr)
            return 1
        proc = subprocess.run(
            ["bash", str(installer), "--self-update", "--staged", pending_id],
        )
        if proc.returncode == 4:
            print(tr.t("cli.update.cancelled"), file=sys.stderr)
            return 4
        if proc.returncode != 0:
            print(tr.t("cli.update.system_failed", error=f"exit {proc.returncode}"), file=sys.stderr)
            return 1
        if not is_pending_activatable(paths, pending_dir):
            print(tr.t("cli.update.requirements_missing", version=target_ver), file=sys.stderr)
            return 1

    print(tr.t("cli.update.ready", version=target_ver))
    return _prompt_restart(paths, tr, yes=yes, no_restart=no_restart, logger=logger)


def run_cli(paths: UpdatePaths, argv: list[str]) -> int:
    tr = Translator(paths)

    if any(arg in ("-h", "--help") for arg in argv):
        _print_help(tr)
        return 0

    subcmd = None
    rest = list(argv)
    if rest and not rest[0].startswith("-"):
        subcmd = rest.pop(0)

    if subcmd == "check":
        p = argparse.ArgumentParser(add_help=False)
        p.add_argument("--json", action="store_true")
        ns, unknown = p.parse_known_args(rest)
        if unknown:
            _print_help(tr)
            return 1
        return _cmd_check(paths, tr, as_json=ns.json)

    if subcmd == "status":
        p = argparse.ArgumentParser(add_help=False)
        p.add_argument("--json", action="store_true")
        p.add_argument("--verify", action="store_true")
        ns, unknown = p.parse_known_args(rest)
        if unknown:
            _print_help(tr)
            return 1
        return _cmd_status(paths, tr, as_json=ns.json, verify=ns.verify)

    if subcmd == "rollback":
        p = argparse.ArgumentParser(add_help=False)
        p.add_argument("--yes", "-y", action="store_true")
        p.add_argument("--no-restart", action="store_true")
        ns, unknown = p.parse_known_args(rest)
        if unknown:
            _print_help(tr)
            return 1
        return _cmd_rollback(paths, tr, yes=ns.yes, no_restart=ns.no_restart)

    if subcmd is None:
        p = argparse.ArgumentParser(add_help=False)
        p.add_argument("--yes", "-y", action="store_true")
        p.add_argument("--no-restart", action="store_true")
        ns, unknown = p.parse_known_args(rest)
        if unknown:
            _print_help(tr)
            return 1
        return _cmd_update(paths, tr, yes=ns.yes, no_restart=ns.no_restart)

    _print_help(tr)
    return 1
