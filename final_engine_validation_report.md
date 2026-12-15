# GymCore: Final Recommendation Engine Validation & Freeze Report

**Date:** 2026-12-14  
**Scope:** Final validation and release-readiness audit of the offline GymCore recommendation engine (`exercise_selection.py`, `session_history.py`, `muscle_recovery.py`, `workout_execution.py`).

---

## 1. Architecture Summary

GymCore is a fully offline, deterministic, 3-stage subdivision-based recommendation engine:
- **Stage A (`_allocate_subdivision_slots`)**: Allocates user-requested exercise counts across primary-targetable muscle subdivisions using non-overlapping actual history (`prev`, `7d_excl_prev`, `8-14d_excl_prev`), per-muscle recommendation-session rotation (`prev_rec_slots`, `older_rec_slots`), regional-over-generic priority, and exact Kuhn's augmenting-path bipartite matching (`_has_valid_matching`).
- **Stage B (`select_workout`)**: Selects distinct `exercise_id`s per allocated subdivision with bipartite feasibility preservation, freshness, equipment diversity, and experience-level fit.
- **Stage C (`_prescribe_sets_reps_rest`)**: Computes exercise-specific sets, rep ranges, rest durations (`Compound` vs `Isolation`), and working-set + transition duration.
- **Advisory Recovery (`muscle_recovery.py`)**: Computes per-user exponential-decay readiness and surfaces warnings without excluding user-selected muscles/exercises.
- **Persistent Session History (`session_history.py`)**: Appends generated recommendations (`status = "recommended"`) to `<data_dir>/gymcore_sessions/<user_id>/sessions.jsonl` without altering actual workout volume or recovery.

---

## 2. Public API Signature & Schema

```python
recommend_workout(
    user_id: str,
    selected_muscles: Union[Dict[str, int], Sequence[str], str],
    as_of_date: Optional[str] = None,
    data_dir: Optional[Union[str, Path]] = None,
    available_equipment: Optional[Sequence[str]] = None,
    config: Optional[SelectionConfig] = None,
    save_session: bool = False,
    request_id: Optional[str] = None,
) -> Dict[str, Any]
```

- **Input**: Authenticated `user_id` (no default; raises `ValueError` if missing/unknown), `selected_muscles` (e.g. `{"Chest": 3, "Triceps": 2}` or `"Chest:3, Triceps:2"`), optional `as_of_date`, `data_dir`, `available_equipment`, `config`, `save_session`, `request_id`.
- **Output (Strict JSON, `allow_nan=False`)**:
  - `user_id` (`str`), `as_of_date` (`str`), `user_profile` (`dict`)
  - `requested_counts` (`dict[str, int]`), `delivered_counts` (`dict[str, int]`)
  - `subdivision_allocations` (`{"initial": dict, "final": dict}`)
  - `recommended_exercises` (`list[dict]`)
  - `estimated_duration_min` (`float`)
  - `recovery_advisories` (`{"readiness_summary": dict, "safety_alerts": list[str], "exercise_warnings": list[dict]}`)
  - `availability_warnings` (`list[str]`), `warnings` (`list[str]`), `metadata` (`dict`)
  - `report_text` (`str`), `summary_report_text` (`str`)
  - When `save_session=True`: `session_id`, `session_file`, `status` (`"recommended"`).

---

## 3. Automated Test Results (**40 / 40 Passed, 0 Failed, 0 Skipped**)

| Suite | Command | Total | Passed | Failed | Skipped | Duration |
|---|---|---:|---:|---:|---:|---:|
| **Step 5 Engine + API + CLI + JSON + Isolation** (`test_exercise_selection.py`) | `python -B -m unittest test_exercise_selection.py test_session_history.py -v` | 28 | 28 | 0 | 0 | 51.064s *(combined)* |
| **Session History Persistence & Per-Muscle Isolation** (`test_session_history.py`) | *(included above)* | 6 | 6 | 0 | 0 | *(included above)* |
| **Step 6 Regression Suite** (`test_workout_execution.py` with isolated stable fixture) | `python -B -c "..."` | 6 | 6 | 0 | 0 | 4.727s |
| **Total** | | **40** | **40** | **0** | **0** | |

---

## 4. Production Integrity Report (SHA256 Verified Before & After Tests)

All 13 audited production files matched their baseline SHA256 hashes byte-for-byte after all test runs:
- `exercises.csv`: `340D9DD5D2B502A7C88E8291AB1F1D519DD603FD5A86AA2BE33F3105B2FB6D9D`
- `muscle_mapping.csv`: `18208909EBB5DDC699E66AE7A87250638DF4851E529DF3071B13F43C2B8651EE`
- `user_profiles.csv`: `09A7F88AF3BF25365492B47148066389EB54682C2746FB368B7C4CEEB8D0B9C7`
- `workout_history.csv`: `04E0F320485B141DE5B021D3D4200B477E0D972661B74548642EB378F476C4F9`
- `workout_sets.csv`: `19163F16C63C91376D3F4D8F3B73D9B2B2481437880DBD13B111EAB800458A23`
- `recovery_checkins.csv`: `E2C58F8F28275BFA6886104F1007FF55A46277E08875F6B62492964986F7D073`
- `today_workout_recommendations.csv`: `842A8826F1F46B01DAFB3007E843E452683FED0C379A1D593F93ED73AA652502`
- `gymcore_sessions\U001\sessions.jsonl`: `9003F0B3AC492734574B6E3A60FDD7ED9FDF8C9FB7CB31A327747BE11429AEFF`
- `exercise_selection.py`: `20079FC21355DACBCACC6B558F9BEEAAF2678CCEF44DF08027F1589C207969F9`
- `session_history.py`: `0D69AB4EEEC3EE63DA6A09F651A57E783354858ABF3E8BBBB516D9B7FD788936`
- `muscle_recovery.py`: `861FC1900ADFF48E2F207DBBD6A7BE2EFF92F7DD966B1921A7F407945AF01DD6`
- `workout_execution.py`: `7317E79637B60D577AB729D354045B40A91C2DFE7257CBB3834938EFDDC00DCC`
- `test_workout_execution.py`: `9F301CD6DD54E63317689BC65A772A488C7504744CBCBB8917C40364DA662288`

---

## 5. Known Limitations & Unresolved Audit Notes

1. **Synthetic data & provisional heuristics**: Scoring weights, weekly targets, and readiness percentages are provisional modeling assumptions on synthetic data, not medically validated constants.
2. **Missing `available_equipment` column**: `user_profiles.csv` has no `available_equipment` column; unless passed explicitly, all catalog equipment is assumed available.
3. **Documented non-blocking behavior from prior audits**:
   - `rec_history_window = 3` in `session_history.py` creates a period-4 cycle (`0001, 0005, 0009, 0013`) when recommendations are repeated without logging actual workouts.
   - `load_user_recommendation_sessions()` reads in JSONL append order rather than explicitly sorting by `(recommendation_date, timestamp, session_id)`.
   - `allocation_traces` in `metadata` displays actual workout metrics without printing `prev_rec_slots` / `older_rec_slots`.

---

## 6. Final Release Recommendation

**READY FOR STABLE V1 FREEZE.**  
All 40 automated tests pass (`0` failures, `0` skipped), strict JSON serialization (`allow_nan=False`), single-user isolation, per-muscle session persistence, CLI validation, and Step 6 execution compatibility are verified, and production data integrity is 100% preserved.
