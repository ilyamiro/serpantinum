#!/usr/bin/env python3
import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
UPDATE_DIR = REPO_ROOT / "src" / "scripts" / "update"
if str(UPDATE_DIR) not in sys.path:
    sys.path.insert(0, str(UPDATE_DIR))

import manifest as manifest_mod
from status import atomic_write_json
from versions import parse_version


DAEMON_SPECS = (
    ("serpantinum-core", "nix/core.nix", "serpantinum-core"),
    ("serpantinum-audio", "nix/audio.nix", "serpantinum-audio"),
    ("serpantinum-gamma", "nix/gamma.nix", "serpantinum-gamma"),
)

NIX_VERSION_RE = re.compile(r'version\s*=\s*"(\d+\.\d+\.\d+)"')
QUICKSHELL_MIN_RE = re.compile(r'MIN_QUICKSHELL_VERSION="(\d+\.\d+\.\d+)"')
ASSET_ARCH_RE = re.compile(r"-(x86_64|aarch64)-linux\.tar\.gz$")


def git_show(repo_root: Path, ref: str, rel_path: str) -> str | None:
    proc = subprocess.run(
        ["git", "-C", str(repo_root), "show", f"{ref}:{rel_path}"],
        capture_output=True,
        text=True,
    )
    if proc.returncode != 0:
        return None
    return proc.stdout


def detect_repo_slug(repo_root: Path) -> str:
    proc = subprocess.run(
        ["git", "-C", str(repo_root), "remote", "get-url", "origin"],
        capture_output=True,
        text=True,
    )
    if proc.returncode == 0:
        url = proc.stdout.strip()
        match = re.search(r"github\.com[:/]+([^/]+/[^/]+?)(?:\.git)?$", url)
        if match:
            return match.group(1)
    return "ilyamiro/serpantinum"


def read_requirements(repo_root: Path, ref: str) -> dict:
    raw_req = git_show(repo_root, ref, "install/requirements.json")
    if raw_req is None:
        fallback = repo_root / "install" / "requirements.json"
        if fallback.is_file():
            raw_req = fallback.read_text(encoding="utf-8")
        else:
            raise RuntimeError(f"install/requirements.json not found at {ref}")
    req_data = json.loads(raw_req)
    sys_rev = req_data.get("system_rev")
    ski_ver = req_data.get("ski")
    if not isinstance(sys_rev, int) or isinstance(sys_rev, bool) or sys_rev < 1:
        raise RuntimeError(f"invalid system_rev in install/requirements.json: {sys_rev!r}")
    parse_version(ski_ver)

    deps_sh = git_show(repo_root, ref, "install/modules/deps.sh")
    if deps_sh is None:
        raise RuntimeError(f"install/modules/deps.sh not found at {ref}")
    qs_match = QUICKSHELL_MIN_RE.search(deps_sh)
    if not qs_match:
        raise RuntimeError("MIN_QUICKSHELL_VERSION not found in install/modules/deps.sh")
    qs_ver = qs_match.group(1)
    parse_version(qs_ver)

    return {
        "system_rev": sys_rev,
        "quickshell": qs_ver,
        "ski": ski_ver,
    }


def read_pinned_daemon_versions(repo_root: Path, ref: str) -> dict[str, str]:
    pins: dict[str, str] = {}
    for bin_name, nix_path, _ in DAEMON_SPECS:
        content = git_show(repo_root, ref, nix_path)
        if content is None:
            raise RuntimeError(f"{nix_path} not found at {ref}")
        match = NIX_VERSION_RE.search(content)
        if not match:
            raise RuntimeError(f"version pin not found in {nix_path} at {ref}")
        ver = match.group(1)
        parse_version(ver)
        pins[bin_name] = ver
    return pins


