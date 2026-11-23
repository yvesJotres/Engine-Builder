"""Tests for the patch server and the signatures the app checks. Run:  python -m unittest test_patch_server -v

Covers both channels (android, windows), the full base patch and the signed delta on top of it, with exactly
the files server/publish_update.py leaves behind: game.pck, delta.pck, draft.pck and a version.json that
describes all three.
"""
import base64
import hashlib
import json
import os
import secrets
import tempfile
import threading
import unittest
import urllib.error
import urllib.request
from http.server import ThreadingHTTPServer

from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import padding

import patch_common
import patch_server

# A fresh throwaway secret per run: nothing to leak, nothing to reuse
SECRET = secrets.token_urlsafe(24)
# The three pcks publish_update.py writes per channel. Different bytes per platform, so a crossed channel
# or a draft served by mistake cannot pass by accident.
BASE = {"android": b"PCK-test-bytes", "windows": b"PCK-test-bytes-windows"}
DELTA = {"android": b"DELTA-test-bytes", "windows": b"DELTA-test-bytes-windows"}
DRAFT = {"android": b"DELTA-draft-bytes", "windows": b"DELTA-draft-bytes-windows"}


class PatchServerTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp()
        patch_server.PATCH_DIR = os.path.join(cls.tmp, "patches")
        for platform in ("android", "windows"):
            cls.publish(platform)
        patch_server.SECRET = SECRET
        cls.httpd = ThreadingHTTPServer(("127.0.0.1", 0), patch_server.Handler)
        cls.base = "http://127.0.0.1:%d" % cls.httpd.server_address[1]
        threading.Thread(target=cls.httpd.serve_forever, daemon=True).start()

    @classmethod
    def publish(cls, platform):
        """Lays down what a publish leaves in the channel folder: three pcks and the version.json."""
        folder = patch_server.patch_dir(platform)
        os.makedirs(folder, exist_ok=True)
        for name, blob in (("game.pck", BASE[platform]), ("delta.pck", DELTA[platform]),
                           ("draft.pck", DRAFT[platform])):
            with open(os.path.join(folder, name), "wb") as f:
                f.write(blob)

        def described(name, version, final, **extra):
            path = os.path.join(folder, name)
            entry = {"version": version, "sha256": patch_common.sha256(path), "size": os.path.getsize(path),
                     "final": final, "signature": patch_common.sign(path)}
            entry.update(extra)
            return entry

        # The base carries the engine version; a delta also carries the base it was cut against.
        info = dict(described("game.pck", 2, True, engine="4.7.2"),
                    delta=described("delta.pck", 3, True, base_version=2),
                    draft=described("draft.pck", 4, False, base_version=2), delta_count=1)
        with open(os.path.join(folder, "version.json"), "w", encoding="utf-8") as f:
            json.dump(info, f)

    @classmethod
    def tearDownClass(cls):
        cls.httpd.shutdown()
        cls.httpd.server_close()  # without this the run ends with an "unclosed socket" warning
        patch_server.SECRET = ""

    def get(self, path, secret=SECRET):
        request = urllib.request.Request(self.base + path)
        if secret:
            request.add_header("X-Engine-Builder-Secret", secret)
        try:
            with urllib.request.urlopen(request) as response:
                return response.status, response.read()
        except urllib.error.HTTPError as error:
            body = error.read()
            error.close()  # otherwise the run ends with "Implicitly cleaning up <HTTPError 403>" warnings
            return error.code, body

    def test_health_needs_no_secret(self):
        status, body = self.get("/health", secret=None)
        self.assertEqual(status, 200)
        patches = json.loads(body)["patches"]
        self.assertEqual(patches["android"]["base"], 2)
        # The delta number is what the channel is really up to
        self.assertEqual(patches["android"]["delta"], 3)
        self.assertEqual(patches["windows"]["base"], 2)
        self.assertEqual(patches["windows"]["delta"], 3)

    def test_patch_routes_refuse_a_wrong_or_missing_secret(self):
        self.assertEqual(self.get("/patch/info", secret=None)[0], 403)
        self.assertEqual(self.get("/patch/info", secret="wrong")[0], 403)
        self.assertEqual(self.get("/patch/windows/delta.pck", secret=None)[0], 403)
        self.assertEqual(self.get("/patch/windows/delta.pck", secret="wrong")[0], 403)

    def test_info_hides_the_draft(self):
        status, body = self.get("/patch/info")
        self.assertEqual(status, 200)
        info = json.loads(body)
        self.assertNotIn("draft", info)
        self.assertEqual(info["version"], 2)

    def test_info_exposes_the_final_delta_on_every_channel(self):
        for platform in ("android", "windows"):
            info = json.loads(self.get("/patch/%s/info" % platform)[1])
            self.assertNotIn("draft", info)
            delta = info["delta"]
            self.assertEqual((delta["version"], delta["base_version"]), (3, 2))
            self.assertTrue(delta["final"])
            # What the app checks before it mounts: this channel's bytes, and only these
            self.assertEqual(delta["sha256"], hashlib.sha256(DELTA[platform]).hexdigest())
            self.assertEqual(delta["size"], len(DELTA[platform]))

    def test_game_pck_is_served_unchanged_and_its_signature_verifies(self):
        status, body = self.get("/patch/game.pck")
        self.assertEqual(status, 200)
        self.assertEqual(body, b"PCK-test-bytes")
        info = json.loads(self.get("/patch/info")[1])
        self.assertTrue(verify(body, info["signature"]))

    def test_delta_pck_is_served_unchanged_and_its_signature_verifies(self):
        for platform in ("android", "windows"):
            status, body = self.get("/patch/%s/delta.pck" % platform)
            self.assertEqual(status, 200, "%s delta was not served" % platform)
            self.assertEqual(body, DELTA[platform])
            info = json.loads(self.get("/patch/%s/info" % platform)[1])
            self.assertEqual(info["delta"]["sha256"], hashlib.sha256(body).hexdigest())
            self.assertTrue(verify(body, info["delta"]["signature"]), "%s delta signature" % platform)
            self.assertFalse(verify(body + b"x", info["delta"]["signature"]))
            # The other channel's delta must not pass for this one
            other = DELTA["windows" if platform == "android" else "android"]
            self.assertFalse(verify(other, info["delta"]["signature"]))

    def test_the_plain_patch_route_is_the_android_channel(self):
        # Apps that predate the platform folder ask /patch/<file> with no channel: that stays android.
        self.assertEqual(self.get("/patch/delta.pck")[1], DELTA["android"])
        self.assertEqual(self.get("/patch/game.pck")[1], BASE["android"])
        self.assertEqual(self.get("/patch/windows/delta.pck")[1], DELTA["windows"])

    def test_tampered_bytes_fail_the_signature(self):
        info = json.loads(self.get("/patch/info")[1])
        self.assertFalse(verify(b"PCK-test-bytes-changed", info["signature"]))

    def test_the_draft_delta_is_never_served(self):
        # draft.pck really is on disk: no route reaches it, and /info does not name it.
        for platform in ("android", "windows"):
            self.assertEqual(self.get("/patch/%s/draft.pck" % platform)[0], 404)
        self.assertNotIn("draft", json.loads(self.get("/patch/info")[1]))

    def test_missing_delta_and_unknown_routes(self):
        folder = patch_server.patch_dir("windows")
        delta = os.path.join(folder, "delta.pck")
        moved = os.path.join(folder, "delta.pck.hold")
        os.rename(delta, moved)
        try:
            # A channel with a base but no delta yet: 404, so the app stays on the base it has
            self.assertEqual(self.get("/patch/windows/delta.pck")[0], 404)
            self.assertEqual(self.get("/patch/windows/info")[0], 200)
        finally:
            os.rename(moved, delta)
        self.assertEqual(self.get("/patch/windows/delta.pck")[0], 200)
        self.assertEqual(self.get("/app/notice")[0], 404)


def verify(data: bytes, signature_b64: str) -> bool:
    """The same check as Godot's Crypto.verify in patcher.gd: SHA-256, PKCS#1 v1.5, the app's public key."""
    with open(patch_common.PRIVATE_KEY, "rb") as f:
        public = serialization.load_pem_private_key(f.read(), password=None).public_key()
    try:
        public.verify(base64.b64decode(signature_b64), data, padding.PKCS1v15(),
                      patch_common.hashes.SHA256())
        return True
    except Exception:
        return False


if __name__ == "__main__":
    unittest.main()
