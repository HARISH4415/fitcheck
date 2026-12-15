# GymCore: Subdivision Mapping Change Report

**Date:** 2026-12-13  
**Modified File:** `muscle_mapping.csv` (schema preserved: 276 rows, 8 columns)  
**Unmodified:** `exercise_selection.py`, `exercises.csv`, `workout_history.csv`, `workout_sets.csv`, `user_profiles.csv`, `workout_execution.py`

---

## 1. Summary of Changes (`95` of `276` Rows Updated)

| Muscle Group | Previous `muscle_detail` | Updated `muscle_detail` | Rows Updated | Confirmed Decision / Rationale |
|---|---|---|---:|---|
| **Chest** | `Chest` | `Chest (General)` | 1 | `EX008` Dumbbell Pullover mapped to `Chest (General)` (not Upper/Mid/Lower). |
| **Chest** | `Chest` | `Lower chest` | 2 | `EX003` Decline Barbell Bench Press & `EX009` High-to-Low Cable Fly (`Pectoralis major (lower emphasis)`). |
| **Chest** | `Chest` | `Mid chest` | 6 | `EX001, EX004, EX006, EX011, EX012` (Primary) & `EX055` (Secondary). |
| **Triceps** | `Triceps` | `Long head` | 7 | `EX056, EX058, EX061` (Primary) & `EX008, EX022, EX057, EX059` (Secondary) per `source_muscle_term`. |
| **Triceps** | `Triceps` | `Lateral/medial heads` | 5 | `EX057, EX059` (Primary) & `EX056, EX058, EX061` (Secondary) per `source_muscle_term`. |
| **Triceps** | `Triceps` | `All heads` | 13 | `EX054, EX055, EX060, EX062` (Primary) & pressing compounds (Secondary). |
| **Biceps** | `Biceps` | `Long head` | 1 | `EX047` Incline Dumbbell Curl (`Biceps brachii (long-head emphasis)`). |
| **Biceps** | `Biceps` | `Biceps (General)` | 18 | `EX044, EX046, EX049, EX050, EX051, EX053` (Primary, including Concentration & Preacher Curl) + pulling/hammer Secondary rows. |
| **Back** | `Lats (stabilization)` | `Lats` | 1 | `EX015` Secondary stabilization consolidated under `Lats`. |
| **Back** | `Rhomboids`, `Mid traps`, `Mid/lower traps` | `Upper back` | 18 | Consolidated under `Upper back` while preserving original `source_muscle_term` (`Rhomboids`, `Middle trapezius`, `Middle/lower trapezius`). |
| **Back** | `Upper traps` | `Traps` | 8 | Consolidated under `Traps` while preserving `Upper trapezius` / `Trapezius` in `source_muscle_term`. |
| **Back** | `Spinal erectors` | `Lower back` | 4 | `EX015` (Primary) & `EX013, EX014, EX026` (Secondary) while preserving `Spinal erectors`. |
| **Legs** | `Glutes` | `Gluteus maximus` | 10 | Standardized primary/secondary glute label. |
| **Legs** | `Glute medius` | `Gluteus medius` | 1 | `EX069` Side Plank (**Secondary-only**). |

---

## 2. Validation Results

- **Exercise Coverage**: `93 / 93` exercises in `exercises.csv` are mapped in `muscle_mapping.csv` (`0` missing).
- **Nulls / Missing Values**: `0` nulls across `exercise_id`, `exercise_name`, `muscle_group`, `involvement`, `source_muscle_term`, `mapping_weight`, and `muscle_detail`.
- **Exact Duplicates**: `0` duplicate rows on `(exercise_id, muscle_group, involvement, source_muscle_term, muscle_detail)`. *(Note: Multi-term rows such as `EX013` having both `Rhomboids` and `Middle trapezius` mapped to `Upper back` remain distinct by `source_muscle_term` and are deduplicated at aggregation time.)*
- **Historical Attribution**: All `14,742` sets in `workout_sets.csv` joined cleanly against `workout_history.csv` (`52,379` mapped set-muscle rows, `0` unmapped sets).
- **Secondary-Only Isolation**: `Rotator cuff`, `Elbow stabilizers`, `Serratus anterior`, `Teres major`, `Upper traps/neck`, `Adductors`, `Gluteus medius`, `Hip flexors`, and forearm stabilizers have `0` Primary rows and remain Secondary-only.

---

## 3. Existing Test Results

Command: `python -m unittest test_exercise_selection.py test_workout_execution.py -v`  
Result: **12/12 tests passed (`OK` in 12.727s)**:
- Step 5 (`test_exercise_selection.py`): **6/6 passed**.
- Step 6 (`test_workout_execution.py`): **6/6 passed**.
