import datetime as dt
import io
import json
import os
import threading
import unittest
import urllib.parse
from contextlib import redirect_stdout
from http.server import BaseHTTPRequestHandler, HTTPServer
from unittest import mock

import agent

BANGLA = "সাজেকের মেঘ দেখতে চান? ভোরে উঠলেই চোখের সামনে সাদা মেঘের সমুদ্র, আর চারপাশে সবুজ পাহাড়। ধীরে ধীরে সূর্য উঠবে, মনটাও ভালো হয়ে যাবে। "


class FakeFacebook(BaseHTTPRequestHandler):
    page = {"id": "111", "name": "ExploreHub"}
    feed, posts, status = [], [], 200

    def reply(self, code, body):
        self.send_response(code)
        self.end_headers()
        self.wfile.write(json.dumps(body).encode())

    def do_GET(self):
        self.reply(200, self.page if self.path.startswith("/me") else {"data": self.feed})

    def do_POST(self):
        body = self.rfile.read(int(self.headers["Content-Length"]))
        type(self).posts.append((self.path, body))
        if self.status != 200:
            return self.reply(self.status, {"error": {"code": 190, "message": "bad token SECRET"}})
        self.reply(200, {"id": "9", "post_id": "111_9"})

    def log_message(self, *args):
        pass


class PublishTest(unittest.TestCase):
    def setUp(self):
        FakeFacebook.page = {"id": "111", "name": "ExploreHub"}
        FakeFacebook.feed, FakeFacebook.posts, FakeFacebook.status = [], [], 200
        self.server = HTTPServer(("127.0.0.1", 0), FakeFacebook)
        threading.Thread(target=self.server.serve_forever, kwargs={"poll_interval": 0.01}, daemon=True).start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)
        patch = mock.patch.object(agent, "GRAPH", f"http://127.0.0.1:{self.server.server_port}")
        patch.start()
        self.addCleanup(patch.stop)

    def run_agent(self, **env):
        base = {"AGENT_MODE": "live", "FB_PAGE_ID": "111", "FB_PAGE_TOKEN": "SECRET", "POST_KIND": "question",
                "no_proxy": "127.0.0.1"}
        out = io.StringIO()
        with mock.patch.dict(os.environ, {**base, **env}, clear=True), redirect_stdout(out):
            agent.main()
        return out.getvalue()

    def test_live_text_post(self):
        self.assertIn("Posted to ExploreHub", self.run_agent())
        path, body = FakeFacebook.posts[0]
        self.assertEqual(path, "/111/feed")
        self.assertIn("#ExploreHub", urllib.parse.parse_qs(body.decode())["message"][0])

    def test_live_photo_post(self):
        self.run_agent(POST_KIND="feature")
        path, body = FakeFacebook.posts[0]
        self.assertEqual(path, "/111/photos")
        self.assertIn(b'name="caption"', body)
        self.assertIn(b"\x89PNG", body)

    def test_preview_is_the_default_and_never_posts(self):
        self.assertIn("nothing was posted", self.run_agent(AGENT_MODE=""))
        self.assertEqual(FakeFacebook.posts, [])

    def test_other_page_is_refused(self):
        FakeFacebook.page = {"id": "222", "name": "Another Page"}
        with self.assertRaisesRegex(agent.AgentError, "does not belong"):
            self.run_agent()
        self.assertEqual(FakeFacebook.posts, [])

    def test_no_second_post_on_the_same_day(self):
        today = dt.datetime.now(agent.DHAKA)
        FakeFacebook.feed = [{"id": "1"}, {"message": f"x ?ref=fb-{today:%Y%m%d}\n\n#ExploreHub"}]
        self.assertIn("Already posted", self.run_agent())
        self.assertEqual(FakeFacebook.posts, [])

    def test_manual_post_does_not_block_the_daily_one(self):
        today = dt.datetime.now(agent.DHAKA)
        FakeFacebook.feed = [{"message": f"x ?ref=fb-{today:%Y%m%d}-77\n"}]
        self.assertIn("Posted to", self.run_agent())

    def test_a_tip_goes_out_when_the_photo_service_is_down(self):
        down = agent.urllib.error.HTTPError("u", 429, "Too many requests", None, None)
        with mock.patch.object(agent, "pick_place", side_effect=down):
            self.assertIn("Posted to", self.run_agent(POST_KIND="bd_place"))
        self.assertEqual(FakeFacebook.posts[0][0], "/111/feed")

    def test_failed_publish_is_not_retried_and_hides_the_token(self):
        FakeFacebook.status = 500
        with self.assertRaises(agent.AgentError) as caught:
            self.run_agent()
        self.assertEqual(len(FakeFacebook.posts), 1)
        self.assertNotIn("SECRET", str(caught.exception))
        self.assertIn("expired or was revoked", str(caught.exception))


class ContentTest(unittest.TestCase):
    def test_week_plan_does_not_repeat_early(self):
        days = [agent.EPOCH + dt.timedelta(days=n) for n in range(56)]
        for kind, items in (("tip", "tips"), ("question", "questions")):
            used = [agent.slot_index(d, kind) % len(agent.CONTENT[items]) for d in days if agent.kind_for(d) == kind]
            self.assertEqual(len(used), len(set(used)))

    def test_feature_images_exist(self):
        for item in agent.CONTENT["features"]:
            self.assertTrue((agent.HERE / "images" / item["image"]).is_file())

    def test_commons_file_names(self):
        base = "https://upload.wikimedia.org/wikipedia/commons"
        self.assertEqual(agent.commons_file(f"{base}/thumb/1/16/A_B.jpg/1280px-A_B.jpg?x=1"), "A_B.jpg")
        self.assertEqual(agent.commons_file(f"{base}/6/66/Boat%2C_BD.jpg"), "Boat,_BD.jpg")
        self.assertEqual(agent.commons_file("https://commons.wikimedia.org/wiki/Special:FilePath/C.JPG?width=1200"), "C.JPG")
        self.assertIsNone(agent.commons_file("https://example.com/a.jpg"))

    def test_licences(self):
        for good in ("CC BY-SA 4.0", "CC BY 2.0", "CC0", "Public domain"):
            self.assertTrue(agent.FREE_LICENSE.match(good), good)
        for bad in ("CC BY-NC 2.0", "CC BY-NC-SA 4.0", "CC BY-ND 2.0", "GFDL", "Fair use", ""):
            self.assertFalse(agent.FREE_LICENSE.match(bad), bad)

    def test_ai_draft_checks(self):
        self.assertIsNone(agent.problem_with(BANGLA, "Sajek"))
        self.assertIsNone(agent.problem_with(BANGLA + "৩০ মিনিট", "30 min"))
        self.assertIn("numbers", agent.problem_with(BANGLA + "খরচ ৫০০ টাকা", "Sajek"))
        self.assertIn("link", agent.problem_with(BANGLA + "https://x.com", "Sajek"))
        self.assertIn("Bangla", agent.problem_with("Only English here. " * 10, "Sajek"))

    def test_rejected_ai_draft_falls_back(self):
        answer = json.dumps({"candidates": [{"content": {"parts": [{"text": BANGLA + "৯৯৯"}]}}]}).encode()
        with mock.patch.dict(os.environ, {"GEMINI_API_KEY": "k"}), mock.patch.object(agent, "http", return_value=answer), \
                redirect_stdout(io.StringIO()):
            self.assertIsNone(agent.ask_gemini("Sajek", "x"))


if __name__ == "__main__":
    unittest.main()
