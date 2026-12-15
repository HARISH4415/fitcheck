#!/usr/bin/env python3
"""Automated tests for persistent per-user recommendation session history."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

import pandas as pd

from exercise_selection import recommend_workout
from session_history import (
    get_user_sessions_path,
    load_user_recommendation_sessions,
)

DATA_DIR = Path(__file__).resolve().parent
AS_OF_DATE = "2026-12-13"


def _make_clean_tmp_env(tmp_dir: Path, clear_users: tuple[str, ...] = ("U001", "U002")) -> None:
    for fname in [
        "exercises.csv",
        "muscle_mapping.csv",
        "user_profiles.csv",
        "workout_history.csv",
        "workout_sets.csv",
        "recovery_checkins.csv",
    ]:
        shutil.copy(DATA_DIR / fname, tmp_dir / fname)
    if clear_users:
        wh = pd.read_csv(tmp_dir / "workout_history.csv")
        ws = pd.read_csv(tmp_dir / "workout_sets.csv")
        wh[~wh["user_id"].isin(clear_users)].to_csv(tmp_dir / "workout_history.csv", index=False)
        ws[~ws["user_id"].isin(clear_users)].to_csv(tmp_dir / "workout_sets.csv", index=False)


class TestRecommendationSessionHistory(unittest.TestCase):
    def test_01_and_02_cold_start_then_second_session_rotation(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir)

            # 1. Missing session-history file works & matches cold-start
            r1 = recommend_workout("U001", {"Chest": 3}, as_of_date=AS_OF_DATE, data_dir=tdir, save_session=True)
            self.assertEqual(r1["status"], "recommended")
            alloc1 = r1["subdivision_allocations"]["final"]["Chest"]
            self.assertEqual(sum(alloc1.values()), 3)

            # 2. Second Chest recommendation considers first Chest session & rotates emphasis
            r2 = recommend_workout("U001", {"Chest": 3}, as_of_date=AS_OF_DATE, data_dir=tdir, save_session=True)
            alloc2 = r2["subdivision_allocations"]["final"]["Chest"]
            self.assertEqual(sum(alloc2.values()), 3)
            # Cold-start allocated 1 each (Mid/Upper/Lower); if any subdivision got >1 or different order,
            # verify at least session history was persisted and read.
            sessions, _ = load_user_recommendation_sessions(tdir, "U001")
            self.assertEqual(len(sessions), 2)

            # Also verify when Session 1 heavily emphasized Upper chest (2) + Mid chest (1), Session 2 shifts away from Upper chest
            tdir2 = Path(tmp) / "rot"
            tdir2.mkdir()
            _make_clean_tmp_env(tdir2)
            # Save a custom Session 1 with Upper chest: 2, Mid chest: 1
            r_custom = recommend_workout("U001", {"Chest": 3}, as_of_date=AS_OF_DATE, data_dir=tdir2, save_session=False)
            r_custom["subdivision_allocations"]["final"]["Chest"] = {"Upper chest": 2, "Mid chest": 1}
            from session_history import save_recommendation_session
            save_recommendation_session(tdir2, r_custom)

            r_next = recommend_workout("U001", {"Chest": 3}, as_of_date=AS_OF_DATE, data_dir=tdir2, save_session=True)
            alloc_next = r_next["subdivision_allocations"]["final"]["Chest"]
            self.assertEqual(alloc_next.get("Mid chest", 0), 2)
            self.assertEqual(alloc_next.get("Lower chest", 0), 1)
            self.assertEqual(alloc_next.get("Upper chest", 0), 0)

    def test_03_and_04_independent_muscle_histories_and_non_adjacent_retrieval(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir)

            # Session 1: Chest: 3
            s1 = recommend_workout("U001", {"Chest": 3}, as_of_date=AS_OF_DATE, data_dir=tdir, save_session=True)
            # Session 2: Back: 2 (Chest not selected)
            s2_back_baseline = recommend_workout("U001", {"Back": 2}, as_of_date=AS_OF_DATE, data_dir=tdir, save_session=False)
            s2 = recommend_workout("U001", {"Back": 2}, as_of_date=AS_OF_DATE, data_dir=tdir, save_session=True)
            # Back was unaffected by Session 1 (Chest)
            self.assertEqual(s2["subdivision_allocations"]["final"]["Back"], s2_back_baseline["subdivision_allocations"]["final"]["Back"])

            # Session 3: Chest: 3 -> must still retrieve Session 1 (Chest), not Session 2 (Back)
            from session_history import extract_subdivision_recommendation_history
            sessions, _ = load_user_recommendation_sessions(tdir, "U001")
            self.assertEqual(len(sessions), 2)
            chest_hist = extract_subdivision_recommendation_history(sessions, "Chest")
            self.assertEqual(chest_hist["Mid chest"]["prev_rec_slots"], s1["subdivision_allocations"]["final"]["Chest"].get("Mid chest", 0))

    def test_05_and_06_append_only_multiple_sessions_and_user_isolation(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir)

            # Save 3 sessions for U001
            recommend_workout("U001", {"Chest": 2}, as_of_date=AS_OF_DATE, data_dir=tdir, save_session=True)
            recommend_workout("U001", {"Back": 2}, as_of_date=AS_OF_DATE, data_dir=tdir, save_session=True)
            recommend_workout("U001", {"Chest": 2}, as_of_date=AS_OF_DATE, data_dir=tdir, save_session=True)

            u1_sessions, _ = load_user_recommendation_sessions(tdir, "U001")
            self.assertEqual(len(u1_sessions), 3)
            self.assertEqual(len({s["session_id"] for s in u1_sessions}), 3)

            # U002 has zero sessions and must be completely unaffected by U001
            u2_sessions, _ = load_user_recommendation_sessions(tdir, "U002")
            self.assertEqual(len(u2_sessions), 0)
            u2_rec = recommend_workout("U002", {"Chest": 3}, as_of_date=AS_OF_DATE, data_dir=tdir, save_session=False)
            self.assertEqual(u2_rec["subdivision_allocations"]["final"]["Chest"], {"Mid chest": 1, "Upper chest": 1, "Lower chest": 1})

    def test_07_and_08_no_effect_on_actual_volume_or_recovery(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, clear_users=())  # Keep U001's real synthetic history

            before = recommend_workout("U001", {"Chest": 3}, as_of_date=AS_OF_DATE, data_dir=tdir, save_session=False)
            # Generate & save 3 recommendations
            for _ in range(3):
                recommend_workout("U001", {"Chest": 3}, as_of_date=AS_OF_DATE, data_dir=tdir, save_session=True)
            after = recommend_workout("U001", {"Chest": 3}, as_of_date=AS_OF_DATE, data_dir=tdir, save_session=False)

            self.assertEqual(
                before["metadata"]["weekly_broad_existing_sets"]["Chest"],
                after["metadata"]["weekly_broad_existing_sets"]["Chest"],
            )
            self.assertEqual(
                before["recovery_advisories"]["readiness_summary"]["Chest"],
                after["recovery_advisories"]["readiness_summary"]["Chest"],
            )

    def test_09_10_11_malformed_records_and_duplicate_request_prevention(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir)

            # Save with request_id; retrying same request_id must NOT duplicate
            r1 = recommend_workout("U001", {"Chest": 2}, as_of_date=AS_OF_DATE, data_dir=tdir, save_session=True, request_id="REQ-001")
            r2 = recommend_workout("U001", {"Chest": 2}, as_of_date=AS_OF_DATE, data_dir=tdir, save_session=True, request_id="REQ-001")
            self.assertEqual(r1["session_id"], r2["session_id"])

            sess_path = get_user_sessions_path(tdir, "U001")
            # Append a malformed JSON line and a wrong-user record
            with sess_path.open("a", encoding="utf-8") as fh:
                fh.write("{corrupted json\n")
                fh.write('{"session_id":"X","user_id":"U999","recommendation_date":"2026-12-13","selected_muscles":["Chest"],"subdivision_allocations":{},"status":"recommended"}\n')

            sessions, warns = load_user_recommendation_sessions(tdir, "U001")
            self.assertEqual(len(sessions), 1)
            self.assertEqual(sessions[0]["session_id"], r1["session_id"])
            self.assertTrue(any("malformed" in w for w in warns))

    def test_12_cli_saves_session_on_success_and_skips_on_error(self) -> None:
        script = str(DATA_DIR / "exercise_selection.py")
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir)

            # Invalid CLI request must not create sessions.jsonl
            p_bad = subprocess.run(
                [sys.executable, script, "--user-id", "U001", "--as-of-date", AS_OF_DATE, "--muscles", "Chest:0", "--data-dir", str(tdir)],
                capture_output=True, text=True,
            )
            self.assertEqual(p_bad.returncode, 1)
            self.assertFalse(get_user_sessions_path(tdir, "U001").exists())

            # Valid CLI request saves session and prints session ID & path
            p_ok = subprocess.run(
                [sys.executable, script, "--user-id", "U001", "--as-of-date", AS_OF_DATE, "--muscles", "Chest:3", "--data-dir", str(tdir), "--output", "cli_out.csv"],
                capture_output=True, text=True,
            )
            self.assertEqual(p_ok.returncode, 0)
            self.assertIn("Saved session REC-U001-", p_ok.stdout)
            self.assertTrue(get_user_sessions_path(tdir, "U001").exists())


if __name__ == "__main__":
    unittest.main(verbosity=2)
