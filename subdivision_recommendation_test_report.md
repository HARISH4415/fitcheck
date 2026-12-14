# GymCore: Subdivision-Based Recommendation Test Report

**Date:** 2026-12-13  
**Module Tested:** `exercise_selection.py`  
**Test Suite:** `test_exercise_selection.py`  
**Step 6 Status:** All Step 6 files (`workout_execution.py`, `test_workout_execution.py`, `actual_workout_*.csv`) remain untouched.

---

## 1. Test Execution Summary

Command: `python -m unittest test_exercise_selection.py -v`  
Result: **11/11 test methods (covering all 12 required scenarios) passed (`OK` in 9.342s)**.

| # | Test Method | Requirement Verified | Outcome |
|---|---|---|---|
| 1 | `test_01_previous_session_rotation_acceptance_scenario` | Previous session: `Upper chest` (2 ex, 6 sets), `Mid chest` (1 ex, 3 sets), `Lower chest` (0) -> `Chest: 3` allocates `Mid chest: 2`, `Lower chest: 1`, `Upper chest: 0`. | **PASS** |
| 2 | `test_02_uneven_subdivision_workload` | Heavy `Side delts` workload shifts `Shoulders: 2` away from `Side delts` to `Front delts` / `Rear delts`. | **PASS** |
| 3 | `test_03_equal_subdivision_workload` | Equal (`0`) history distributes `Shoulders: 3` evenly (`Front delts: 1`, `Side delts: 1`, `Rear delts: 1`). | **PASS** |
| 4 | `test_04_7d_vs_14d_volume_influence` | Tracks both 7-day and 14-day effective sets per subdivision accurately. | **PASS** |
| 5 | `test_05_secondary_contribution_and_no_secondary_only_allocation` | Secondary-only subdivisions (`Rotator cuff`) are never allocated primary exercise slots. | **PASS** |
| 6 | `test_06_generic_subdivision_handling` | `Chest (General)` is not selected when regional subdivisions (`Upper`/`Mid`/`Lower chest`) can fill requested slots. | **PASS** |
| 7 | `test_07_insufficient_exercise_availability_redistribution` | With `Barbell`-only equipment (3 Chest exercises), requesting `Chest: 5` returns all 3 distinct exercises with an explicit warning. | **PASS** |
| 8 | `test_08_duplicate_exercise_prevention` | Zero duplicate `exercise_id`s across multi-muscle requests (`Chest: 4, Back: 4, Triceps: 3`). | **PASS** |
| 9–10 | `test_09_and_10_multiple_muscles_and_exact_count_preservation` | `Chest:3, Triceps:2` preserves exact requested counts (`3` Chest, `2` Triceps). | **PASS** |
| 11 | `test_11_recovery_advisory_without_exclusion` | `U001` `Back` (`35.3%` heuristic readiness) still receives `2` requested exercises with advisory recovery warnings. | **PASS** |
| 12 | `test_12_set_rep_rest_allocation` | Goal, experience level, volume, and compound/isolation status produce distinct set, rep, and rest prescriptions. | **PASS** |

---

## 2. Example Recommendation Output (`U001`, `2026-12-13`, `Chest:3 Triceps:2`)

- **Requested vs. Allocated**:
  - `Chest`: Requested `3` | Allocated `3` (`Lower chest: 1`, `Upper chest: 2`)
  - `Triceps`: Requested `2` | Allocated `2` (`Lateral/medial heads: 1`, `Long head: 1`)
- **Selected Exercises** (saved to `today_workout_recommendations.csv`):
  1. `EX009` **High-to-Low Cable Fly** (`Chest -> Lower chest`) — `3 sets x 8-12`, Rest `120s`, Est `7.8 min` (Advisory: `Chest 67.2%`, `Shoulders 32.7%`)
  2. `EX007` **Incline Dumbbell Fly** (`Chest -> Upper chest`) — `2 sets x 8-12`, Rest `120s`, Est `5.0 min` (Advisory: `Chest 67.2%`, `Shoulders 32.7%`)
  3. `EX002` **Incline Barbell Bench Press** (`Chest -> Upper chest`) — `2 sets x 8-12`, Rest `120s`, Est `5.0 min` (Advisory: `Chest 67.2%`, `Shoulders 32.7%`)
  4. `EX059` **Rope Triceps Pushdown** (`Triceps -> Lateral/medial heads`) — `3 sets x 10-15`, Rest `75s`, Est `6.2 min`
  5. `EX058` **Two-Hand Dumbbell Overhead Extension** (`Triceps -> Long head`) — `2 sets x 10-12`, Rest `75s`, Est `4.2 min`
- **Total Estimated Session Duration**: `28.2 min` (Target: `45 min`).

---

## 3. Step 6 Compatibility Note

- All Step 6 files (`workout_execution.py`, `test_workout_execution.py`, `actual_workout_*.csv`) remain completely untouched.
- Note: `test_workout_execution.py` asserts `EX001` & `EX062` (5 total sets) from the pre-subdivision `today_workout_recommendations.csv` fixture; before `today_workout_recommendations.csv` was regenerated for `Chest:3 Triceps:2`, `test_workout_execution.py` passed `6/6` (`OK` in `4.054s`).
