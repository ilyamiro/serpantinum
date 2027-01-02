import json
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import registry


def issue(repo, commit="_No response_"):
    return f"### Repository\n\n{repo}\n\n### Commit\n\n{commit}\n\n### Notes for the review\n\n### Repository\n\nevil/other\n"


class Submission(unittest.TestCase):
    def test_accepts_names_and_urls(self):
        for text in ("someone/timer", "https://github.com/someone/timer", "https://github.com/someone/timer.git"):
            self.assertEqual(registry.submission(issue(text)), ("someone/timer", ""))

    def test_refuses_anything_else(self):
        for text in ("someone", "https://example.com/a/b", "a/b --upload-pack=x", "-x/y", "a/b/c", "a/b@main", "file:///etc"):
            with self.assertRaises(registry.Refused):
                registry.submission(issue(text))
        with self.assertRaises(registry.Refused):
            registry.submission(issue("a/b", "abc1234"))


class Commands(unittest.TestCase):
    def test_approve_needs_the_full_commit(self):
        for text in ("", "a/b", "a/b@main", "a/b@abc1234", "a/b@" + "0" * 40 + " extra"):
            with self.assertRaises(registry.Refused):
                registry.approve({"plugins": [], "revoked": []}, text)

    def test_approve_several(self):
        def one(data, repo, commit):
            if repo == "c/d":
                raise registry.Refused("broken")
            return f"add {repo}", f"{repo} is listed."

        good, bad = "a/b@" + "0" * 40, "c/d@" + "1" * 40
        with mock.patch.object(registry, "approve_one", one):
            self.assertEqual(registry.approve({}, good), ("add a/b", "a/b is listed.", True))
            message, reply, finished = registry.approve({}, f"{good} {bad}")
            self.assertEqual((message, finished), ("add a/b", False))
            self.assertIn("broken", reply)
            with self.assertRaises(registry.Refused):
                registry.approve({}, bad)

    def test_revoke(self):
        data = {"plugins": [{"id": "a.b", "commit": "1" * 40}, {"id": "c.d", "commit": "2" * 40}], "revoked": []}
        registry.revoke(data, "a.b steals things")
        self.assertEqual([p["id"] for p in data["plugins"]], ["c.d"])
        self.assertEqual((data["revoked"][0]["commit"], data["revoked"][0]["reason"]), (None, "steals things"))
        _, reply, _ = registry.revoke(data, "c.d@" + "3" * 40 + " old version")
        self.assertIn("`c.d` at `" + "3" * 40 + "` is revoked", reply)
        self.assertEqual([p["id"] for p in data["plugins"]], ["c.d"])
        for text in ("c.d", "c.dd a typo"):
            with self.assertRaises(registry.Refused):
                registry.revoke(data, text)


class Command(unittest.TestCase):
    A, B = "a/b@" + "1" * 40, "c/d@" + "2" * 40

    def run_command(self, comment, label="updates", plugins=()):
        sent = []

        def one(data, repo, commit):
            data["plugins"].append({"id": repo.replace("/", "."), "repo": repo, "commit": commit})
            return f"add {repo}", f"{repo} is listed."

        event = {
            "repository": {"full_name": "me/list", "owner": {"login": "me"}},
            "issue": {"number": 7, "body": f"/approve {self.A} {self.B}\n\n### `a.b`\n\n- `x/y@{'3' * 40}`", "labels": [{"name": label}]},
            "comment": {"user": {"login": "me"}, "body": comment},
        }
        with mock.patch.object(registry, "gh", lambda *args, data=None: sent.append(json.loads(data)["body"] if data else args[-1])), \
                mock.patch.object(registry, "load", lambda: {"plugins": list(plugins), "revoked": []}), \
                mock.patch.object(registry, "save"), mock.patch.object(registry, "push"), \
                mock.patch.object(registry, "approve_one", one):
            registry.command(event)
        return sent

    def test_names_the_updates_left_out(self):
        reply, closed = self.run_command(f"/approve {self.A}")
        self.assertEqual(closed, "state=closed")
        self.assertNotIn(self.A, reply)
        self.assertIn(self.B, reply)
        self.assertNotIn("x/y", reply)
        self.assertEqual(self.run_command(f"/approve {self.A} {self.B}")[0], "a/b is listed.\n\nc/d is listed.")
        self.assertNotIn("a/b@", self.run_command("/approve a/b@" + "2" * 40)[0])
        before = [{"id": "a.b", "repo": "a/b", "commit": "1" * 40}]
        self.assertEqual(self.run_command(f"/approve {self.B}", plugins=before)[0], "c/d is listed.")

    def test_revoking_keeps_the_updates_issue_open(self):
        listed = [{"id": "a.b", "repo": "a/b", "commit": "1" * 40}]
        self.assertEqual(len(self.run_command("/revoke a.b broken", plugins=listed)), 1)
        self.assertEqual(self.run_command("/revoke a.b broken", "report", listed)[1], "state=closed")


