# Step 5 Final Verification & Validation Report

**Date:** 2026-12-13  
**Module:** `exercise_selection.py` (`test_exercise_selection.py`)  
**Step 6 Protection:** `workout_execution.py` and `test_workout_execution.py` were **not modified**.

---

## 1. Exact Test Counts & Results

- **Step 5 Suite (`python -m unittest test_exercise_selection.py -v`)**: **21/21 tests passed (`OK` in 23.214s)**.
  - Includes `test_20_bipartite_matching_where_greedy_fails_and_reassignment`, `test_21_future_dated_sessions_excluded_from_history`, and `test_22_goal_rep_ranges_and_experience_sets`.
- **Step 6 Regression Suite (independent temp dir with stable `EX001`+`EX062` fixture)**: **6/6 tests passed (`OK` in 4.327s)**.

---

## 2. Allocation Feasibility Findings

- **Defect Found in Prior Greedy Degree-First Approach**:
  - Greedy lowest-overlap-degree-first could fail on overlapping pools when two exercises had identical overlap degree (e.g., `Alpha: {EX_1, EX_2}`, `Beta: {EX_1}`, `Gamma: {EX_2}` where `EX_1` and `EX_2` both have degree `2`). Greedy selection of `EX_1` for `Alpha` starved `Beta`, even though `Alpha -> EX_2, Beta -> EX_1` is a valid distinct matching.
- **Resolution (Exact Bipartite Matching)**:
  - Replaced greedy reservation with Kuhn's DFS augmenting-path maximum bipartite matching (`_has_valid_matching`) in **both** Stage A (`_allocate_subdivision_slots`) and Stage B (checking remaining slots before committing an exercise).
  - Verified by `test_20_bipartite_matching_where_greedy_fails_and_reassignment`, `test_17_overlapping_exercise_pools_unique_feasibility`, `test_07`, and `test_14`.
  - Regional subdivisions retain priority over generic subdivisions; secondary-only subdivisions never enter primary allocation; insufficient unique exercises produce an explicit shortfall warning without silently altering requested counts.

---

## 3. Broad-Muscle Fatigue vs. Subdivision Stimulus & Duration

- **Broad vs. Subdivision Volume**: Broad-muscle 7d volume (`weekly_broad_sets`) represents cumulative systemic/broad-region fatigue and modulates Stage C set counts (`-1` set down to `2` when broad volume is high), while Stage A preserves subdivision-specific rotation and prioritizes neglected subdivisions (`test_18`).
- **Duration Estimate**: Calculated strictly as `(sets * 45s + (sets - 1) * rest_sec + 90s) / 60.0` (working sets, inter-set rest, and transitions only). General warm-up and optional warm-up sets are excluded and explicitly disclosed (`test_19`). Duration never adds filler exercises.

---

## 4. `U001` Recommendation (`2026-12-13`, `Chest:3 Triceps:2`)

### Requested vs. Delivered & Previous-Session Attribution
- **Chest**: Requested `3` | Delivered `3` | Alloc: `{'Lower chest': 1, 'Upper chest': 2}`  
  - Previous Session: `S00057` (`2026-12-12`) | Broad Prev Eff Sets: `4.0` | Broad 7d: `8.0 / 10.0`
- **Triceps**: Requested `2` | Delivered `2` | Alloc: `{'Lateral/medial heads': 1, 'Long head': 1}`  
  - Previous Session: `S00057` (`2026-12-12`) | Broad Prev Eff Sets: `2.0` | Broad 7d: `4.0 / 10.0`

### Subdivision Allocation Reasoning
- **Chest**: `Lower chest` (`prev=0.0, 7d=0.0, 14d=0.0`, `InitNeed=115.0`) received Slot #1 (`115.0 -> 20.0`). `Upper chest` (`prev=0.0, 7d=0.0, 14d=4.5`, `InitNeed=99.55`) received Slot #2 (`99.55 -> 64.55`) and Slot #3 (`64.55 -> 29.55`), outscoring `Mid chest` (`prev=4.0, InitNeed=57.4`) and generic `Chest (General)` (`InitNeed=52.0`).
- **Triceps**: `Lateral/medial heads` (`prev=0.0, 7d=0.0, 14d=0.0`, `InitNeed=115.0`) received Slot #1 (`115.0 -> 20.0`); `Long head` (`prev=0.0, 7d=2.0, 14d=2.0`, `InitNeed=99.0`) received Slot #2 (`99.0 -> 64.0`), outscoring `All heads` (`prev=2.0, InitNeed=24.8`).

### Final Recommendation (`27.4 min` Working-Set & Transition Duration)

| Rank | ID | Exercise | Type | Target Subdivision | Sets x Reps | Rest | Est Min | Advisory Recovery Warning |
|---:|---|---|---|---|---|---:|---:|---|
| 1 | `EX003` | Decline Barbell Bench Press | `Compound` | `Chest -> Lower chest` | `3 x 8-12` | `120s` | `7.8` | `Chest (67.2%)`, `Shoulders (32.7%)` |
| 2 | `EX005` | Incline Dumbbell Press | `Compound` | `Chest -> Upper chest` | `2 x 8-12` | `120s` | `5.0` | `Chest (67.2%)`, `Shoulders (32.7%)` |
| 3 | `EX010` | Low-to-High Cable Fly | `Isolation` | `Chest -> Upper chest` | `2 x 12-15` | `75s` | `4.2` | `Chest (67.2%)`, `Shoulders (32.7%)` |
| 4 | `EX059` | Rope Triceps Pushdown | `Isolation` | `Triceps -> Lateral/medial heads` | `3 x 10-15` | `75s` | `6.2` | `None` |
| 5 | `EX058` | Two-Hand Dumbbell Overhead Extension | `Isolation` | `Triceps -> Long head` | `2 x 10-12` | `75s` | `4.2` | `None` |

---

## 5. Remaining Limitations

- `user_profiles.csv` has no `available_equipment` column; unless `--available-equipment` is passed, all equipment in `exercises.csv` is assumed available.
- Scoring weights, weekly targets, and readiness percentages are provisional heuristic assumptions on synthetic data, not medically validated measurements.
- `exercises.csv` does not include leg extensions or leg curls, so `Quads` and `Hamstrings` remain unified without head-level splitting.
