import json
import os
from dataclasses import dataclass
from pathlib import Path


def home_dir() -> Path:
    return Path(os.environ.get("HOME") or os.path.expanduser("~"))


def xdg_dir(env_name: str, fallback_rel: str) -> Path:
    val = os.environ.get(env_name, "").strip()
    if val:
        return Path(val)
    return home_dir() / fallback_rel


def xdg_data_home() -> Path:
    return xdg_dir("XDG_DATA_HOME", ".local/share")


def xdg_state_home() -> Path:
    return xdg_dir("XDG_STATE_HOME", ".local/state")


def xdg_cache_home() -> Path:
    return xdg_dir("XDG_CACHE_HOME", ".cache")


def xdg_config_home() -> Path:
    return xdg_dir("XDG_CONFIG_HOME", ".config")


def tree_root_from_script(script_path: Path | None = None) -> Path:
    p = Path(script_path or __file__).resolve()
    return p.parents[3]


def derive_base_from_tree(tree_root: Path) -> Path | None:
    resolved = tree_root.resolve()
    if resolved.parent.name == "versions":
        return resolved.parent.parent
    return None


def make_version_id(version: str, commit: str) -> str:
    return f"{version}-{commit[:12]}"


@dataclass(frozen=True)
class UpdatePaths:
    base: Path
    state_dir: Path
    cache_dir: Path
    config_dir: Path
    tree_root: Path
    system_prefix: Path
    user_bin_dir: Path
    base_explicit: bool = False
    tree_root_explicit: bool = False

    @classmethod
    def resolve(
        cls,
        base: str | Path | None = None,
        state_dir: str | Path | None = None,
        tree_root: str | Path | None = None,
        script_path: Path | None = None,
    ) -> "UpdatePaths":
        resolved_tree = Path(tree_root).resolve() if tree_root else tree_root_from_script(script_path)
        if base is not None:
            resolved_base = Path(base).resolve()
        else:
            derived = derive_base_from_tree(resolved_tree)
            resolved_base = derived if derived is not None else (xdg_data_home() / "serpantinum")

        if state_dir is not None:
            resolved_state = Path(state_dir).resolve()
        else:
            qs_state = os.environ.get("QS_STATE_DIR", "").strip()
            resolved_state = Path(qs_state) if qs_state else (xdg_state_home() / "serpantinum")

        qs_cache = os.environ.get("QS_CACHE_DIR", "").strip()
        resolved_cache = Path(qs_cache) if qs_cache else (xdg_cache_home() / "serpantinum")

        qs_config = os.environ.get("QS_CONFIG_DIR", "").strip()
        resolved_config = Path(qs_config) if qs_config else (xdg_config_home() / "serpantinum")

        sys_prefix = os.environ.get("SERPANTINUM_SYSTEM_PREFIX", "").strip() or "/usr/local"

        return cls(
            base=resolved_base,
            state_dir=resolved_state,
            cache_dir=resolved_cache,
            config_dir=resolved_config,
            tree_root=resolved_tree,
            system_prefix=Path(sys_prefix),
            user_bin_dir=home_dir() / ".local" / "bin",
            base_explicit=base is not None,
            tree_root_explicit=tree_root is not None,
        )

    @property
    def objects_dir(self) -> Path:
        return self.base / "objects"

    @property
    def objects_tmp_dir(self) -> Path:
        return self.objects_dir / "tmp"

    @property
    def versions_dir(self) -> Path:
        return self.base / "versions"

    @property
    def current_link(self) -> Path:
        return self.base / "current"

    @property
    def previous_link(self) -> Path:
        return self.base / "previous"

    @property
    def pending_link(self) -> Path:
        return self.base / "pending"

    @property
    def version_state_file(self) -> Path:
        return self.state_dir / "version"

    @property
    def update_state_dir(self) -> Path:
        return self.state_dir / "update"

    @property
    def status_file(self) -> Path:
        return self.update_state_dir / "status.json"

    @property
    def activation_file(self) -> Path:
        return self.update_state_dir / "activation.json"

    @property
    def clean_stop_file(self) -> Path:
        return self.update_state_dir / "clean_stop"

    @property
    def migrations_applied_file(self) -> Path:
        return self.update_state_dir / "migrations.applied"

    @property
    def blocked_file(self) -> Path:
        return self.update_state_dir / "blocked"

    @property
    def lock_file(self) -> Path:
        return self.update_state_dir / "lock"

    @property
    def log_file(self) -> Path:
        return self.update_state_dir / "update.log"

    @property
    def log_rotated_file(self) -> Path:
        return self.update_state_dir / "update.log.1"

    @property
    def backups_dir(self) -> Path:
        return self.update_state_dir / "backups"

    @property
    def last_check_file(self) -> Path:
        return self.update_state_dir / "last_check"

    @property
    def last_notified_file(self) -> Path:
        return self.update_state_dir / "last_notified"

    @property
    def manifest_cache_file(self) -> Path:
        return self.update_state_dir / "manifest.cache.json"

    @property
    def manifest_cache_meta_file(self) -> Path:
        return self.update_state_dir / "manifest.cache.meta.json"

    @property
    def update_cache_dir(self) -> Path:
        return self.cache_dir / "update"

    @property
    def settings_file(self) -> Path:
        return self.config_dir / "settings.json"

    @property
    def system_bin_dir(self) -> Path:
        return self.system_prefix / "bin"


def read_auto_update_setting(paths: UpdatePaths) -> bool:
    try:
        data = json.loads(paths.settings_file.read_text(encoding="utf-8"))
        general = data.get("general")
        if isinstance(general, dict) and "autoUpdate" in general:
            return bool(general["autoUpdate"])
    except (OSError, ValueError, TypeError):
        pass
    return True
