import os
from pathlib import Path

from paths import UpdatePaths, home_dir, xdg_data_home


REQUIRED_SYSTEM_LINKS = (
    ("serpantinum", "bin/serpantinum"),
    ("serpantinumd", "bin/serpantinumd"),
    ("serpantinum-core", "libexec/serpantinum-core"),
    ("serpantinum-audio", "libexec/serpantinum-audio"),
    ("serpantinum-gamma", "libexec/serpantinum-gamma"),
)

REQUIRED_USER_LINKS = (
    ("serpantinum", "bin/serpantinum"),
    ("serpantinumd", "bin/serpantinumd"),
)


def is_nixos(os_release_path: Path | None = None) -> bool:
    target = os_release_path if os_release_path is not None else Path(
        os.environ.get("SERPANTINUM_OS_RELEASE", "").strip() or "/etc/os-release"
    )
    try:
        for line in target.read_text(encoding="utf-8").splitlines():
            stripped = line.strip()
            if stripped.startswith("ID="):
                val = stripped.split("=", 1)[1].strip().strip('"').strip("'")
                if val == "nixos":
                    return True
    except OSError:
        pass
    return False


def is_nix_path(path: Path) -> bool:
    resolved = str(path.resolve())
    return resolved == "/nix/store" or resolved.startswith("/nix/store/")


def resolve_running_tree(paths: UpdatePaths) -> Path:
    tree = paths.tree_root.resolve()
    if (tree / "package-managed").is_file() or is_nix_path(tree):
        return tree
    try:
        cache_root = paths.update_cache_dir.resolve()
        in_cache = tree == cache_root or str(tree).startswith(str(cache_root) + os.sep)
    except OSError:
        in_cache = False
    if (in_cache or (paths.base_explicit and not paths.tree_root_explicit)) and paths.current_link.is_symlink():
        return paths.current_link.resolve()
    return tree


def detect_kind(
    tree_root: Path,
    base: Path | None = None,
    os_release_path: Path | None = None,
    running_dir: Path | None = None,
) -> str:
    check_path = (running_dir or tree_root).resolve()

    if is_nix_path(check_path) or is_nixos(os_release_path):
        return "nix"

    if (check_path / "package-managed").is_file():
        return "package"

    if check_path.parent.name == "versions":
        candidate_base = check_path.parent.parent
        if (candidate_base / "current").is_symlink():
            return "script"

    if base is not None:
        resolved_base = base.resolve()
        if (resolved_base / "current").is_symlink() and (resolved_base / "versions").is_dir():
            if check_path.parent == resolved_base / "versions":
                return "script"
            try:
                cur_target = (resolved_base / "current").resolve()
                if cur_target.parent == resolved_base / "versions":
                    if check_path == cur_target or str(check_path).startswith(str(resolved_base)):
                        return "script"
            except OSError:
                pass

    legacy_candidates = [xdg_data_home() / "serpantinum", home_dir() / ".local" / "share" / "serpantinum"]
    if base is not None:
        legacy_candidates.append(base)
    for cand in legacy_candidates:
        try:
            if check_path == cand.resolve():
                bin_dir = check_path / "bin"
                src_dir = check_path / "src"
                if (
                    bin_dir.is_dir()
                    and not bin_dir.is_symlink()
                    and src_dir.is_dir()
                    and not src_dir.is_symlink()
                    and not (check_path / "current").is_symlink()
                ):
                    return "legacy"
        except OSError:
            continue

    return "dev"


def check_layout_links(paths: UpdatePaths) -> tuple[bool, list[str]]:
    issues: list[str] = []
    if not paths.current_link.is_symlink():
        issues.append("missing current symlink")
        return False, issues

    try:
        raw_current = os.readlink(paths.current_link)
        if not raw_current.startswith("versions/"):
            issues.append(f"current symlink target invalid: {raw_current}")
        current_resolved = paths.current_link.resolve()
        if not current_resolved.is_dir() or current_resolved.parent != paths.versions_dir.resolve():
            issues.append("current symlink does not resolve to a version tree")
    except OSError as exc:
        issues.append(f"cannot read current symlink: {exc}")
        return False, issues

    current_abs = str(paths.current_link)
    current_norm = os.path.normpath(current_abs)

    for link_dir, entries in (
        (paths.user_bin_dir, REQUIRED_USER_LINKS),
        (paths.system_bin_dir, REQUIRED_SYSTEM_LINKS),
    ):
        for name, rel_target in entries:
            link = link_dir / name
            expected = os.path.normpath(os.path.join(current_norm, rel_target))
            if not link.is_symlink():
                issues.append(f"missing or non-symlink: {link}")
                continue
            try:
                raw_target = os.readlink(link)
                if not os.path.isabs(raw_target):
                    actual = os.path.normpath(os.path.join(str(link_dir), raw_target))
                else:
                    actual = os.path.normpath(raw_target)
                if actual != expected:
                    issues.append(f"link mismatch: {link} -> {raw_target}")
            except OSError as exc:
                issues.append(f"cannot read link {link}: {exc}")

    return len(issues) == 0, issues
