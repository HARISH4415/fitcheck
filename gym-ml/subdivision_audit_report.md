# GymCore: Subdivision-Based Workout Recommendation Audit & Design Report

**Date:** 2026-12-13  
**Status:** Phase 1 Audit & Phase 2 Design Complete — **Awaiting Review Before Implementation**  
**Scope:** Upgrade design for Step 5 (`exercise_selection.py`). No existing Python or CSV files were modified.

---

## 1. Existing Data Capabilities (Phase 1 Audit)

Inspected `muscle_mapping.csv` (276 rows across 93 exercises), `exercises.csv` (93 exercises), `workout_history.csv` (1,378 completed synthetic sessions), `workout_sets.csv` (14,742 synthetic sets), and `exercise_selection.py`.

### A. Subdivision Identification via `muscle_detail`
- `muscle_detail` has **0 missing values** across all 276 rows in `muscle_mapping.csv`.
- Several muscle groups have clear, targetable primary subdivisions:
  - **Shoulders**: `Side delts` (7 primary, 2 secondary), `Front delts` (5 primary, 14 secondary), `Rear delts` (4 primary, 5 secondary).
  - **Back**: `Lats` (9 primary), `Rhomboids` (5 primary), `Mid traps` (5 primary), `Upper traps` (3 primary), `Spinal erectors` (1 primary), `Mid/lower traps` (1 primary).
  - **Legs**: `Glutes` (9 primary), `Quads` (5 primary), `Hamstrings` (2 primary), `Calves` (2 primary).
  - **Core**: `Abs` (4 primary), `Obliques` (3 primary), `Deep core` (2 primary), `Core` (1 primary).
  - **Biceps**: `Biceps` (7 primary), `Brachialis` (3 primary).
  - **Forearms**: `Brachioradialis` (3 primary), `Wrist flexors` (3 primary), `Wrist extensors` (2 primary), plus 1 each for `Forearm pronators/supinators`, `Grip`, `Grip/finger flexors`.
  - **Chest**: `Chest` (8 primary, 1 secondary) and `Upper chest` (4 primary, 2 secondary).

### B. Multi-Subdivision Mappings & Historical Attribution
- **68 `(exercise_id, muscle_group)` pairs** map to more than one `muscle_detail` within the same `muscle_group` (e.g., `EX013`/`EX014` map to 4 subdivisions in `Back`; `EX015` maps to 3 in `Back` and 2 in `Legs`).
- **Primary vs. Secondary Representation**: `Primary` and `Primary/focus` carry `mapping_weight = 1.0`; `Secondary` carries `mapping_weight = 0.5`.
- **Historical Set Attribution**: Every row in `workout_sets.csv` links via `exercise_id` to `muscle_mapping.csv` and via `session_id` to `workout_history.csv`, allowing exact attribution of historical sets (both previous-session and 7–14 day effective sets) to `(muscle_group, muscle_detail)`.

---

## 2. Missing Data & Dataset Limitations

1. **No `Lower chest` subdivision in `muscle_mapping.csv`**:
   - Although `exercises.csv` notes `Pectoralis major (lower emphasis)` for `EX003` (*Decline Barbell Bench Press*), `muscle_mapping.csv` maps `EX003` to `muscle_detail = "Chest"`. Therefore, **Chest** only supports `Upper chest` and `Chest` (general/mid) without inventing unverified mappings.
2. **No head-level `Triceps` subdivisions**:
   - All 9 primary Triceps exercises map to `muscle_detail = "Triceps"`. (Long/lateral/medial heads are not distinguished in `muscle_detail`.)
3. **Secondary-only `muscle_detail` labels**:
   - Labels such as `Rotator cuff` (Shoulders), `Adductors` / `Hip flexors` / `Glute medius` (Legs), and `Teres major` / `Serratus anterior` / `Upper back` (Back) appear **only as `Secondary`** (`0` primary exercises). Slot allocation must restrict targetable subdivisions to those with `>= 1` Primary exercise in `muscle_mapping.csv`, while still counting secondary contributions in volume tracking.
