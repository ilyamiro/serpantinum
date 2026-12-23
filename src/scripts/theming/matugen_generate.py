#!/usr/bin/env python3
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

PLACEHOLDER_RE = re.compile(r"\{\{([^{}]+)\}\}")
COLOR_KEY_RE = re.compile(r"^colors\.([a-z0-9_]+)\.default\.hex$")
CACHE_VERSION = 1


def stat_sig(path):
    try:
        st = os.stat(path)
        return [str(os.path.realpath(path)), st.st_mtime_ns, st.st_size]
    except OSError:
        return None


def resolve_config_output(config_path):
    try:
        text = Path(config_path).read_text(encoding="utf-8")
    except OSError:
        return None, None
    in_match = re.search(r'^\s*input_path\s*=\s*"([^"]+)"', text, re.M)
    out_match = re.search(r'^\s*output_path\s*=\s*"([^"]+)"', text, re.M)
    if not in_match or not out_match:
        return None, None
    in_path = Path(in_match.group(1))
    if not in_path.is_absolute():
        in_path = Path(config_path).resolve().parent / in_path
    out_raw = out_match.group(1)
    if out_raw == "~" or out_raw.startswith("~/"):
        out_path = Path.home() / out_raw[2:]
    else:
        out_path = Path(out_raw)
    return in_path, out_path


def atomic_write(path, data):
    path = Path(path)
    if not path.is_symlink() and path.is_file():
        try:
            if path.read_bytes() == data:
                return False
        except OSError:
            pass
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(prefix="." + path.name + ".", suffix=".tmp", dir=str(path.parent))
    try:
        with os.fdopen(fd, "wb") as handle:
            handle.write(data)
        os.chmod(tmp, 0o644)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise
    return True


def build_base_key(image_path, scheme_type, config_path, template_path, matugen_bin):
    payload = {
        "v": CACHE_VERSION,
        "image": stat_sig(image_path),
        "scheme": scheme_type,
        "config": stat_sig(config_path),
        "template": stat_sig(template_path) if template_path else None,
        "matugen": stat_sig(matugen_bin) if matugen_bin else None,
    }
    raw = json.dumps(payload, sort_keys=True, separators=(",", ":")).encode("utf-8")
    return hashlib.sha256(raw).hexdigest()


def render_template(template_text, palette):
    colors = palette.get("colors")
    if not isinstance(colors, dict):
        return None
    failed = False

    def repl(match):
        nonlocal failed
        expr = match.group(1).strip()
        m = COLOR_KEY_RE.match(expr)
        if not m:
            failed = True
            return match.group(0)
        entry = colors.get(m.group(1))
        if not isinstance(entry, dict):
            failed = True
            return match.group(0)
        default = entry.get("default")
        if not isinstance(default, dict):
            failed = True
            return match.group(0)
        hex_val = default.get("color") or default.get("hex")
        if not isinstance(hex_val, str) or not hex_val:
            failed = True
            return match.group(0)
        return hex_val

    rendered = PLACEHOLDER_RE.sub(repl, template_text)
    return None if failed else rendered


def flip_palette_mode(palette, target_mode):
    if target_mode not in ("dark", "light"):
        return None
    flipped = json.loads(json.dumps(palette))
    flipped["mode"] = target_mode
    flipped["is_dark_mode"] = target_mode == "dark"
    for section in ("colors", "base16"):
        group = flipped.get(section)
        if not isinstance(group, dict):
            continue
        for val in group.values():
            if not isinstance(val, dict) or target_mode not in val:
                return None
            val["default"] = val[target_mode]
    return flipped


def write_outputs(palette_bytes, qs_colors_bytes, palette_path, qs_colors_path, qs_matugen_path):
    atomic_write(qs_colors_path, qs_colors_bytes)
    atomic_write(qs_matugen_path, qs_colors_bytes)
    atomic_write(palette_path, palette_bytes)