def fetch_github_release(owner: str, repo: str, tag: str) -> dict:
    endpoint = f"repos/{owner}/{repo}/releases/tags/{tag}"
    if shutil.which("gh"):
        proc = subprocess.run(
            ["gh", "api", endpoint],
            capture_output=True,
            text=True,
        )
        if proc.returncode == 0 and proc.stdout.strip():
            return json.loads(proc.stdout)
        raise RuntimeError(f"gh api {endpoint} failed: {proc.stderr.strip()}")

    headers = {
        "Accept": "application/vnd.github+json",
        "User-Agent": "serpantinum-release-manifest",
    }
    token = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(f"https://api.github.com/{endpoint}", headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except (urllib.error.URLError, urllib.error.HTTPError) as exc:
        raise RuntimeError(f"failed to fetch release {owner}/{repo}@{tag}: {exc}") from exc


def download_to_file(url: str, dest: Path) -> str:
    req = urllib.request.Request(url, headers={"User-Agent": "serpantinum-release-manifest"})
    h = hashlib.sha256()
    with urllib.request.urlopen(req, timeout=60) as resp, open(dest, "wb") as out:
        while True:
            chunk = resp.read(65536)
            if not chunk:
                break
            h.update(chunk)
            out.write(chunk)
    return h.hexdigest()


def parse_sha256sums(text: str) -> dict[str, str]:
    sums: dict[str, str] = {}
    for line in text.splitlines():
        line = line.strip()
        if not line:
            continue
        parts = line.split(None, 1)
        if len(parts) != 2:
            continue
        digest, fname = parts
        fname = fname.lstrip("*").strip()
        sums[os.path.basename(fname)] = digest.lower()
    return sums


def inspect_binary_archive(archive_path: Path, bin_name: str) -> tuple[str, str]:
    with tarfile.open(archive_path, "r:gz") as tf:
        candidates = []
        for member in tf.getmembers():
            if not member.isfile():
                continue
            norm = member.name.lstrip("./")
            if norm == f"usr/bin/{bin_name}" or norm.endswith(f"/{bin_name}") or norm == bin_name:
                candidates.append((member, norm))
        if not candidates:
            raise RuntimeError(f"binary {bin_name} not found inside {archive_path.name}")
        preferred = next((c for c in candidates if c[1] == f"usr/bin/{bin_name}"), candidates[0])
        tar_member, norm_name = preferred
        manifest_mod.validate_archive_member(norm_name)
        extracted = tf.extractfile(tar_member)
        if extracted is None:
            raise RuntimeError(f"could not extract {tar_member.name} from {archive_path.name}")
        h = hashlib.sha256()
        while True:
            chunk = extracted.read(65536)
            if not chunk:
                break
            h.update(chunk)
        return norm_name, h.hexdigest()


def resolve_binaries_live(pins: dict[str, str], owner: str) -> dict:
    binaries: dict = {}
    with tempfile.TemporaryDirectory(prefix="serp-manifest-bins-") as tmp_dir:
        tmp_path = Path(tmp_dir)
        for bin_name, _, repo_name in DAEMON_SPECS:
            ver = pins[bin_name]
            tag = f"v{ver}"
            rel = fetch_github_release(owner, repo_name, tag)
            assets_list = rel.get("assets") or []

            sums_asset = next((a for a in assets_list if a.get("name") == "SHA256SUMS"), None)
            if sums_asset is None:
                raise RuntimeError(f"SHA256SUMS missing from {owner}/{repo_name} {tag}")
            sums_file = tmp_path / f"{bin_name}-SHA256SUMS"
            download_to_file(sums_asset["browser_download_url"], sums_file)
            sums = parse_sha256sums(sums_file.read_text(encoding="utf-8"))

            resolved_assets: dict = {}
            for asset in assets_list:
                name = asset.get("name", "")
                match = ASSET_ARCH_RE.search(name)
                if not match:
                    continue
                arch = match.group(1)
                expected_sha = sums.get(name)
                if not expected_sha:
                    raise RuntimeError(f"{name} missing from SHA256SUMS for {owner}/{repo_name} {tag}")
                archive_path = tmp_path / name
                actual_sha = download_to_file(asset["browser_download_url"], archive_path)
                if actual_sha != expected_sha:
                    raise RuntimeError(f"SHA256 mismatch for {name}: expected {expected_sha}, got {actual_sha}")
                member_name, bin_sha = inspect_binary_archive(archive_path, bin_name)
                resolved_assets[arch] = {
                    "url": asset["browser_download_url"],
                    "sha256": actual_sha,
                    "member": member_name,
                    "binary_sha256": bin_sha,
                }

            if not resolved_assets:
                raise RuntimeError(f"no supported linux archives found for {owner}/{repo_name} {tag}")

            binaries[bin_name] = {
                "version": ver,
                "assets": resolved_assets,
            }
    return binaries


def build_release_manifest(
    repo_root: Path,
    ref: str,
    version: str,
    files_base: str | None = None,
    binaries_json: Path | None = None,
    repo_slug: str | None = None,
    skip_version_check: bool = False,
    dry_run_binaries: bool = False,
) -> dict:
    parse_version(version)
    repo_root = Path(repo_root).resolve()

    if not skip_version_check:
        ref_ver = git_show(repo_root, ref, "version.txt")
        if ref_ver is None:
            raise RuntimeError(f"version.txt not found at {ref}")
        if ref_ver.strip() != version:
            raise RuntimeError(f"version.txt at {ref} is {ref_ver.strip()!r}, expected {version!r}")

    slug = repo_slug or detect_repo_slug(repo_root)
    owner = slug.split("/", 1)[0]
    tag = f"v{version}"
    resolved_files_base = files_base or f"https://raw.githubusercontent.com/{slug}/{tag}/"
    if not resolved_files_base.endswith("/"):
        resolved_files_base += "/"

    files_map, migrations, commit = manifest_mod.collect_files_from_git_ref(repo_root, ref)
    requires = read_requirements(repo_root, ref)
    engine_spec = manifest_mod.extract_engine_spec(files_map)

    if binaries_json is not None:
        binaries = json.loads(Path(binaries_json).read_text(encoding="utf-8"))
    elif dry_run_binaries:
        pins = read_pinned_daemon_versions(repo_root, ref)
        binaries = {name: {"version": ver, "assets": {}} for name, ver in pins.items()}
    else:
        pins = read_pinned_daemon_versions(repo_root, ref)
        binaries = resolve_binaries_live(pins, owner)

    result = {
        "format": manifest_mod.SUPPORTED_FORMAT,
        "name": "serpantinum",
        "version": version,
        "tag": tag,
        "commit": commit,
        "created": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "files_base": resolved_files_base,
        "engine": engine_spec,
        "requires": requires,
        "binaries": binaries,
        "migrations": migrations,
        "files": files_map,
    }

    if engine_spec["files"]:
        manifest_mod.validate_manifest(result)
    else:
        print(f"warning: no update engine files at {ref}; skipping engine validation", file=sys.stderr)

    return result


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="release_manifest.py")
    parser.add_argument("--ref", default="HEAD")
    parser.add_argument("--version", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--repo", default=str(REPO_ROOT))
    parser.add_argument("--files-base", default=None)
    parser.add_argument("--binaries-json", default=None)
    parser.add_argument("--repo-slug", default=None)
    parser.add_argument("--skip-version-check", action="store_true")
    parser.add_argument("--dry-run-binaries", action="store_true")
    args = parser.parse_args(argv)

    data = build_release_manifest(
        repo_root=Path(args.repo),
        ref=args.ref,
        version=args.version.strip().lstrip("v"),
        files_base=args.files_base,
        binaries_json=Path(args.binaries_json) if args.binaries_json else None,
        repo_slug=args.repo_slug,
        skip_version_check=args.skip_version_check,
        dry_run_binaries=args.dry_run_binaries,
    )
    atomic_write_json(Path(args.out), data)
    return 0


if __name__ == "__main__":
    sys.exit(main())