4. **Consolidation of minor/generic labels**:
   - `Mid/lower traps` (1 exercise) vs `Mid traps` (5), `Core` (1) vs `Abs`/`Obliques`/`Deep core`, and `Legs` (1) vs `Quads`/`Hamstrings`/`Glutes` should be handled cleanly as distinct `muscle_detail` keys (or mapped only if explicitly configured), never invented.
5. **No `available_equipment` column in `user_profiles.csv`**:
   - Continues to rely on optional CLI/API `available_equipment` input, defaulting to all equipment in `exercises.csv` with a warning when omitted.

---

## 3. Proposed 3-Stage Recommendation Algorithm

The user supplies:
- `selected_muscles`: `{muscle_group: requested_exercise_count}` (e.g. `{"Chest": 2, "Shoulders": 3}`).

Recovery readiness (`muscle_recovery.py`) remains **strictly advisory** and never removes user-selected muscles or exercises.

### Stage A: Exercise Allocation Across Subdivisions
For each user-selected `muscle_group` with `K` requested exercise slots:
1. Identify **targetable subdivisions** `S` = `muscle_detail` values in `muscle_group` that have `>= 1` Primary exercise (filtered by available equipment).
2. For each subdivision `s in S`, compute from `workout_history.csv` + `workout_sets.csv`:
   - `prev_session_eff_sets(s)`: effective sets for `s` in the **most recent completed session** that trained `muscle_group`.
   - `vol_7d(s)` and `vol_14d(s)`: effective sets for `s` over the last 7 and 14 days (deduplicated per `(exercise_id, muscle_detail)`).
   - `days_since(s)`: days since `s` was last trained as Primary.
3. Compute a **Subdivision Need Score** (0–100):
   - **Previous-session rotation penalty** (e.g., `-35 * min(1.0, prev_session_eff_sets / 4.0)`): shifts emphasis away from subdivisions heavily hit in the immediately preceding session.
   - **7–14 day volume deficit**: favors undertrained subdivisions (`vol_7d` and `vol_14d` below group average or provisional subdivision target).
   - **Neglect bonus**: boosts subdivisions with higher `days_since(s)`.
4. **Iterative Slot Allocation (`K` slots)**:
   - Allocate 1 slot at a time to the highest-scoring subdivision `s*`.
   - After assigning a slot to `s*`, apply a **diminishing-returns decay** (e.g., `score[s*] -= 30.0`, or cap per-subdivision slots when other subdivisions have `0` slots) so `K` exercises distribute naturally across undertrained subdivisions instead of dumping all `K` slots into one subdivision.

### Stage B: Exercise Selection
For each `(muscle_group, subdivision, slot)` allocated in Stage A:
1. Filter `exercises.csv` + `muscle_mapping.csv` to exercises where `subdivision` is **Primary** (respecting `available_equipment`, no duplicate `exercise_id`s in the session).
2. Score candidates using:
   - **Subdivision targeting & multi-slot synergy**: bonus if the exercise also covers another allocated subdivision as Primary/Secondary without exceeding needs.
   - **Exercise freshness**: penalize recently performed exercises (`sessions_ago == 1..4` from `workout_history.csv`).
   - **Movement-pattern & equipment diversity**: penalize selecting the same equipment/movement pattern twice for the same subdivision (e.g. avoid two flat barbell presses).
   - **Experience-level fit**: Beginners favor `Bodyweight` / `Dumbbell` / `Cable` over complex `Barbell` movements when tied.