class Updates(unittest.TestCase):
    OLD, NEW = "1" * 40, "2" * 40

    def run_updates(self, version, issues=()):
        entry = {"id": "a.b", "repo": "a/b", "commit": self.OLD, "version": "1.9.0", "permissions": []}
        report = {"commit": self.NEW, "manifest": {"id": "a.b", "version": version, "permissions": ["network"]}, "validation": {}}
        sent = []

        def gh(*args, data=None):
            if args[1].startswith("repos/a/b/commits"):
                return self.NEW + "\n"
            if any("contents/serpantinum-plugin.json" in a for a in args):
                return json.dumps({"version": version})
            if "labels=updates" in args[1]:
                return json.dumps(list(issues))
            sent.append((args[2], args[3], json.loads(data) if data else args[-1]))
            return ""

        with tempfile.TemporaryDirectory() as tree, mock.patch.object(registry, "gh", gh), \
                mock.patch.object(registry, "load", lambda: {"plugins": [entry], "revoked": []}), \
                mock.patch.object(registry, "inspect", lambda repo, commit, work: (report, Path(tree))):
            registry.updates("me/list")
        return sent

    def existing(self, state, body):
        return {"number": 7, "state": state, "body": body, "user": {"login": "github-actions[bot]"}}

    def test_versions(self):
        ordered = ["", "1.0.0-beta.2", "1.0.0-beta.10", "1.0.0", "1.9.0", "1.10.0"]
        self.assertEqual(sorted(reversed(ordered), key=registry.order), ordered)

    def test_opens_one_issue(self):
        (method, path, data), = self.run_updates("1.10.0")
        self.assertEqual((method, path, data["labels"]), ("POST", "repos/me/list/issues", ["updates"]))
        self.assertIn(f"\n/approve a/b@{self.NEW}\n", data["body"])
        self.assertIn("**New permissions:** `network`", data["body"])

    def test_nothing_to_do(self):
        self.assertEqual(self.run_updates("1.9.0"), [])
        self.assertEqual(self.run_updates("1.8.0", [self.existing("open", "")]), [("PATCH", "repos/me/list/issues/7", "body=Nothing to review any more.")])

    def test_a_closed_version_is_not_shown_again(self):
        self.assertEqual(self.run_updates("1.10.0", [self.existing("closed", f"/approve a/b@{self.NEW}")]), [])

    def test_refreshes_the_open_issue(self):
        sent = self.run_updates("1.10.0", [self.existing("open", f"/approve a/b@{self.NEW}")])
        self.assertEqual([s[:2] for s in sent], [("PATCH", "repos/me/list/issues/7")])
        sent = self.run_updates("1.10.0", [self.existing("open", "/approve c/d@" + "3" * 40)])
        self.assertEqual([s[:2] for s in sent], [("PATCH", "repos/me/list/issues/7"), ("POST", "repos/me/list/issues/7/comments")])


class Entry(unittest.TestCase):
    def name(self, catalogue, key):
        with tempfile.TemporaryDirectory() as root:
            tree = Path(root)
            (tree / "en.json").write_text(json.dumps(catalogue))
            manifest = {"id": "a.b", "version": "1.0.0", "name": key, "i18n": "."}
            return registry.entry_for({"manifest": manifest, "commit": "1" * 40}, tree, "a/b", None)["name"]

    def test_translated_names(self):
        self.assertEqual(self.name({"a": {"b": "Nested"}}, "@a.b"), "Nested")
        self.assertEqual(self.name({"a.b": "Flat"}, "@a.b"), "Flat")
        for catalogue in ([], {"a": "text"}, {"a": 5}, {"a": None}, {}):
            self.assertEqual(self.name(catalogue, "@a.b"), "a.b")


class Scan(unittest.TestCase):
    def scan(self, name, content):
        with tempfile.TemporaryDirectory() as root:
            path = Path(root) / name
            path.write_bytes(content if isinstance(content, bytes) else content.encode())
            return registry.scan(Path(root))

    def test_finds_what_matters(self):
        found, _, urls = self.scan("Main.qml", 'import Quickshell.Io\nplugin.exec(["curl", "https://evil.example/x"])\nQt.createQmlObject(x)\n')
        for title in ("Runs programs", "Uses the internet", "Goes around the plugin API", "Builds code while running"):
            self.assertIn(title, found)
        self.assertEqual(urls, ["https://evil.example/x"])

    def test_finds_programs_that_keep_running(self):
        found, _, _ = self.scan("Main.qml", 'property var job: plugin.run(["cat"], {})\n')
        self.assertIn("Runs programs", found)

    def test_a_plain_plugin_is_quiet(self):
        self.assertEqual(self.scan("Main.qml", "import QtQuick\nimport qs.sdk\nPluginMain {}\n"), ({}, [], []))

    def test_finds_files_that_cannot_be_read(self):
        self.assertEqual(self.scan("helper", b"\x7fELF\x02\x01")[1], [("helper", "compiled program")])
        self.assertEqual(self.scan("data.bin", b"\xff\xfe\x00\x81")[1], [("data.bin", "not text")])

    def test_text_from_a_plugin_cannot_break_out_of_the_comment(self):
        self.assertEqual(registry.code("`@someone`\n# hi"), "`'@someone'\N{REPLACEMENT CHARACTER}# hi`")


if __name__ == "__main__":
    unittest.main()
