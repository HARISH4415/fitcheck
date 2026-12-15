#!/usr/bin/env python3
"""Automated tests for Step 5: 3-Stage Subdivision-Based Recommendation Engine."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

import pandas as pd

from exercise_selection import _resolve_cli_user_id, _to_json_safe, parse_muscle_requests, recommend_workout, select_workout

DATA_DIR = Path(__file__).resolve().parent
AS_OF_DATE = "2026-12-13"


def _make_clean_tmp_env(tmp_dir: Path, keep_history: bool = False) -> None:
    for fname in [
        "exercises.csv",
        "muscle_mapping.csv",
        "user_profiles.csv",
        "workout_history.csv",
        "workout_sets.csv",
        "recovery_checkins.csv",
    ]:
        shutil.copy(DATA_DIR / fname, tmp_dir / fname)
    if not keep_history:
        wh = pd.read_csv(tmp_dir / "workout_history.csv")
        ws = pd.read_csv(tmp_dir / "workout_sets.csv")
        wh[wh["user_id"] != "U001"].to_csv(tmp_dir / "workout_history.csv", index=False)
        ws[ws["user_id"] != "U001"].to_csv(tmp_dir / "workout_sets.csv", index=False)


def _add_session(
    tmp_dir: Path, sid: str, date_str: str, exercises_and_sets: list[tuple[str, int]]
) -> None:
    wh = pd.read_csv(tmp_dir / "workout_history.csv")
    ws = pd.read_csv(tmp_dir / "workout_sets.csv")
    ex_df = pd.read_csv(tmp_dir / "exercises.csv").set_index("exercise_id")

    wh = pd.concat(
        [
            wh,
            pd.DataFrame(
                [
                    {
                        "session_id": sid,
                        "user_id": "U001",
                        "session_date": date_str,
                        "session_duration_min": 45,
                        "planned_split": "Upper/Lower",
                        "session_status": "Completed",
                        "data_type": "SYNTHETIC",
                    }
                ]
            ),
        ],
        ignore_index=True,
    )
    rows = []
    idx = len(ws)
    for eid, n_sets in exercises_and_sets:
        ename = ex_df.loc[eid, "exercise_name"]
        for s in range(1, n_sets + 1):
            idx += 1
            rows.append(
                {
                    "set_id": f"SET_T_{idx}",
                    "session_id": sid,
                    "user_id": "U001",
                    "exercise_id": eid,
                    "exercise_name": ename,
                    "set_number": s,
                    "reps": 10,
                    "weight_kg": 40.0,
                    "rpe": 8,
                    "data_type": "SYNTHETIC",
                }
            )
    ws = pd.concat([ws, pd.DataFrame(rows)], ignore_index=True)
    wh.to_csv(tmp_dir / "workout_history.csv", index=False)
    ws.to_csv(tmp_dir / "workout_sets.csv", index=False)


class TestSubdivisionRecommendationEngine(unittest.TestCase):
    def test_01_previous_session_rotation_acceptance_scenario(self) -> None:
        # Upper chest: 2 ex, 6 sets; Mid chest: 1 ex, 3 sets; Lower chest: 0 -> Request Chest: 3
        # Expected: Mid chest: 2, Lower chest: 1, Upper chest: 0
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=False)
            _add_session(tdir, "S_PREV", "2026-12-10", [("EX002", 3), ("EX005", 3), ("EX001", 3)])

            res = select_workout("U001", AS_OF_DATE, {"Chest": 3}, tdir)
            dist = res["metadata"]["allocated_distribution"]["Chest"]
            self.assertEqual(dist.get("Mid chest", 0), 2)
            self.assertEqual(dist.get("Lower chest", 0), 1)
            self.assertEqual(dist.get("Upper chest", 0), 0)

    def test_02_uneven_subdivision_workload(self) -> None:
        # Heavy Side delts recently -> Shoulders: 2 should prioritize Front delts & Rear delts
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=False)
            _add_session(tdir, "S_SH", "2026-12-11", [("EX036", 4), ("EX040", 4)])
            res = select_workout("U001", AS_OF_DATE, {"Shoulders": 2}, tdir)
            dist = res["metadata"]["allocated_distribution"]["Shoulders"]
            self.assertEqual(sum(dist.values()), 2)
            self.assertEqual(dist.get("Side delts", 0), 0)

    def test_03_equal_subdivision_workload(self) -> None:
        # Zero history -> Shoulders: 3 should distribute 1 each across Front, Side, Rear delts
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=False)
            res = select_workout("U001", AS_OF_DATE, {"Shoulders": 3}, tdir)
            dist = res["metadata"]["allocated_distribution"]["Shoulders"]
            self.assertEqual(dist, {"Front delts": 1, "Side delts": 1, "Rear delts": 1})

    def test_04_7d_vs_14d_volume_influence(self) -> None:
        # Upper chest hit heavily 10 days ago (14d window), Mid chest hit 3 days ago (7d window)
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=False)
            _add_session(tdir, "S_14D", "2026-12-03", [("EX002", 4), ("EX005", 4)])  # 8 Upper chest in 14d
            _add_session(tdir, "S_7D", "2026-12-10", [("EX001", 3)])  # 3 Mid chest in prev/7d
            hist = select_workout("U001", AS_OF_DATE, {"Chest": 2}, tdir)["metadata"]["subdivision_history"]["Chest"]
            self.assertEqual(hist["Upper chest"]["vol_14d"], 8.0)
            self.assertEqual(hist["Upper chest"]["vol_7d"], 0.0)
            self.assertEqual(hist["Mid chest"]["vol_7d"], 3.0)

    def test_05_secondary_contribution_and_no_secondary_only_allocation(self) -> None:
        # Rotator cuff is Secondary-only in Shoulders and must never be allocated primary slots
        res = select_workout("U001", AS_OF_DATE, {"Shoulders": 3}, DATA_DIR)
        subs = set(res["recommendations_df"]["target_subdivision"])
        self.assertNotIn("Rotator cuff", subs)

    def test_06_generic_subdivision_handling(self) -> None:
        # Chest (General) (EX008) must not steal regional slots when Upper/Mid/Lower exist
        res = select_workout("U001", AS_OF_DATE, {"Chest": 3}, DATA_DIR)
        subs = set(res["recommendations_df"]["target_subdivision"])
        self.assertNotIn("Chest (General)", subs)

    def test_07_insufficient_exercise_availability_redistribution(self) -> None:
        # With Barbell only, Chest has 3 exercises total (EX001, EX002, EX003). Requesting 5 returns 3 without crashing.
        res = select_workout(
            "U001", AS_OF_DATE, {"Chest": 5}, DATA_DIR, available_equipment=["Barbell"]
        )
        self.assertEqual(len(res["recommendations_df"]), 3)
        self.assertTrue(any("only 3 distinct exercises exist" in w for w in res["metadata"]["warnings"]))

    def test_08_duplicate_exercise_prevention(self) -> None:
        res = select_workout("U001", AS_OF_DATE, {"Chest": 4, "Back": 4, "Triceps": 3}, DATA_DIR)
        df = res["recommendations_df"]
        self.assertEqual(df["exercise_id"].nunique(), len(df))

    def test_09_and_10_multiple_muscles_and_exact_count_preservation(self) -> None:
        res = select_workout("U001", AS_OF_DATE, "Chest:3, Triceps:2", DATA_DIR)
        df = res["recommendations_df"]
        self.assertEqual(len(df[df["target_muscle"] == "Chest"]), 3)
        self.assertEqual(len(df[df["target_muscle"] == "Triceps"]), 2)
        self.assertEqual(parse_muscle_requests("Chest:3, Triceps:2"), {"Chest": 3, "Triceps": 2})

    def test_11_recovery_advisory_without_exclusion(self) -> None:
        # U001 Back has low readiness (~35.3%), yet requested Back:2 is fully honored with advisory warning
        res = select_workout("U001", AS_OF_DATE, {"Back": 2}, DATA_DIR)
        df = res["recommendations_df"]
        self.assertEqual(len(df), 2)
        self.assertTrue(all("Back" in str(w) for w in df["recovery_warning"]))

    def test_12_set_rep_rest_allocation(self) -> None:
        res_str = select_workout("U012", AS_OF_DATE, {"Chest": 2, "Triceps": 2}, DATA_DIR)  # Strength
        res_hyp = select_workout("U001", AS_OF_DATE, {"Chest": 2, "Triceps": 2}, DATA_DIR)  # Hypertrophy
        df_s = res_str["recommendations_df"]
        df_h = res_hyp["recommendations_df"]
        self.assertTrue(all(int(s) >= 2 for s in df_s["suggested_sets"]))
        self.assertTrue(all(int(r) > 0 for r in df_s["rest_duration_sec"]))
        # Strength rests should be >= Hypertrophy rests for compounds
        self.assertGreaterEqual(int(df_s.iloc[0]["rest_duration_sec"]), int(df_h.iloc[0]["rest_duration_sec"]))

    def test_13_compound_vs_isolation_and_rest_duration_fly_vs_bench(self) -> None:
        res = select_workout("U001", AS_OF_DATE, {"Chest": 4}, DATA_DIR)
        df = res["recommendations_df"].set_index("exercise_id")
        # Any selected fly (EX006/EX007/EX009/EX010/EX011) must be Isolation with 75s rest
        # Any selected bench press (EX001/EX002/EX003/EX004/EX005) must be Compound with 120s rest
        for eid, row in df.iterrows():
            if "Fly" in row["exercise_name"]:
                self.assertEqual(row["movement_type"], "Isolation")
                self.assertEqual(int(row["rest_duration_sec"]), 75)
            elif "Press" in row["exercise_name"]:
                self.assertEqual(row["movement_type"], "Compound")
                self.assertEqual(int(row["rest_duration_sec"]), 120)

        # Invalid movement_type in exercises.csv must raise ValueError
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=True)
            ex_df = pd.read_csv(tdir / "exercises.csv")
            ex_df.loc[ex_df["exercise_id"] == "EX001", "movement_type"] = "InvalidType"
            ex_df.to_csv(tdir / "exercises.csv", index=False)
            with self.assertRaises(ValueError):
                select_workout("U001", AS_OF_DATE, {"Chest": 1}, tdir)

    def test_14_unique_availability_multi_subdivision_and_fallback_metadata(self) -> None:
        # Back has 15 unique primary exercises (EX008, EX013-024, EX034, EX043), even though sub_exercise_counts sum to >20.
        # Requesting Back: 18 must deliver exactly 15 unique exercises and warn honestly.
        res = select_workout("U001", AS_OF_DATE, {"Back": 18}, DATA_DIR)
        meta = res["metadata"]
        df = res["recommendations_df"]
        self.assertEqual(meta["requested_counts"]["Back"], 18)
        self.assertEqual(meta["delivered_counts"]["Back"], 15)
        self.assertEqual(len(df), 15)
        self.assertEqual(df["exercise_id"].nunique(), 15)
        self.assertEqual(sum(meta["final_allocation"]["Back"].values()), 15)
        self.assertTrue(any("only 15 distinct exercises exist" in w for w in meta["warnings"]))

    def test_15_non_overlapping_history_and_secondary_effective_sets(self) -> None:
        # Check non-overlapping periods and secondary effective-set accumulation (Bench Press -> Triceps 0.5x)
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=False)
            _add_session(tdir, "S_OLD", "2026-12-01", [("EX002", 4)])  # 8-14d window
            _add_session(tdir, "S_MID", "2026-12-08", [("EX005", 2)])  # recent 7d excl prev
            _add_session(tdir, "S_PRV", "2026-12-12", [("EX001", 3)])  # prev session

            res = select_workout("U001", AS_OF_DATE, {"Chest": 2}, tdir)
            st_upper = res["metadata"]["subdivision_history"]["Chest"]["Upper chest"]
            self.assertEqual(st_upper["prev_eff_sets"], 0.0)
            self.assertEqual(st_upper["recent_7d_excl_prev"], 2.0)
            self.assertEqual(st_upper["prior_8_to_14d_excl_prev"], 4.0)
            self.assertEqual(st_upper["vol_7d"], 2.0)
            self.assertEqual(st_upper["vol_14d"], 6.0)

            # Verify secondary effective sets (e.g. Triceps / Shoulders) from Chest compounds
            df = res["recommendations_df"]
            expected_tri = 0.0
            for _, r in df.iterrows():
                if "Triceps" in str(r["secondary_muscles"]):
                    expected_tri += 0.5 * float(r["suggested_sets"])
            if expected_tri > 0:
                self.assertAlmostEqual(
                    res["metadata"]["today_broad_effective_sets"].get("Triceps", 0.0),
                    expected_tri,
                    places=2,
                )

    def test_16_different_subdivisions_different_sessions(self) -> None:
        # Upper chest trained 4 days ago, Mid chest trained 1 day ago (most recent Chest session)
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=False)
            _add_session(tdir, "S_A", "2026-12-09", [("EX002", 4)])  # Upper chest
            _add_session(tdir, "S_B", "2026-12-12", [("EX001", 3)])  # Mid chest (most recent)
            res = select_workout("U001", AS_OF_DATE, {"Chest": 2}, tdir)
            pm = res["metadata"]["previous_sessions"]["Chest"]
            self.assertEqual(pm["prev_session_id"], "S_B")
            self.assertEqual(pm["prev_session_date"], "2026-12-12")
            self.assertEqual(pm["prev_broad_eff_sets"], 3.0)
            st_mid = res["metadata"]["subdivision_history"]["Chest"]["Mid chest"]
            st_up = res["metadata"]["subdivision_history"]["Chest"]["Upper chest"]
            self.assertEqual(st_mid["prev_eff_sets"], 3.0)
            self.assertEqual(st_up["prev_eff_sets"], 0.0)

    def test_17_overlapping_exercise_pools_unique_feasibility(self) -> None:
        # With Barbell only, Back has 4 unique primary exercises (EX013, EX014, EX015, EX034) where
        # EX013 and EX014 map to BOTH Lats and Upper back. Requesting Back: 5 must deliver 4 distinct IDs.
        res = select_workout(
            "U001", AS_OF_DATE, {"Back": 5}, DATA_DIR, available_equipment=["Barbell"]
        )
        df = res["recommendations_df"]
        self.assertEqual(res["metadata"]["requested_counts"]["Back"], 5)
        self.assertEqual(res["metadata"]["delivered_counts"]["Back"], 4)
        self.assertEqual(df["exercise_id"].nunique(), 4)

    def test_18_high_broad_volume_with_neglected_subdivision(self) -> None:
        # Chest broad 7d volume = 12.0 (all Mid chest), Upper & Lower chest = 0.0 -> neglected subdivisions
        # still get Stage A priority, Stage C trims sets to 2, and broad_vs_subdivision_notes explains why.
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=False)
            _add_session(tdir, "S_HIGH", "2026-12-11", [("EX001", 4), ("EX004", 4), ("EX012", 4)])
            res = select_workout("U001", AS_OF_DATE, {"Chest": 2}, tdir)
            df = res["recommendations_df"]
            self.assertEqual(set(df["target_subdivision"]), {"Upper chest", "Lower chest"})
            self.assertEqual(int(df.iloc[0]["suggested_sets"]), 2)
            self.assertTrue(len(res["metadata"]["broad_vs_subdivision_notes"]) > 0)

    def test_19_duration_calculation_working_sets_and_transitions(self) -> None:
        # Verify exact formula: (sets * 45s + (sets - 1) * rest_sec + 90s) / 60.0
        # Also verify engine does NOT add filler exercises to reach target_duration (45m).
        res = select_workout("U001", AS_OF_DATE, {"Chest": 1}, DATA_DIR)
        df = res["recommendations_df"]
        self.assertEqual(len(df), 1)  # Never adds filler exercises
        row = df.iloc[0]
        sets_n = int(row["suggested_sets"])
        rest_s = int(row["rest_duration_sec"])
        expected_min = round((sets_n * 45 + max(0, sets_n - 1) * rest_s + 90) / 60.0, 1)
        self.assertAlmostEqual(float(row["estimated_duration_min"]), expected_min, places=1)
        self.assertIn("excludes general warm-up and optional warm-up sets", res["report_text"])

    def test_20_bipartite_matching_where_greedy_fails_and_reassignment(self) -> None:
        # Counterexample where greedy lowest-overlap-degree-first fails:
        # Alpha has {EX_1, EX_2} (both degree 2); Beta has {EX_1}; Gamma has {EX_2}.
        # Alpha (0 prev) and Beta (1 prev) outscore Gamma (4 prev).
        # Greedy picks EX_1 for Alpha and starves Beta. Exact bipartite matching succeeds:
        # Stage A allocates Alpha:1, Beta:1; Stage B assigns Alpha->EX_2 and Beta->EX_1.
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=False)
            ex_df = pd.DataFrame(
                [
                    {"exercise_id": "EX_1", "category": "Chest", "equipment": "Dumbbell", "exercise_name": "Ex One", "primary_muscles": "Chest", "secondary_muscles": "", "suggested_sets": "3", "suggested_reps_or_duration": "8-12", "source_notes": "", "movement_type": "Compound"},
                    {"exercise_id": "EX_2", "category": "Chest", "equipment": "Dumbbell", "exercise_name": "Ex Two", "primary_muscles": "Chest", "secondary_muscles": "", "suggested_sets": "3", "suggested_reps_or_duration": "8-12", "source_notes": "", "movement_type": "Compound"},
                ]
            )
            mm_df = pd.DataFrame(
                [
                    {"exercise_id": "EX_1", "exercise_name": "Ex One", "muscle_group": "Chest", "involvement": "Primary", "source_muscle_term": "Alpha", "mapping_weight": 1.0, "mapping_note": "", "muscle_detail": "Alpha"},
                    {"exercise_id": "EX_1", "exercise_name": "Ex One", "muscle_group": "Chest", "involvement": "Primary", "source_muscle_term": "Beta", "mapping_weight": 1.0, "mapping_note": "", "muscle_detail": "Beta"},
                    {"exercise_id": "EX_2", "exercise_name": "Ex Two", "muscle_group": "Chest", "involvement": "Primary", "source_muscle_term": "Alpha", "mapping_weight": 1.0, "mapping_note": "", "muscle_detail": "Alpha"},
                    {"exercise_id": "EX_2", "exercise_name": "Ex Two", "muscle_group": "Chest", "involvement": "Primary", "source_muscle_term": "Gamma", "mapping_weight": 1.0, "mapping_note": "", "muscle_detail": "Gamma"},
                ]
            )
            ex_df.to_csv(tdir / "exercises.csv", index=False)
            mm_df.to_csv(tdir / "muscle_mapping.csv", index=False)

            res = select_workout("U001", AS_OF_DATE, {"Chest": 2}, tdir)
            df = res["recommendations_df"]
            self.assertEqual(len(df), 2)
            self.assertEqual(df["exercise_id"].nunique(), 2)
            # Both Alpha and Beta/Gamma must be feasible and delivered without duplicate IDs
            self.assertEqual(res["metadata"]["delivered_counts"]["Chest"], 2)

    def test_21_future_dated_sessions_excluded_from_history(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=False)
            _add_session(tdir, "S_PAST", "2026-12-10", [("EX001", 3)])
            _add_session(tdir, "S_FUTURE", "2026-12-20", [("EX002", 4)])  # After as_of_date

            res = select_workout("U001", AS_OF_DATE, {"Chest": 2}, tdir)
            pm = res["metadata"]["previous_sessions"]["Chest"]
            self.assertEqual(pm["prev_session_id"], "S_PAST")
            self.assertEqual(pm["prev_session_date"], "2026-12-10")
            self.assertEqual(res["metadata"]["subdivision_history"]["Chest"]["Upper chest"]["vol_14d"], 0.0)

    def test_22_goal_rep_ranges_and_experience_sets(self) -> None:
        # U015: Beginner, Strength; U006: Advanced, Muscle hypertrophy; U003: Beginner, General fitness
        r_str = select_workout("U015", AS_OF_DATE, {"Chest": 2}, DATA_DIR)["recommendations_df"]
        r_hyp = select_workout("U006", AS_OF_DATE, {"Chest": 2}, DATA_DIR)["recommendations_df"]
        r_gen = select_workout("U003", AS_OF_DATE, {"Chest": 2}, DATA_DIR)["recommendations_df"]
        self.assertTrue(any(r in {"5-8", "8-10"} for r in r_str["suggested_reps"]))
        self.assertTrue(any(r in {"8-12", "10-15", "12-15"} for r in r_hyp["suggested_reps"]))
        self.assertTrue(any(r in {"8-12", "10-15", "12-15"} for r in r_gen["suggested_reps"]))
        self.assertLessEqual(int(r_str["suggested_sets"].max()), 3)
        self.assertGreaterEqual(int(r_hyp["suggested_sets"].max()), 3)

    def test_23_cli_validation_and_user_id_required(self) -> None:
        script = str(DATA_DIR / "exercise_selection.py")

        # 1. Valid command with explicit --user-id works (using temp output)
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=True)
            out_csv = tdir / "valid_out.csv"
            p_ok = subprocess.run(
                [sys.executable, script, "--user-id", "U001", "--as-of-date", AS_OF_DATE, "--muscles", "Chest:2", "--data-dir", str(tdir), "--output", "valid_out.csv"],
                capture_output=True, text=True,
            )
            self.assertEqual(p_ok.returncode, 0)
            self.assertTrue(out_csv.exists())

            # 2-5. Invalid muscle / zero / negative / malformed counts: non-zero exit, no traceback, output untouched
            before_bytes = out_csv.read_bytes()
            invalid_cases = [
                (["--user-id", "U001", "--muscles", "Chest:2", "Banana:1"], "Invalid muscle group"),
                (["--user-id", "U001", "--muscles", "Chest:0"], "must be >= 1"),
                (["--user-id", "U001", "--muscles", "Chest:-2"], "must be >= 1"),
                (["--user-id", "U001", "--muscles", "Chest:abc"], "must be an integer"),
            ]
            for extra_args, expected_msg in invalid_cases:
                p_bad = subprocess.run(
                    [sys.executable, script, "--as-of-date", AS_OF_DATE, "--data-dir", str(tdir), "--output", "valid_out.csv", *extra_args],
                    capture_output=True, text=True,
                )
                self.assertEqual(p_bad.returncode, 1)
                self.assertNotIn("Traceback", p_bad.stderr)
                self.assertIn(expected_msg, p_bad.stderr)
                self.assertEqual(p_bad.stdout.strip(), "")
                self.assertEqual(out_csv.read_bytes(), before_bytes)

            # 6. Missing --user-id (and no gymcore_config.json in tdir) rejected by argparse and production CSV untouched
            prod_csv = DATA_DIR / "today_workout_recommendations.csv"
            prod_before = prod_csv.read_bytes()
            p_missing = subprocess.run(
                [sys.executable, script, "--as-of-date", AS_OF_DATE, "--muscles", "Chest:2", "--data-dir", str(tdir), "--output", "valid_out.csv"],
                capture_output=True, text=True,
            )
            self.assertNotEqual(p_missing.returncode, 0)
            self.assertNotIn("Traceback", p_missing.stderr)
            self.assertIn("--user-id", p_missing.stderr)
            self.assertEqual(p_missing.stdout.strip(), "")
            self.assertEqual(out_csv.read_bytes(), before_bytes)
            self.assertEqual(prod_csv.read_bytes(), prod_before)

    def test_24_interactive_cli_flows_and_cancellation(self) -> None:
        script = str(DATA_DIR / "exercise_selection.py")
        prod_csv = DATA_DIR / "today_workout_recommendations.csv"
        prod_before = prod_csv.read_bytes()

        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=True)
            (tdir / "gymcore_config.json").write_text('{"active_user_id": "U001"}', encoding="utf-8")

            # A) U001 via config, Chest:3, Triceps:2 (no User ID prompt)
            stdin_a = "2\nchest\n3\ntriceps\n2\ny\n"
            p_a = subprocess.run(
                [sys.executable, script, "--as-of-date", AS_OF_DATE, "--data-dir", str(tdir), "--output", "out_a.csv"],
                input=stdin_a, capture_output=True, text=True,
            )
            self.assertEqual(p_a.returncode, 0)
            self.assertNotIn("Enter User ID:", p_a.stdout)
            df_a = pd.read_csv(tdir / "out_a.csv")
            self.assertEqual(len(df_a), 5)
            self.assertEqual(df_a["exercise_id"].nunique(), 5)

            # B) U001 via config, Chest:3 with invalid muscle/count retries (bad muscle, duplicate muscle, 0, -2, abc)
            stdin_b = "0\n2\nBanana\nChest\n0\n-2\nabc\n2\nChest\nTriceps\n1\ny\n"
            p_b = subprocess.run(
                [sys.executable, script, "--as-of-date", AS_OF_DATE, "--data-dir", str(tdir), "--output", "out_b.csv"],
                input=stdin_b, capture_output=True, text=True,
            )
            self.assertEqual(p_b.returncode, 0)
            self.assertIn("Unknown muscle group", p_b.stdout)
            self.assertIn("already been selected", p_b.stdout)
            self.assertIn("must be at least 1", p_b.stdout)
            self.assertIn("must be an integer", p_b.stdout)
            df_b = pd.read_csv(tdir / "out_b.csv")
            self.assertEqual(len(df_b), 3)
            self.assertEqual(df_b["exercise_id"].nunique(), 3)

            # C) User cancellation (N -> E): no CSV created
            stdin_c = "1\nChest\n3\nn\ne\n"
            p_c = subprocess.run(
                [sys.executable, script, "--as-of-date", AS_OF_DATE, "--data-dir", str(tdir), "--output", "out_c.csv"],
                input=stdin_c, capture_output=True, text=True,
            )
            self.assertEqual(p_c.returncode, 0)
            self.assertIn("Workout generation cancelled.", p_c.stdout)
            self.assertFalse((tdir / "out_c.csv").exists())

        # Production CSV must remain untouched
        self.assertEqual(prod_csv.read_bytes(), prod_before)

    def test_25_numeric_muscle_selection_and_display_modes(self) -> None:
        script = str(DATA_DIR / "exercise_selection.py")
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=True)
            (tdir / "gymcore_config.json").write_text('{"active_user_id": "U001"}', encoding="utf-8")

            # 1. Numeric selection with invalid number (0, 9), duplicate (1 then 1), and valid 1 (Chest) + 5 (Triceps)
            stdin_num = "2\n0\n9\n1\n3\n1\n5\n2\ny\n"
            p_norm = subprocess.run(
                [sys.executable, script, "--as-of-date", AS_OF_DATE, "--data-dir", str(tdir), "--output", "norm.csv"],
                input=stdin_num, capture_output=True, text=True,
            )
            self.assertEqual(p_norm.returncode, 0)
            self.assertIn("Invalid muscle number", p_norm.stdout)
            self.assertIn("already been selected", p_norm.stdout)
            # Normal mode checks
            self.assertIn("GYMCORE WORKOUT PLAN", p_norm.stdout)
            self.assertIn("Chest: 3/3 exercises", p_norm.stdout)
            self.assertIn("Triceps: 2/2 exercises", p_norm.stdout)
            self.assertIn("Estimated Duration:", p_norm.stdout)
            self.assertNotIn("SUBDIVISION WORKLOAD HISTORY & ALLOCATION TRACE", p_norm.stdout)

            # 2. Verbose mode checks (clear session history so both modes run from identical state)
            shutil.rmtree(tdir / "gymcore_sessions", ignore_errors=True)
            p_verb = subprocess.run(
                [sys.executable, script, "--user-id", "U001", "--as-of-date", AS_OF_DATE, "--muscles", "Chest:3", "Triceps:2", "--data-dir", str(tdir), "--output", "verb.csv", "--verbose"],
                capture_output=True, text=True,
            )
            self.assertEqual(p_verb.returncode, 0)
            self.assertIn("SUBDIVISION WORKLOAD HISTORY & ALLOCATION TRACE", p_verb.stdout)
            self.assertIn("InitNeed:", p_verb.stdout)

            # Both modes must produce identical CSV output
            pd.testing.assert_frame_equal(
                pd.read_csv(tdir / "norm.csv"),
                pd.read_csv(tdir / "verb.csv"),
            )

    def test_26_recommend_workout_interface_and_user_isolation(self) -> None:
        # 1. Callable without terminal input (monkeypatch builtins.input to fail if called)
        import builtins
        orig_input = builtins.input
        def _forbid_input(*args, **kwargs):
            raise AssertionError("recommend_workout must never call input()")
        builtins.input = _forbid_input
        try:
            res = recommend_workout("U001", {"Chest": 3, "Triceps": 2}, as_of_date=AS_OF_DATE, data_dir=DATA_DIR)
        finally:
            builtins.input = orig_input

        for key in [
            "user_id",
            "as_of_date",
            "user_profile",
            "requested_counts",
            "delivered_counts",
            "subdivision_allocations",
            "recommended_exercises",
            "estimated_duration_min",
            "recovery_advisories",
            "availability_warnings",
            "warnings",
            "metadata",
        ]:
            self.assertIn(key, res)
        self.assertEqual(res["user_id"], "U001")
        self.assertEqual(res["delivered_counts"], {"Chest": 3, "Triceps": 2})
        self.assertEqual(len(res["recommended_exercises"]), 5)

        # 2. User A's history cannot influence User B's recommendations
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=False)
            # Clear U002 history as well so U002 is cold-start
            wh = pd.read_csv(tdir / "workout_history.csv")
            ws = pd.read_csv(tdir / "workout_sets.csv")
            wh[wh["user_id"] != "U002"].to_csv(tdir / "workout_history.csv", index=False)
            ws[ws["user_id"] != "U002"].to_csv(tdir / "workout_sets.csv", index=False)

            res_u2_before = recommend_workout("U002", {"Chest": 3}, as_of_date=AS_OF_DATE, data_dir=tdir)

            # Now inject heavy U001 Chest history & soreness check-in
            _add_session(tdir, "S_U1_HEAVY", "2026-12-12", [("EX002", 8), ("EX005", 8), ("EX001", 8)])
            res_u2_after = recommend_workout("U002", {"Chest": 3}, as_of_date=AS_OF_DATE, data_dir=tdir)

            self.assertEqual(res_u2_before["recommended_exercises"], res_u2_after["recommended_exercises"])
            self.assertEqual(res_u2_before["subdivision_allocations"], res_u2_after["subdivision_allocations"])
            self.assertEqual(res_u2_before["recovery_advisories"], res_u2_after["recovery_advisories"])

        # 3. Invalid or empty user_id raises ValueError (never defaults to U001)
        with self.assertRaises(ValueError):
            recommend_workout("", {"Chest": 2}, as_of_date=AS_OF_DATE, data_dir=DATA_DIR)
        with self.assertRaises(ValueError):
            recommend_workout("U999", {"Chest": 2}, as_of_date=AS_OF_DATE, data_dir=DATA_DIR)

    def test_27_recommend_workout_strict_json_and_sanitization(self) -> None:
        import json
        import numpy as np

        res = recommend_workout("U001", {"Chest": 3, "Triceps": 2}, as_of_date=AS_OF_DATE, data_dir=DATA_DIR)
        self.assertNotIn("recommendations_df", res)
        self.assertIsInstance(res["recommended_exercises"], list)
        self.assertTrue(all(isinstance(ex, dict) for ex in res["recommended_exercises"]))

        # Recursive check: no DataFrame, Series, or NumPy scalar types anywhere
        def _assert_json_native(obj, path="root"):
            if isinstance(obj, dict):
                for k, v in obj.items():
                    self.assertIs(type(k), str, f"Non-str key at {path}")
                    _assert_json_native(v, f"{path}.{k}")
            elif isinstance(obj, list):
                for idx, v in enumerate(obj):
                    _assert_json_native(v, f"{path}[{idx}]")
            elif obj is not None:
                self.assertIn(type(obj), (str, int, float, bool), f"Non-native {type(obj)} at {path}")
                self.assertNotIsInstance(obj, (pd.DataFrame, pd.Series, np.generic))

        _assert_json_native(res)
        dumped = json.dumps(res, allow_nan=False)
        self.assertGreater(len(dumped), 100)

        # Missing profile values (e.g. NaN in optional column) become JSON null (None)
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=True)
            up = pd.read_csv(tdir / "user_profiles.csv")
            up["optional_note"] = float("nan")
            up.to_csv(tdir / "user_profiles.csv", index=False)

            res_nan = recommend_workout("U001", {"Chest": 2}, as_of_date=AS_OF_DATE, data_dir=tdir)
            self.assertIsNone(res_nan["user_profile"]["optional_note"])
            parsed = json.loads(json.dumps(res_nan, allow_nan=False))
            self.assertIsNone(parsed["user_profile"]["optional_note"])

        # Unsupported arbitrary objects raise TypeError instead of silent stringification
        class _Unsupported:
            pass
        with self.assertRaises(TypeError):
            _to_json_safe({"bad": _Unsupported()})

    def test_28_active_user_config_override_and_errors(self) -> None:
        script = str(DATA_DIR / "exercise_selection.py")
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=True)

            # 1. Missing configuration and missing --user-id -> clear error, no interactive prompt
            p_missing = subprocess.run(
                [sys.executable, script, "--as-of-date", AS_OF_DATE, "--data-dir", str(tdir)],
                input="", capture_output=True, text=True,
            )
            self.assertEqual(p_missing.returncode, 1)
            self.assertNotIn("Traceback", p_missing.stderr)
            self.assertNotIn("Enter User ID:", p_missing.stdout)
            self.assertIn("gymcore_config.json", p_missing.stderr)

            # 2. Invalid configured user ID -> clear validation error, no interactive prompt
            (tdir / "gymcore_config.json").write_text('{"active_user_id": "U999"}', encoding="utf-8")
            p_invalid = subprocess.run(
                [sys.executable, script, "--as-of-date", AS_OF_DATE, "--data-dir", str(tdir)],
                input="", capture_output=True, text=True,
            )
            self.assertEqual(p_invalid.returncode, 1)
            self.assertNotIn("Traceback", p_invalid.stderr)
            self.assertNotIn("Enter User ID:", p_invalid.stdout)
            self.assertIn("U999", p_invalid.stderr)

            # 3. Valid configured user ID (U001) + explicit --user-id override (U004)
            (tdir / "gymcore_config.json").write_text('{"active_user_id": "U001"}', encoding="utf-8")
            p_override = subprocess.run(
                [sys.executable, script, "--user-id", "U004", "--as-of-date", AS_OF_DATE, "--data-dir", str(tdir), "--output", "u004.csv"],
                input="1\nChest\n2\ny\n", capture_output=True, text=True,
            )
            self.assertEqual(p_override.returncode, 0)
            self.assertIn("Active User: U004", p_override.stdout)
            df_u4 = pd.read_csv(tdir / "u004.csv")
            self.assertTrue((df_u4["user_id"] == "U004").all())

    def test_29_config_utf8_and_utf8_bom(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            _make_clean_tmp_env(tdir, keep_history=True)
            cfg_path = tdir / "gymcore_config.json"

            # 1. Ordinary UTF-8 without BOM
            cfg_path.write_bytes(b'{"active_user_id": "U001"}')
            self.assertEqual(_resolve_cli_user_id(tdir, None), "U001")

            # 2. UTF-8 with BOM (as written by Windows PowerShell Set-Content -Encoding utf8)
            cfg_path.write_bytes(b'\xef\xbb\xbf{"active_user_id": "U004"}')
            self.assertEqual(_resolve_cli_user_id(tdir, None), "U004")

            # 3. Invalid JSON with BOM still raises ValueError
            cfg_path.write_bytes(b'\xef\xbb\xbf{bad json')
            with self.assertRaises(ValueError):
                _resolve_cli_user_id(tdir, None)


if __name__ == "__main__":
    unittest.main(verbosity=2)
