# Step 6 Design: Offline Workout Execution and Tracking

## 1. Phase 1 Inspection Findings

### Existing Schemas & Compatibility
- **`exercises.csv`**: 93 exercises (`exercise_id` `EX001`–`EX093`, `category`, `equipment`, `exercise_name`, `primary_muscles`, `secondary_muscles`, `suggested_sets`, `suggested_reps_or_duration`, `source_notes`). Reused read-only for `exercise_id` validation.
- **`user_profiles.csv`**: 30 users (`U001`–`U030`). Reused read-only for `user_id` validation.
- **`workout_history.csv`** (`1,378` rows, `S00001`–`S01378`) & **`workout_sets.csv`** (`14,742` rows): **100% synthetic** (`data_type = "SYNTHETIC"`). Must remain completely untouched and isolated from actual user workout logs.
- **`today_workout_recommendations.csv`** (Step 5 output): Provides `user_id`, `as_of_date`, `exercise_rank`, `exercise_id`, `exercise_name`, `suggested_sets`, `suggested_reps`, etc. Used read-only as the input plan when starting a workout.

### Isolation of Actual vs. Synthetic Data
- Step 6 introduces three dedicated CSV files (`actual_workout_sessions.csv`, `actual_workout_exercises.csv`, `actual_workout_sets.csv`) with `ACT-S00001` style session IDs and `data_type = "ACTUAL"`.
- Step 5 (`exercise_selection.py`) is frozen and unmodified.

---

## 2. Phase 2 Data Storage Schemas

1. **`actual_workout_sessions.csv`**
   - `session_id` (unique PK, e.g., `ACT-S00001`)
   - `user_id` (FK -> `user_profiles.csv`)
   - `workout_date` (`YYYY-MM-DD`)
   - `start_time` (ISO-8601 timestamp)
   - `end_time` (ISO-8601 timestamp or empty while active)
   - `status` (`IN_PROGRESS`, `PAUSED`, `COMPLETED`, `PARTIALLY_COMPLETED`, `ABANDONED`)
   - `duration_minutes` (actual active duration excluding paused time)
   - `paused_at` (ISO-8601 timestamp when paused, else empty)
   - `paused_seconds` (accumulated paused seconds)
   - `data_type` (`ACTUAL`)

2. **`actual_workout_exercises.csv`**
   - `session_id` (FK -> `actual_workout_sessions.csv`)
   - `exercise_id` (FK -> `exercises.csv`)
   - `exercise_order` (integer from `exercise_rank`)
   - `planned_sets` (integer from `suggested_sets`)
   - `status` (`PLANNED`, `IN_PROGRESS`, `COMPLETED`, `PARTIALLY_COMPLETED`, `SKIPPED`)

3. **`actual_workout_sets.csv`**
   - `session_id` (FK -> `actual_workout_sessions.csv`)
   - `exercise_id` (FK -> `exercises.csv`)
   - `set_number` (`1..planned_sets`)
   - `planned_reps` (string from `suggested_reps`)
   - `actual_reps` (integer `>= 1` once logged, else empty)
   - `actual_weight_kg` (float `>= 0.0` once logged, else empty)
   - `actual_rpe` (float `1.0..10.0` once logged, else empty)
   - `status` (`PLANNED`, `COMPLETED`, `SKIPPED`)

---

## 3. Session State Machine & Validation Rules

```
  start() ──► IN_PROGRESS ◄── resume() ── PAUSED
                  │                          │
                  ├── finish() ──────────────┼──► COMPLETED (all sets completed)
                  │                          │    or PARTIALLY_COMPLETED (some skipped/unlogged, >=1 completed)
                  └── abandon() ─────────────┴──► ABANDONED (0+ sets, never marked completed)
```

- **Duplicate prevention**: Cannot start a new session if the user already has an `IN_PROGRESS` or `PAUSED` session; cannot log or skip an already-completed/skipped set.
- **No silent completion**: `finish()` raises an error if 0 sets were completed (must use `abandon()` instead). Unlogged sets remain `PLANNED` or `SKIPPED`, never assumed `COMPLETED`.