### Stage C: Set and Rep Allocation
Calculate sets and reps **per selected exercise** independently:
1. **Base sets & reps** from `goal` (`Strength`: `5-8` compound / `8-10` isolation; `Muscle hypertrophy`: `8-12` / `10-15`; `General fitness`: `12-15`) and `experience_level` (`Beginner`: `2–3` sets; `Intermediate`: `3` sets; `Advanced`: `3–4` sets).
2. **Volume & secondary-contribution adjustment**:
   - Track cumulative `today_eff_sets[s]` (including `0.5 * sets` from any compound exercise hitting `s` as Secondary).
   - Reduce prescribed sets by `1` (down to a minimum of `2` sets) if `vol_7d(s) + today_eff_sets(s)` would exceed the provisional weekly volume target, or if `s` already received substantial secondary volume in today's session.
3. **Advisory recovery warnings**:
   - Attach primary/secondary muscle readiness warnings and general soreness alerts alongside the final workout without altering user-selected muscles or exercise counts.

---

## 4. Example Calculation Using `U001`'s History (`as_of_date = 2026-12-13`)

### Observed `U001` History (Last 14 Days: `2026-11-30` to `2026-12-13`)
- **Chest** (targetable subdivisions: `Chest`, `Upper chest`):
  - Previous Chest session (`S00057`, `2026-12-12`): `Chest` = `4.0` eff_sets (1 exercise, 4 sets Primary); `Upper chest` = `0.0` eff_sets.
  - 7-day volume: `Chest` = `8.0` eff_sets (`S00057` + `S00053`); `Upper chest` = `0.0` eff_sets.
  - 14-day volume: `Chest` = `8.0` eff_sets; `Upper chest` = `4.5` eff_sets (`3.0` Primary on `12-01` + `1.5` Secondary on `12-04`).
- **User Input Today**: `Chest: 2 exercises` (`U001` is `Intermediate`, `Muscle hypertrophy`).
- **Stage A Allocation**:
  - `Upper chest`: `prev_session = 0.0`, `vol_7d = 0.0`, `days_since_primary = 12` -> **High Need Score** -> receives **Slot 1**.
  - After Slot 1 decay, `Upper chest` still has `vol_7d = 0.0` vs `Chest` (`vol_7d = 8.0`, `prev_session = 4.0`). Depending on the diminishing-returns weight, **Slot 2** goes to `Upper chest` (if `Chest` is near its weekly cap) or `Chest` (if balancing 1 Upper + 1 Mid/General Chest).
- **Stage B Selection**:
  - Slot 1 (`Upper chest`): e.g., `EX005 Incline Dumbbell Press` or `EX002 Incline Barbell Bench Press` (not used in recent 5 sessions).
  - Slot 2 (`Upper chest` or `Chest`): e.g., `EX009 Incline Cable Fly` (different movement pattern/equipment) or `EX006 Flat Dumbbell Fly`.
- **Stage C Set/Rep Allocation**:
  - `Chest` already has `8.0` 7d sets (near `10.0` hypertrophy target), while `Upper chest` has `0.0` 7d sets.
  - `EX005` receives `3 sets x 8-12`; `EX009` receives `2 sets x 10-15` (capped at 2 sets to limit weekly `Chest` overage), with advisory recovery warnings attached for `Chest (67.2%)` and `Shoulders (32.7%)`.

---

## 5. Files That Would Need Modification (Upon Approval)

1. **`exercise_selection.py`**
   - Update input schema to accept per-muscle exercise counts (e.g., `--muscles Chest:2 Shoulders:3` while remaining backward-compatible with `--muscles Chest Triceps` via a default count).
   - Implement the 3-stage subdivision allocator, selector, and set/rep calculator using `muscle_detail`.
   - Include subdivision-level volume summaries in the console report and `today_workout_recommendations.csv` (e.g., `target_subdivision` column).
2. **`test_exercise_selection.py`**
   - Add unit and integration tests for subdivision allocation, `U001` history-based allocation, multi-subdivision mapping deduplication, secondary-only subdivision handling, and backward compatibility.
3. **`today_workout_recommendations.csv`**
   - Regenerated output reflecting subdivision-level recommendations.

*No files were modified during this audit. Ready to proceed to implementation upon approval.*
