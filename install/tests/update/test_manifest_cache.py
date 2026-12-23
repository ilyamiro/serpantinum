import http.server
import json
import os
import sys
import tempfile
import threading
import unittest
from pathlib import Path

TESTS_DIR = Path(__file__).resolve().parent
REPO_ROOT = TESTS_DIR.parents[2]
UPDATE_DIR = REPO_ROOT / "src" / "scripts" / "update"
if str(UPDATE_DIR) not in sys.path:
    sys.path.insert(0, str(UPDATE_DIR))

from activation import confirm
from net import fetch_bytes_conditional
from paths import UpdatePaths


class _ConditionalHandler(http.server.BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        pass

    def do_GET(self):
        srv = self.server
        inm = self.headers.get("If-None-Match")
        ims = self.headers.get("If-Modified-Since")
        srv.requests.append({"path": self.path, "if_none_match": inm, "if_modified_since": ims})
        if inm and srv.etag and inm == srv.etag:
            self.send_response(304)
            self.end_headers()
            return
        if ims and srv.last_modified and ims == srv.last_modified and not srv.etag:
            self.send_response(304)
            self.end_headers()
            return
        body = srv.payload
        self.send_response(200)
        if srv.etag:
            self.send_header("ETag", srv.etag)
        if srv.last_modified:
            self.send_header("Last-Modified", srv.last_modified)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


class _ConditionalServer:
    def __init__(self, payload: bytes, etag: str | None = '"v1"', last_modified: str | None = "Wed, 09 Dec 2026 10:00:00 GMT"):
        self.httpd = http.server.ThreadingHTTPServer(("127.0.0.1", 0), _ConditionalHandler)
        self.httpd.payload = payload
        self.httpd.etag = etag
        self.httpd.last_modified = last_modified
        self.httpd.requests = []
        self.thread = threading.Thread(target=self.httpd.serve_forever, daemon=True)

    @property
    def url(self) -> str:
        host, port = self.httpd.server_address
        return f"http://{host}:{port}/manifest.json"

    @property
    def requests(self):
        return self.httpd.requests

    def set_response(self, payload: bytes, etag: str | None = None, last_modified: str | None = None):
        self.httpd.payload = payload
        self.httpd.etag = etag
        self.httpd.last_modified = last_modified

    def __enter__(self):
        self.thread.start()
        return self

    def __exit__(self, *exc):
        self.httpd.shutdown()
        self.httpd.server_close()
        self.thread.join(timeout=2)


class TestManifestCacheAndConfirm(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="serp-update-cache-"))
        self.paths = UpdatePaths.resolve(
            base=self.tmp / "base",
            state_dir=self.tmp / "state",
            tree_root=REPO_ROOT,
        )

    def tearDown(self):
        import shutil
        shutil.rmtree(self.tmp, ignore_errors=True)

    def test_304_reuses_cached_manifest(self):
        v1 = json.dumps({"format": 1, "version": "2.8.0"}).encode("utf-8")
        with _ConditionalServer(v1, etag='"etag-1"', last_modified="Wed, 09 Dec 2026 10:00:00 GMT") as srv:
            first = fetch_bytes_conditional(
                srv.url,
                engine_version="2.7.3",
                cache_path=self.paths.manifest_cache_file,
                meta_path=self.paths.manifest_cache_meta_file,
            )
            self.assertEqual(first, v1)
            self.assertIsNone(srv.requests[0]["if_none_match"])
            self.assertTrue(self.paths.manifest_cache_file.is_file())
            self.assertTrue(self.paths.manifest_cache_meta_file.is_file())

            second = fetch_bytes_conditional(
                srv.url,
                engine_version="2.7.3",
                cache_path=self.paths.manifest_cache_file,
                meta_path=self.paths.manifest_cache_meta_file,
            )
            self.assertEqual(second, v1)
            self.assertEqual(srv.requests[1]["if_none_match"], '"etag-1"')
            self.assertEqual(srv.requests[1]["if_modified_since"], "Wed, 09 Dec 2026 10:00:00 GMT")

    def test_200_updates_cache(self):
        v1 = json.dumps({"format": 1, "version": "2.8.0"}).encode("utf-8")
        v2 = json.dumps({"format": 1, "version": "2.9.0"}).encode("utf-8")
        with _ConditionalServer(v1, etag='"etag-1"', last_modified="Wed, 09 Dec 2026 10:00:00 GMT") as srv:
            self.assertEqual(
                fetch_bytes_conditional(
                    srv.url, "2.7.3", self.paths.manifest_cache_file, self.paths.manifest_cache_meta_file
                ),
                v1,
            )
            srv.set_response(v2, etag='"etag-2"', last_modified="Thu, 10 Dec 2026 10:00:00 GMT")
            got = fetch_bytes_conditional(
                srv.url, "2.7.3", self.paths.manifest_cache_file, self.paths.manifest_cache_meta_file
            )
            self.assertEqual(got, v2)
            self.assertEqual(self.paths.manifest_cache_file.read_bytes(), v2)
            meta = json.loads(self.paths.manifest_cache_meta_file.read_text(encoding="utf-8"))
            self.assertEqual(meta["etag"], '"etag-2"')

            again = fetch_bytes_conditional(
                srv.url, "2.7.3", self.paths.manifest_cache_file, self.paths.manifest_cache_meta_file
            )
            self.assertEqual(again, v2)
            self.assertEqual(srv.requests[2]["if_none_match"], '"etag-2"')

    def test_missing_or_corrupt_cache_falls_back_to_full_fetch(self):
        v1 = json.dumps({"format": 1, "version": "2.8.0"}).encode("utf-8")
        with _ConditionalServer(v1, etag='"etag-1"', last_modified="Wed, 09 Dec 2026 10:00:00 GMT") as srv:
            fetch_bytes_conditional(
                srv.url, "2.7.3", self.paths.manifest_cache_file, self.paths.manifest_cache_meta_file
            )

            self.paths.manifest_cache_file.unlink()
            got = fetch_bytes_conditional(
                srv.url, "2.7.3", self.paths.manifest_cache_file, self.paths.manifest_cache_meta_file
            )
            self.assertEqual(got, v1)
            self.assertIsNone(srv.requests[1]["if_none_match"])

            self.paths.manifest_cache_file.write_bytes(b"corrupted-bytes")
            got2 = fetch_bytes_conditional(
                srv.url, "2.7.3", self.paths.manifest_cache_file, self.paths.manifest_cache_meta_file
            )
            self.assertEqual(got2, v1)
            self.assertIsNone(srv.requests[2]["if_none_match"])

            self.paths.manifest_cache_meta_file.write_text("{not json", encoding="utf-8")
            got3 = fetch_bytes_conditional(
                srv.url, "2.7.3", self.paths.manifest_cache_file, self.paths.manifest_cache_meta_file
            )
            self.assertEqual(got3, v1)
            self.assertIsNone(srv.requests[3]["if_none_match"])

    def test_confirm_without_activation_file_creates_no_lock(self):
        self.assertFalse(self.paths.activation_file.exists())
        self.assertFalse(self.paths.lock_file.exists())
        rc = confirm(self.paths)
        self.assertEqual(rc, 0)
        self.assertFalse(self.paths.lock_file.exists())


if __name__ == "__main__":
    unittest.main()
