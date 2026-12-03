import hashlib
import json
import os
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
INSTALL_DIR = REPO / "install"
UPDATE_DIR = REPO / "src" / "scripts" / "update"
TEST_DIR = Path(__file__).resolve().parent
for extra in (str(INSTALL_DIR), str(UPDATE_DIR), str(TEST_DIR)):
    if extra not in sys.path:
        sys.path.insert(0, extra)

import fixture
import manifest as manifest_mod
import release_manifest


def git_env() -> dict:
    env = dict(os.environ)
    env["GIT_TERMINAL_PROMPT"] = "0"
    env["GIT_ASKPASS"] = "/bin/false"
    env["GIT_AUTHOR_NAME"] = "Test"
    env["GIT_AUTHOR_EMAIL"] = "test@example.invalid"
    env["GIT_COMMITTER_NAME"] = "Test"
    env["GIT_COMMITTER_EMAIL"] = "test@example.invalid"
    return env


def run_git(repo: Path, *args: str) -> str:
    return subprocess.check_output(["git", "-C", str(repo), *args], env=git_env(), text=True).strip()


def make_temp_repo(root: Path, version: str = "2.7.0", system_rev: int = 1) -> Path:
    repo = root / "repo"
    repo.mkdir(parents=True)
    run_git(repo, "init", "-b", "master")

    (repo / "version.txt").write_text(f"{version}\n", encoding="utf-8")
    (repo / "LICENSE.md").write_text("MIT\n", encoding="utf-8")
    (repo / "CHANGELOG.md").write_text("### 2.6.4\n\n- init\n", encoding="utf-8")

    (repo / "bin").mkdir()
    bpath = repo / "bin" / "serpantinum"
    bpath.write_text("#!/usr/bin/env bash\necho ok\n", encoding="utf-8")
    bpath.chmod(0o755)

    (repo / "src" / "scripts" / "update" / "migrations").mkdir(parents=True)
    os.symlink("../version.txt", repo / "src" / "version.txt")
    eng = repo / "src" / "scripts" / "update" / "engine.py"
    eng.write_text("#!/usr/bin/env python3\nprint('engine')\n", encoding="utf-8")
    eng.chmod(0o755)

    (repo / "src" / "scripts" / "update" / "migrations" / "0001-user-step.sh").write_text(
        "#!/usr/bin/env bash\n# scope: user\nset -euo pipefail\n",
        encoding="utf-8",
    )
    (repo / "src" / "scripts" / "update" / "migrations" / "0002-sys-step.sh").write_text(
        "#!/usr/bin/env bash\n# scope: system\nset -euo pipefail\n",
        encoding="utf-8",
    )

    (repo / "install" / "modules" / "pm").mkdir(parents=True)
    (repo / "install" / "tests").mkdir(parents=True)
    (repo / "install" / "tests" / "ignored_test.py").write_text("x = 1\n", encoding="utf-8")
    (repo / "src" / "__pycache__").mkdir(parents=True)
    (repo / "src" / "__pycache__" / "junk.pyc").write_bytes(b"pyc")
    (repo / "docs").mkdir()
    (repo / "docs" / "outside.md").write_text("doc\n", encoding="utf-8")

    (repo / "install" / "requirements.json").write_text(
        json.dumps({"system_rev": system_rev, "ski": "0.7.4"}) + "\n",
        encoding="utf-8",
    )
    (repo / "install" / "modules" / "deps.sh").write_text(
        '#!/usr/bin/env bash\nMIN_QUICKSHELL_VERSION="0.3.0"\n',
        encoding="utf-8",
    )
    (repo / "install" / "modules" / "pm" / "pacman.sh").write_text(
        "#!/usr/bin/env bash\nPM_PKGS=(git)\n",
        encoding="utf-8",
    )

    (repo / "nix").mkdir()
    (repo / "nix" / "core.nix").write_text('version = "0.9.0";\n', encoding="utf-8")
    (repo / "nix" / "audio.nix").write_text('version = "0.4.1";\n', encoding="utf-8")
    (repo / "nix" / "gamma.nix").write_text('version = "0.7.0";\n', encoding="utf-8")

    run_git(repo, "add", "-A")
    run_git(repo, "commit", "-m", "chore: initial")
    return repo


