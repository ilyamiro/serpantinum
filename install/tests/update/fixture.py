#!/usr/bin/env python3
import argparse
import hashlib
import io
import json
import os
import shutil
import subprocess
import sys
import tarfile
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[3]
INSTALL_DIR = REPO_ROOT / "install"
UPDATE_DIR = REPO_ROOT / "src" / "scripts" / "update"
for extra in (str(INSTALL_DIR), str(UPDATE_DIR)):
    if extra not in sys.path:
        sys.path.insert(0, extra)

import manifest as manifest_mod
import release_manifest
from status import atomic_write_json


DEFAULT_DAEMON_VERSIONS = {
    "serpantinum-core": "0.9.0",
    "serpantinum-audio": "0.4.1",
    "serpantinum-gamma": "0.7.0",
}


def create_fake_binary_archive(
    out_dir: Path,
    bin_name: str,
    version: str,
    arch: str = "x86_64",
) -> dict:
    out_dir.mkdir(parents=True, exist_ok=True)
    archive_name = f"{bin_name}-{version}-{arch}-linux.tar.gz"
    archive_path = out_dir / archive_name
    member_name = f"usr/bin/{bin_name}"

    if bin_name == "serpantinum-audio":
        body = (
            "#!/usr/bin/env bash\n"
            f'if [ "${{1:-}}" = "version" ] || [ "${{1:-}}" = "--version" ]; then echo "{bin_name} {version}"; exit 0; fi\n'
            "exit 0\n"
        ).encode("utf-8")
    else:
        body = (
            "#!/usr/bin/env bash\n"
            f'if [ "${{1:-}}" = "--version" ] || [ "${{1:-}}" = "version" ]; then echo "{bin_name} {version}"; exit 0; fi\n'
            "exit 0\n"
        ).encode("utf-8")

    bin_sha = hashlib.sha256(body).hexdigest()

    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w:gz") as tf:
        info = tarfile.TarInfo(name=member_name)
        info.size = len(body)
        info.mode = 0o755
        tf.addfile(info, io.BytesIO(body))
    archive_bytes = buf.getvalue()
    archive_path.write_bytes(archive_bytes)
    archive_sha = hashlib.sha256(archive_bytes).hexdigest()

    return {
        "archive_name": archive_name,
        "archive_path": archive_path,
        "sha256": archive_sha,
        "member": member_name,
        "binary_sha256": bin_sha,
    }


def _extract_git_blob(repo_root: Path, commit: str, rel_path: str) -> bytes:
    return subprocess.check_output(
        ["git", "-C", str(repo_root), "show", f"{commit}:{rel_path}"],
    )


