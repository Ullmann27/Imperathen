"""Guard against destructive synchronization, lost divergence and stale plans."""
import importlib.util
from pathlib import Path
import unittest

SPEC = importlib.util.spec_from_file_location("sync_refs", Path(__file__).resolve().parents[1] / "tools/ci/sync_development_refs.py")
SYNC = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(SYNC)
A, B, C = "a" * 40, "b" * 40, "c" * 40


class SynchronizationTests(unittest.TestCase):
    def test_missing_and_fast_forward_are_the_only_updates(self):
        rows = SYNC.plan({"new": B, "ahead": B, "equal": A}, {"ahead": A, "equal": A}, lambda a, b: (a, b) == (A, B))
        self.assertEqual({r["branch"]: r["status"] for r in rows},
                         {"ahead": "fast_forward", "equal": "identical", "new": "create_missing"})

    def test_divergence_gitlab_work_and_main_are_preserved(self):
        rows = SYNC.plan({"main": B, "diverged": B, "gitlab_ahead": A},
                         {"main": A, "diverged": C, "gitlab_ahead": B, "gitlab_only": C}, lambda a, b: (a, b) == (A, B))
        self.assertEqual({r["status"] for r in rows}, {"main_requires_separate_authorization", "diverged_preserved", "gitlab_ahead_preserved", "gitlab_only_preserved"})
        self.assertEqual(len(SYNC.push_arguments(rows, SYNC.GITLAB)), 4)

    def test_generated_push_is_atomic_without_forcing_or_deleting(self):
        rows = SYNC.plan({"feature/a": B}, {}, lambda a, b: False)
        command = SYNC.push_arguments(rows, SYNC.GITLAB)
        self.assertEqual(command, ["push", "--atomic", "--porcelain", SYNC.GITLAB, B + ":refs/heads/feature/a"])

    def test_concurrent_remote_change_stops_the_plan(self):
        with self.assertRaisesRegex(ValueError, "changed after planning"):
            SYNC.unchanged({"feature/a": A}, {"feature/a": B}, "GitLab")

    def test_inline_credentials_and_other_projects_are_rejected(self):
        for url in ("https://secret@gitlab.com/Ullmann27/Imperathen.git", "https://gitlab.com/other/project.git", "http://gitlab.com/Ullmann27/Imperathen.git"):
            with self.assertRaises(ValueError):
                SYNC.validate_url(url, "gitlab.com")

    def test_forged_update_of_main_is_rejected(self):
        with self.assertRaises(ValueError):
            SYNC.push_arguments([{"branch": "main", "github": B, "status": "fast_forward"}], SYNC.GITLAB)


if __name__ == "__main__":
    unittest.main()
