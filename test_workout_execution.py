#!/usr/bin/env python3
"""Automated tests for Step 6: Offline Workout Execution and Tracking."""
from datetime import datetime, timedelta
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

import pandas as pd

from workout_execution import (
    EXERCISES_FILE,
    SESSIONS_FILE,
    SETS_FILE,
    abandon_workout,
    finish_workout,
    get_workout_progress,
    log_set,
    pause_workout,
    resume_workout,
    skip_exercise,
    skip_set,
    start_workout,
)

DATA_DIR = Path(__file__).resolve().parent
AS_OF_DATE = "2026-12-13"


class TestWorkoutExecution(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.tmp_dir = Path(self.tmp.name)
        for fname in [
            "exercises.csv",
            "user_profiles.csv",
            "workout_history.csv",
            "workout_sets.csv",
            "today_workout_recommendations.csv",
        ]:
            shutil.copy(DATA_DIR / fname, self.tmp_dir / fname)

    def tearDown(self) -> None:
        self.tmp.cleanup()

    def test_start_and_full_completion(self) -> None:
        t0 = datetime(2026, 12, 13, 10, 0, 0)
        prog = start_workout("U001", AS_OF_DATE, self.tmp_dir, now=t0)
        sid = prog["session"]["session_id"]
        self.assertTrue(sid.startswith("ACT-S"))
        self.assertEqual(prog["session"]["status"], "IN_PROGRESS")
        self.assertEqual(prog["summary"]["total_sets"], 5)  # EX001 (3) + EX062 (2)

        # Log all 5 sets
        for snum in [1, 2, 3]:
            log_set(sid, "EX001", snum, 10, 60.0, 8.0, self.tmp_dir)
        for snum in [1, 2]:
            log_set(sid, "EX062", snum, 12, 25.0, 8.5, self.tmp_dir)

        t1 = t0 + timedelta(minutes=32)
        done = finish_workout(sid, self.tmp_dir, now=t1)
        self.assertEqual(done["session"]["status"], "COMPLETED")
        self.assertEqual(float(done["session"]["duration_minutes"]), 32.0)
        self.assertEqual(done["summary"]["completed_sets"], 5)
        self.assertTrue(all(st == "COMPLETED" for st in done["exercises"]["status"]))

    def test_partial_completion_with_skipped_sets_and_exercise(self) -> None:
        t0 = datetime(2026, 12, 13, 11, 0, 0)
        prog = start_workout("U001", AS_OF_DATE, self.tmp_dir, now=t0)
        sid = prog["session"]["session_id"]

        log_set(sid, "EX001", 1, 10, 60.0, 7.5, self.tmp_dir)
        skip_set(sid, "EX001", 2, self.tmp_dir)
        skip_exercise(sid, "EX062", self.tmp_dir)

        done = finish_workout(sid, self.tmp_dir, now=t0 + timedelta(minutes=15))
        self.assertEqual(done["session"]["status"], "PARTIALLY_COMPLETED")
        self.assertEqual(done["summary"]["completed_sets"], 1)
        self.assertEqual(done["summary"]["skipped_sets"], 3)
        self.assertEqual(done["summary"]["planned_sets_remaining"], 1)

        ex_statuses = dict(zip(done["exercises"]["exercise_id"], done["exercises"]["status"]))
        self.assertEqual(ex_statuses["EX001"], "PARTIALLY_COMPLETED")
        self.assertEqual(ex_statuses["EX062"], "SKIPPED")

    def test_pause_and_resume_excludes_paused_duration(self) -> None:
        t0 = datetime(2026, 12, 13, 12, 0, 0)
        sid = start_workout("U001", AS_OF_DATE, self.tmp_dir, now=t0)["session"]["session_id"]
        log_set(sid, "EX001", 1, 10, 60.0, 8.0, self.tmp_dir)

        pause_workout(sid, self.tmp_dir, now=t0 + timedelta(minutes=10))
        with self.assertRaises(ValueError):
            log_set(sid, "EX001", 2, 10, 60.0, 8.0, self.tmp_dir)

        resume_workout(sid, self.tmp_dir, now=t0 + timedelta(minutes=25))  # 15m paused
        log_set(sid, "EX001", 2, 10, 60.0, 8.0, self.tmp_dir)
        done = finish_workout(sid, self.tmp_dir, now=t0 + timedelta(minutes=35))
        self.assertEqual(done["session"]["status"], "PARTIALLY_COMPLETED")
        self.assertEqual(float(done["session"]["duration_minutes"]), 20.0)

    def test_abandon_workout_never_marked_completed(self) -> None:
        t0 = datetime(2026, 12, 13, 14, 0, 0)
        sid = start_workout("U001", AS_OF_DATE, self.tmp_dir, now=t0)["session"]["session_id"]
        # Finishing with 0 completed sets must fail
        with self.assertRaises(ValueError):
            finish_workout(sid, self.tmp_dir, now=t0 + timedelta(minutes=5))

        ab = abandon_workout(sid, self.tmp_dir, now=t0 + timedelta(minutes=5))
        self.assertEqual(ab["session"]["status"], "ABANDONED")
        with self.assertRaises(ValueError):
            log_set(sid, "EX001", 1, 10, 50.0, 7.0, self.tmp_dir)

    def test_invalid_inputs_and_duplicate_prevention(self) -> None:
        with self.assertRaises(ValueError):
            start_workout("U999", AS_OF_DATE, self.tmp_dir)

        sid = start_workout("U001", AS_OF_DATE, self.tmp_dir)["session"]["session_id"]
        # Duplicate active session blocked
        with self.assertRaises(ValueError):
            start_workout("U001", AS_OF_DATE, self.tmp_dir)

        # Invalid exercise, set_number, reps, weight, rpe
        with self.assertRaises(ValueError):
            log_set(sid, "EX999", 1, 10, 50.0, 7.0, self.tmp_dir)
        with self.assertRaises(ValueError):
            log_set(sid, "EX001", 99, 10, 50.0, 7.0, self.tmp_dir)
        with self.assertRaises(ValueError):
            log_set(sid, "EX001", 1, 0, 50.0, 7.0, self.tmp_dir)
        with self.assertRaises(ValueError):
            log_set(sid, "EX001", 1, 10, -5.0, 7.0, self.tmp_dir)
        with self.assertRaises(ValueError):
            log_set(sid, "EX001", 1, 10, 50.0, 11.0, self.tmp_dir)

        # Duplicate set logging blocked
        log_set(sid, "EX001", 1, 10, 60.0, 8.0, self.tmp_dir)
        with self.assertRaises(ValueError):
            log_set(sid, "EX001", 1, 10, 60.0, 8.0, self.tmp_dir)

    def test_persistence_across_cli_restart_and_synthetic_isolation(self) -> None:
        wh_before = (self.tmp_dir / "workout_history.csv").read_bytes()
        ws_before = (self.tmp_dir / "workout_sets.csv").read_bytes()

        # Run CLI in separate subprocesses to verify disk persistence across restarts
        res_start = subprocess.run(
            [
                sys.executable,
                str(DATA_DIR / "workout_execution.py"),
                "start",
                "--user-id",
                "U001",
                "--as-of-date",
                AS_OF_DATE,
                "--data-dir",
                str(self.tmp_dir),
            ],
            capture_output=True,
            text=True,
            check=True,
        )
        self.assertIn("ACT-S00001", res_start.stdout)

        subprocess.run(
            [
                sys.executable,
                str(DATA_DIR / "workout_execution.py"),
                "log-set",
                "--session-id",
                "ACT-S00001",
                "--exercise-id",
                "EX001",
                "--set-number",
                "1",
                "--reps",
                "10",
                "--weight",
                "62.5",
                "--rpe",
                "8",
                "--data-dir",
                str(self.tmp_dir),
            ],
            capture_output=True,
            text=True,
            check=True,
        )

        prog = get_workout_progress("ACT-S00001", self.tmp_dir)
        self.assertEqual(prog["summary"]["completed_sets"], 1)

        # Verify actual files exist and synthetic files are untouched
        sess_df = pd.read_csv(self.tmp_dir / SESSIONS_FILE)
        self.assertEqual(sess_df.iloc[0]["data_type"], "ACTUAL")
        self.assertTrue((self.tmp_dir / EXERCISES_FILE).exists())
        self.assertTrue((self.tmp_dir / SETS_FILE).exists())
        self.assertEqual(wh_before, (self.tmp_dir / "workout_history.csv").read_bytes())
        self.assertEqual(ws_before, (self.tmp_dir / "workout_sets.csv").read_bytes())


if __name__ == "__main__":
    unittest.main(verbosity=2)