def build_fixture_release(
    repo_root: Path,
    ref: str,
    version: str,
    out_dir: Path,
    base_url: str,
    binaries_spec: dict | None = None,
    break_kind: str | None = None,
    system_rev: int | None = None,
    quickshell_min: str | None = None,
    ski_min: str | None = None,
    skip_version_check: bool = False,
) -> dict:
    repo_root = Path(repo_root).resolve()
    out_dir = Path(out_dir).resolve()
    base_url = base_url.rstrip("/")
    tag = f"v{version}"

    files_out = out_dir / "files" / tag
    bin_out = out_dir / "bin"
    latest_out = out_dir / "latest"
    files_out.mkdir(parents=True, exist_ok=True)
    bin_out.mkdir(parents=True, exist_ok=True)
    latest_out.mkdir(parents=True, exist_ok=True)

    binaries: dict = {}
    if binaries_spec is None:
        try:
            pins = release_manifest.read_pinned_daemon_versions(repo_root, ref)
        except RuntimeError:
            pins = dict(DEFAULT_DAEMON_VERSIONS)
        for bin_name, bver in pins.items():
            created = create_fake_binary_archive(bin_out, bin_name, bver, arch="x86_64")
            binaries[bin_name] = {
                "version": bver,
                "assets": {
                    "x86_64": {
                        "url": f"{base_url}/bin/{created['archive_name']}",
                        "sha256": created["sha256"],
                        "member": created["member"],
                        "binary_sha256": created["binary_sha256"],
                    }
                },
            }
    else:
        for bin_name, spec in binaries_spec.items():
            bver = spec["version"]
            assets_out: dict = {}
            for arch, aspec in spec.get("assets", {}).items():
                if "archive_path" in aspec:
                    src_archive = Path(aspec["archive_path"])
                    dst_archive = bin_out / src_archive.name
                    if src_archive.resolve() != dst_archive.resolve():
                        shutil.copy2(src_archive, dst_archive)
                    archive_sha = hashlib.sha256(dst_archive.read_bytes()).hexdigest()
                    member_name, bin_sha = release_manifest.inspect_binary_archive(dst_archive, bin_name)
                    assets_out[arch] = {
                        "url": f"{base_url}/bin/{dst_archive.name}",
                        "sha256": archive_sha,
                        "member": member_name,
                        "binary_sha256": bin_sha,
                    }
                elif aspec.get("generate"):
                    created = create_fake_binary_archive(bin_out, bin_name, bver, arch=arch)
                    assets_out[arch] = {
                        "url": f"{base_url}/bin/{created['archive_name']}",
                        "sha256": created["sha256"],
                        "member": created["member"],
                        "binary_sha256": created["binary_sha256"],
                    }
                else:
                    assets_out[arch] = dict(aspec)
            binaries[bin_name] = {"version": bver, "assets": assets_out}

    bins_json_path = out_dir / ".binaries.json"
    atomic_write_json(bins_json_path, binaries)
    try:
        m = release_manifest.build_release_manifest(
            repo_root=repo_root,
            ref=ref,
            version=version,
            files_base=f"{base_url}/files/{tag}/",
            binaries_json=bins_json_path,
            skip_version_check=skip_version_check,
        )
    finally:
        bins_json_path.unlink(missing_ok=True)

    if system_rev is not None:
        m["requires"]["system_rev"] = int(system_rev)
    if quickshell_min is not None:
        m["requires"]["quickshell"] = quickshell_min
    if ski_min is not None:
        m["requires"]["ski"] = ski_min

    commit = m["commit"]
    for rel_path, entry in m["files"].items():
        if "symlink" in entry:
            continue
        blob = _extract_git_blob(repo_root, commit, rel_path)
        dst = files_out / rel_path
        dst.parent.mkdir(parents=True, exist_ok=True)
        dst.write_bytes(blob)

    if break_kind == "hash_mismatch":
        target_rel = "version.txt" if "version.txt" in m["files"] else next(
            (p for p, e in m["files"].items() if "symlink" not in e and not p.startswith("src/scripts/update/")),
            "version.txt",
        )
        (files_out / target_rel).write_bytes(b"corrupted-fixture-payload\n")
    elif break_kind == "missing_file":
        target_rel = "version.txt" if "version.txt" in m["files"] else next(
            (p for p, e in m["files"].items() if "symlink" not in e and not p.startswith("src/scripts/update/")),
            "version.txt",
        )
        (files_out / target_rel).unlink(missing_ok=True)
    elif break_kind == "bad_path":
        m["files"]["src/../escape.txt"] = {
            "sha256": hashlib.sha256(b"x").hexdigest(),
            "size": 1,
            "mode": "644",
        }
    elif break_kind == "format_99":
        m["format"] = 99
    elif break_kind is not None:
        raise ValueError(f"unknown break kind: {break_kind!r}")

    atomic_write_json(latest_out / "manifest.json", m)
    return m


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="fixture.py")
    parser.add_argument("--repo", required=True)
    parser.add_argument("--ref", default="HEAD")
    parser.add_argument("--version", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--base-url", required=True)
    parser.add_argument("--binaries-spec", default=None)
    parser.add_argument("--break", dest="break_kind", default=None)
    parser.add_argument("--system-rev", type=int, default=None)
    parser.add_argument("--quickshell", default=None)
    parser.add_argument("--ski", default=None)
    parser.add_argument("--skip-version-check", action="store_true")
    args = parser.parse_args(argv)

    spec = None
    if args.binaries_spec:
        spec = json.loads(Path(args.binaries_spec).read_text(encoding="utf-8"))

    build_fixture_release(
        repo_root=Path(args.repo),
        ref=args.ref,
        version=args.version,
        out_dir=Path(args.out),
        base_url=args.base_url,
        binaries_spec=spec,
        break_kind=args.break_kind,
        system_rev=args.system_rev,
        quickshell_min=args.quickshell,
        ski_min=args.ski,
        skip_version_check=args.skip_version_check,
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
