import tempfile
import unittest
from pathlib import Path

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
        for text in ("a/b", "a/b@main", "a/b@abc1234", "a/b@" + "0" * 40 + " extra"):
            with self.assertRaises(registry.Refused):
                registry.approve({"plugins": [], "revoked": []}, text)

    def test_revoke(self):
        data = {"plugins": [{"id": "a.b", "commit": "1" * 40}, {"id": "c.d", "commit": "2" * 40}], "revoked": []}
        registry.revoke(data, "a.b steals things")
        self.assertEqual([p["id"] for p in data["plugins"]], ["c.d"])
        self.assertEqual((data["revoked"][0]["commit"], data["revoked"][0]["reason"]), (None, "steals things"))
        registry.revoke(data, "c.d@" + "3" * 40 + " old version")
        self.assertEqual([p["id"] for p in data["plugins"]], ["c.d"])
        with self.assertRaises(registry.Refused):
            registry.revoke(data, "c.d")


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

    def test_a_plain_plugin_is_quiet(self):
        self.assertEqual(self.scan("Main.qml", "import QtQuick\nimport qs.sdk\nPluginMain {}\n"), ({}, [], []))

    def test_finds_files_that_cannot_be_read(self):
        self.assertEqual(self.scan("helper", b"\x7fELF\x02\x01")[1], [("helper", "compiled program")])
        self.assertEqual(self.scan("data.bin", b"\xff\xfe\x00\x81")[1], [("data.bin", "not text")])

    def test_text_from_a_plugin_cannot_break_out_of_the_comment(self):
        self.assertEqual(registry.code("`@someone`\n# hi"), "`'@someone'\N{REPLACEMENT CHARACTER}# hi`")


if __name__ == "__main__":
    unittest.main()