def main():
    if len(sys.argv) != 7:
        sys.stderr.write("usage: matugen_generate.py IMAGE MODE SCHEME CONFIG PALETTE STATE_DIR\n")
        return 2

    image_path, mode, scheme_type, config_path, palette_path, state_dir = sys.argv[1:7]
    state_dir = Path(state_dir)
    palette_path = Path(palette_path)
    qs_matugen_path = state_dir / "qs_matugen_colors.json"
    template_path, config_out_path = resolve_config_output(config_path)
    qs_colors_path = state_dir / "qs_colors.json"
    matugen_bin = shutil.which("matugen")
    if not matugen_bin:
        return 1

    cache_dir = state_dir / "matugen" / "cache"
    base_key = build_base_key(image_path, scheme_type, config_path, template_path, matugen_bin)
    meta_path = cache_dir / "meta.json"
    mode_palette = cache_dir / f"{mode}_palette.json"
    mode_qs = cache_dir / f"{mode}_qs_colors.json"

    meta = None
    try:
        meta = json.loads(meta_path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        meta = None

    if isinstance(meta, dict) and meta.get("base_key") == base_key:
        if mode_palette.is_file() and mode_qs.is_file():
            try:
                pal_bytes = mode_palette.read_bytes()
                qs_bytes = mode_qs.read_bytes()
                write_outputs(pal_bytes, qs_bytes, palette_path, qs_colors_path, qs_matugen_path)
                if config_out_path and config_out_path.resolve() != qs_colors_path.resolve():
                    atomic_write(config_out_path, qs_bytes)
                return 0
            except OSError:
                pass

        if mode in ("dark", "light") and template_path and template_path.is_file():
            other = "light" if mode == "dark" else "dark"
            other_palette = cache_dir / f"{other}_palette.json"
            if other_palette.is_file():
                try:
                    other_data = json.loads(other_palette.read_text(encoding="utf-8"))
                    flipped = flip_palette_mode(other_data, mode)
                    template_text = template_path.read_text(encoding="utf-8")
                    rendered = render_template(template_text, flipped) if flipped is not None else None
                    if flipped is not None and rendered is not None:
                        pal_bytes = (json.dumps(flipped, indent=2) + "\n").encode("utf-8")
                        qs_bytes = rendered.encode("utf-8")
                        atomic_write(mode_palette, pal_bytes)
                        atomic_write(mode_qs, qs_bytes)
                        write_outputs(pal_bytes, qs_bytes, palette_path, qs_colors_path, qs_matugen_path)
                        if config_out_path and config_out_path.resolve() != qs_colors_path.resolve():
                            atomic_write(config_out_path, qs_bytes)
                        return 0
                except (OSError, ValueError):
                    pass

    proc = subprocess.run(
        [
            "nice",
            "-n",
            "15",
            matugen_bin,
            "image",
            image_path,
            "-c",
            config_path,
            "-m",
            mode,
            "-t",
            scheme_type,
            "--source-color-index",
            "0",
            "-j",
            "hex",
        ],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    if proc.returncode != 0 or not proc.stdout:
        return proc.returncode or 1

    pal_bytes = proc.stdout
    qs_source = config_out_path if (config_out_path and config_out_path.is_file()) else qs_colors_path
    qs_bytes = qs_source.read_bytes() if qs_source.is_file() else None

    if qs_bytes is not None:
        if qs_source.resolve() != qs_colors_path.resolve():
            atomic_write(qs_colors_path, qs_bytes)
        atomic_write(qs_matugen_path, qs_bytes)
    atomic_write(palette_path, pal_bytes)

    if qs_bytes is not None:
        try:
            cache_dir.mkdir(parents=True, exist_ok=True)
            if not isinstance(meta, dict) or meta.get("base_key") != base_key:
                for old in cache_dir.glob("*_palette.json"):
                    old.unlink(missing_ok=True)
                for old in cache_dir.glob("*_qs_colors.json"):
                    old.unlink(missing_ok=True)
                atomic_write(meta_path, (json.dumps({"base_key": base_key}) + "\n").encode("utf-8"))
            atomic_write(mode_palette, pal_bytes)
            atomic_write(mode_qs, qs_bytes)
        except OSError:
            pass

    return 0


if __name__ == "__main__":
    sys.exit(main())