class TestReleaseManifest(unittest.TestCase):
    def test_manifest_from_git_ref_hashes_modes_symlinks_exclusions_migrations(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_temp_repo(root, version="2.7.0")
            bins_json = root / "bins.json"
            bins_data = {
                "serpantinum-core": {
                    "version": "0.9.0",
                    "assets": {
                        "x86_64": {
                            "url": "https://example.invalid/core.tar.gz",
                            "sha256": "1" * 64,
                            "member": "usr/bin/serpantinum-core",
                            "binary_sha256": "2" * 64,
                        }
                    },
                }
            }
            bins_json.write_text(json.dumps(bins_data), encoding="utf-8")
            out_path = root / "manifest.json"

            subprocess.check_call(
                [
                    sys.executable,
                    str(INSTALL_DIR / "release_manifest.py"),
                    "--repo",
                    str(repo),
                    "--ref",
                    "HEAD",
                    "--version",
                    "2.7.0",
                    "--binaries-json",
                    str(bins_json),
                    "--out",
                    str(out_path),
                ],
                env=git_env(),
            )
            data = manifest_mod.parse_manifest_json(out_path.read_text(encoding="utf-8"))
            manifest_mod.validate_manifest(data)

            self.assertEqual(data["version"], "2.7.0")
            self.assertEqual(data["tag"], "v2.7.0")
            self.assertEqual(data["requires"], {"system_rev": 1, "quickshell": "0.3.0", "ski": "0.7.4"})
            self.assertEqual(
                data["migrations"],
                [
                    {"id": "0001-user-step", "scope": "user"},
                    {"id": "0002-sys-step", "scope": "system"},
                ],
            )
            self.assertEqual(data["files"]["src/version.txt"], {"symlink": "../version.txt"})
            self.assertEqual(data["files"]["bin/serpantinum"]["mode"], "755")
            self.assertEqual(data["files"]["version.txt"]["mode"], "644")
            expected_sha = hashlib.sha256(b"2.7.0\n").hexdigest()
            self.assertEqual(data["files"]["version.txt"]["sha256"], expected_sha)
            self.assertNotIn("install/tests/ignored_test.py", data["files"])
            self.assertNotIn("src/__pycache__/junk.pyc", data["files"])
            self.assertNotIn("docs/outside.md", data["files"])
            self.assertEqual(data["binaries"], bins_data)

    def test_version_mismatch_refused(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_temp_repo(root, version="2.7.0")
            with self.assertRaises(RuntimeError):
                release_manifest.build_release_manifest(
                    repo_root=repo,
                    ref="HEAD",
                    version="2.8.0",
                    dry_run_binaries=True,
                )

    def test_fixture_builder_and_breaks(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_temp_repo(root, version="2.90.1")
            out_ok = root / "ok"
            m = fixture.build_fixture_release(
                repo_root=repo,
                ref="HEAD",
                version="2.90.1",
                out_dir=out_ok,
                base_url="http://127.0.0.1:9999",
            )
            self.assertTrue((out_ok / "latest" / "manifest.json").is_file())
            self.assertTrue((out_ok / "files" / "v2.90.1" / "bin" / "serpantinum").is_file())
            self.assertTrue((out_ok / "bin" / "serpantinum-core-0.9.0-x86_64-linux.tar.gz").is_file())
            self.assertEqual(m["files_base"], "http://127.0.0.1:9999/files/v2.90.1/")

            out_corrupt = root / "corrupt"
            fixture.build_fixture_release(
                repo_root=repo,
                ref="HEAD",
                version="2.90.1",
                out_dir=out_corrupt,
                base_url="http://127.0.0.1:9999",
                break_kind="hash_mismatch",
            )
            self.assertTrue((out_corrupt / "latest" / "manifest.json").is_file())

            out_fmt = root / "fmt99"
            m99 = fixture.build_fixture_release(
                repo_root=repo,
                ref="HEAD",
                version="2.90.1",
                out_dir=out_fmt,
                base_url="http://127.0.0.1:9999",
                break_kind="format_99",
            )
            self.assertEqual(m99["format"], 99)

            out_bad = root / "badpath"
            mbad = fixture.build_fixture_release(
                repo_root=repo,
                ref="HEAD",
                version="2.90.1",
                out_dir=out_bad,
                base_url="http://127.0.0.1:9999",
                break_kind="bad_path",
            )
            with self.assertRaises(manifest_mod.ManifestError):
                manifest_mod.validate_manifest(mbad)

    def test_release_workflow_attaches_manifest(self):
        workflow = (REPO / ".github" / "workflows" / "release-manifest.yml").read_text(encoding="utf-8")
        self.assertIn("release:\n    types: [published]", workflow)
        self.assertIn("workflow_dispatch:", workflow)
        self.assertIn("contents: write", workflow)
        self.assertIn("python install/release_manifest.py", workflow)
        self.assertIn("--ref HEAD", workflow)
        self.assertIn('--version "${TAG#v}"', workflow)
        self.assertIn('gh release upload "$TAG" "$RUNNER_TEMP/manifest.json" --clobber', workflow)

    def test_release_manifest_cli_checks_version_at_ref(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = make_temp_repo(root, version="2.6.4", system_rev=1)
            shutil.copy2(INSTALL_DIR / "release_manifest.py", repo / "install" / "release_manifest.py")
            for p in UPDATE_DIR.glob("*.py"):
                shutil.copy2(p, repo / "src" / "scripts" / "update" / p.name)
            run_git(repo, "add", "-A")
            run_git(repo, "commit", "-m", "chore: baseline")
            out = root / "manifest.json"
            base_cmd = [
                sys.executable,
                str(repo / "install" / "release_manifest.py"),
                "--repo", str(repo),
                "--ref", "HEAD",
                "--repo-slug", "ilyamiro/serpantinum",
                "--dry-run-binaries",
                "--out", str(out),
            ]
            bad = subprocess.run(base_cmd + ["--version", "2.7.0"], env=git_env(), capture_output=True, text=True)
            self.assertNotEqual(bad.returncode, 0)
            self.assertFalse(out.exists())
            good = subprocess.run(base_cmd + ["--version", "2.6.4"], env=git_env(), capture_output=True, text=True)
            self.assertEqual(good.returncode, 0, good.stderr)
            data = json.loads(out.read_text(encoding="utf-8"))
            self.assertEqual(data["tag"], "v2.6.4")
            self.assertEqual(data["files_base"], "https://raw.githubusercontent.com/ilyamiro/serpantinum/v2.6.4/")

if __name__ == "__main__":
    unittest.main()
