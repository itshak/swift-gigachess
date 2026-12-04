"""No-network regression tests for the release orchestration gates."""
import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("release_sync", Path(__file__).resolve().parents[1] / "release-sync.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

class Gates(unittest.TestCase):
    def test_queued_and_failed_never_green(self):
        good = {"status":"completed","conclusion":"success","databaseId":1}
        for bad in (None, {"status":"queued","conclusion":"","databaseId":2}, {"status":"completed","conclusion":"failure","databaseId":2}):
            with patch.object(m, "latest_run", side_effect=[good, bad]):
                self.assertIsNone(m.green("test"))
    def test_two_successes_green(self):
        good = {"status":"completed","conclusion":"success","databaseId":1}
        with patch.object(m, "latest_run", side_effect=[good, good]):
            self.assertEqual(m.green("test"), 1)
    def test_no_update_when_current(self):
        with patch.object(m,"pin",return_value="0.3.1"), patch.object(m,"newest",return_value="0.3.1"), patch.object(m,"branch",return_value="main"), patch.object(m,"git") as git:
            m.poll()
            git.assert_not_called()
    def test_cross_repository_pr_refused(self):
        p={"state":"OPEN","headRefName":"candidate","headRefOid":"x","baseRefName":"main","isCrossRepository":True}
        with patch.object(m,"clean"), patch.object(m,"pr_info",return_value=p), patch.object(m,"sha",return_value="x"), patch.object(m,"branch",return_value="candidate"):
            with self.assertRaises(RuntimeError):
                m.stage(1)
    def test_unready_candidate_not_uploaded(self):
        p={"state":"OPEN","headRefName":"candidate","headRefOid":"x","baseRefName":"main","isCrossRepository":False}
        with patch.object(m,"clean"), patch.object(m,"pr_info",return_value=p), patch.object(m,"sha",return_value="x"), patch.object(m,"branch",return_value="candidate"), patch.object(m,"checksum",return_value=m.ZERO), patch.object(m,"ensure_runs"), patch.object(m,"green",return_value=None), patch.object(m,"gh") as gh:
            m.stage(1)
            gh.assert_not_called()

if __name__ == "__main__": unittest.main()
