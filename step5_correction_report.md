# Step 5 Algorithm Correction & Validation Report

**Date:** 2026-12-13  
**Updated Files:** `exercises.csv`, `exercise_selection.py`, `test_exercise_selection.py`, `today_workout_recommendations.csv`  
**Step 6 Protection:** `workout_execution.py` and `test_workout_execution.py` remain **100% untouched**.

---

## 1. Issues Found & Corrections Made

| # | Issue Found | Correction Made |
|---|---|---|
| 1 | **Movement classification heuristic**: `is_compound` previously checked `len(primary_muscles) + len(secondary_muscles) > 1`, misclassifying flys (`EX006, EX007, EX009, EX010, EX011`) as Compound (`120s` rest). | Added explicit `movement_type` column (`Compound` / `Isolation`) to all 93 rows in `exercises.csv` (`48` Isolation, `45` Compound, `0` nulls). `_build_exercise_catalog` validates `movement_type` and Stage B/C use `ex.movement_type == "Compound"`. |
| 2 | **Subdivision availability double-counting**: `sum(sub_exercise_counts.values())` double-counted exercises mapped to multiple subdivisions in the same broad muscle group (e.g., `Back` exercises). | `_allocate_subdivision_slots` now computes `total_unique_available` over unique `exercise_id`s per muscle group and separate unique `exercise_id` counts per subdivision. |
| 3 | **Fallback & allocation metadata**: Initial allocation and actual post-fallback distribution were not separated. | Tracked `requested_counts`, `initial_allocation`, `final_allocation`, and `delivered_counts` separately; fallback redistribution prefers regional over generic subdivisions, excludes secondary-only subdivisions, and updates `final_allocation`. |
| 4 | **Overlapping historical workload**: `prev_session`, `vol_7d`, and `vol_14d` overlapped, counting the previous session three times. | `_compute_subdivision_history` now computes non-overlapping `prev_eff_sets`, `recent_7d_excl_prev`, and `prior_8_to_14d_excl_prev` for Stage A scoring while retaining total `vol_7d` and `vol_14d` for reporting. |
| 5 | **Secondary effective-set reporting & trace**: `today_broad_effective_sets` filtered out non-requested secondary muscles, and per-slot score decay was not traced. | Exposed all positive `today_broad_effective_sets`, added `score_after_slots` and `allocation_traces` per slot in `metadata` and console output. |

---

## 2. Test Results

- **Step 5 Suite (`python -m unittest test_exercise_selection.py -v`)**: **14/14 tests passed (`OK` in 13.003s)** (11 original scenarios + 3 new test methods covering `movement_type`, fly vs. bench press rest, unique `Back` availability `15`, non-overlapping history, and secondary effective sets).
- **Step 6 Regression Suite (run in isolated temp directory with stable `EX001`+`EX062` fixture)**: **6/6 tests passed (`OK` in 4.087s)**. Step 6 source files (`workout_execution.py`, `test_workout_execution.py`) were not modified.

---

## 3. `U001` Updated Recommendation (`2026-12-13`, `Chest:3 Triceps:2`)

- **Requested vs. Delivered**:
  - `Chest`: Requested `3` | Delivered `3` | Initial/Final Alloc: `{'Lower chest': 1, 'Upper chest': 2}`
  - `Triceps`: Requested `2` | Delivered `2` | Initial/Final Alloc: `{'Lateral/medial heads': 1, 'Long head': 1}`

### Why Each Subdivision Received Its Slots
- **Chest**:
  - `Lower chest` (`prev=0.0, 7d=0.0, 14d=0.0`, `InitNeed=115.0`) -> **Slot #1** (`115.0 -> 20.0`).
  - `Upper chest` (`prev=0.0, 7d=0.0, 14d=4.5`, `InitNeed=99.55`) -> **Slot #2** (`99.55 -> 64.55`) and **Slot #3** (`64.55 -> 29.55`), outscoring `Mid chest` (`prev=4.0, 7d=4.0`, `InitNeed=57.4`) and `Chest (General)` (`InitNeed=52.0`).
- **Triceps**:
  - `Lateral/medial heads` (`prev=0.0, 7d=0.0, 14d=0.0`, `InitNeed=115.0`) -> **Slot #1** (`115.0 -> 20.0`).
  - `Long head` (`prev=0.0, 7d=2.0, 14d=2.0`, `InitNeed=99.0`) -> **Slot #2** (`99.0 -> 64.0`), outscoring `All heads` (`prev=2.0`, `InitNeed=24.8`).

### Selected Exercises (`27.4 min` total vs. `45 min` target)
1. `EX003` **Decline Barbell Bench Press** (`Compound`, `Chest -> Lower chest`) — `3 x 8-12`, Rest `120s`, `7.8m` (Advisory: `Chest 67.2%`, `Shoulders 32.7%`)
2. `EX005` **Incline Dumbbell Press** (`Compound`, `Chest -> Upper chest`) — `2 x 8-12`, Rest `120s`, `5.0m` (Advisory: `Chest 67.2%`, `Shoulders 32.7%`)
3. `EX010` **Low-to-High Cable Fly** (`Isolation`, `Chest -> Upper chest`) — `2 x 12-15`, Rest `75s`, `4.2m` (Advisory: `Chest 67.2%`, `Shoulders 32.7%`)
4. `EX059` **Rope Triceps Pushdown** (`Isolation`, `Triceps -> Lateral/medial heads`) — `3 x 10-15`, Rest `75s`, `6.2m`
5. `EX058` **Two-Hand Dumbbell Overhead Extension** (`Isolation`, `Triceps -> Long head`) — `2 x 10-12`, Rest `75s`, `4.2m`
