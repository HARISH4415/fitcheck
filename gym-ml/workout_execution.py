#!/usr/bin/env python3
"""
Step 6: Offline Workout Execution and Tracking Engine
Manages starting recommended workouts, logging/skipping sets and exercises,
pausing/resuming sessions, and finishing or abandoning workouts.

Actual workout records are stored strictly in:
  - actual_workout_sessions.csv
  - actual_workout_exercises.csv
  - actual_workout_sets.csv
Synthetic historical datasets (workout_history.csv, workout_sets.csv) are never modified.
"""
from __future__ import annotations

import argparse
from datetime import datetime
from pathlib import Path
from typing import Any, Dict, List, Optional

import pandas as pd

SESSIONS_FILE = "actual_workout_sessions.csv"
EXERCISES_FILE = "actual_workout_exercises.csv"
SETS_FILE = "actual_workout_sets.csv"

SESSION_COLUMNS = [
    "session_id",
    "user_id",
    "workout_date",
    "start_time",
    "end_time",
    "status",
    "duration_minutes",
    "paused_at",
    "paused_seconds",
    "data_type",
]
EXERCISE_COLUMNS = [
    "session_id",
    "exercise_id",
    "exercise_order",
    "planned_sets",
    "status",
]
SET_COLUMNS = [
    "session_id",
    "exercise_id",
    "set_number",
    "planned_reps",
    "actual_reps",
    "actual_weight_kg",
    "actual_rpe",
    "status",
]

ACTIVE_SESSION_STATUSES = {"IN_PROGRESS", "PAUSED"}
TERMINAL_SESSION_STATUSES = {"COMPLETED", "PARTIALLY_COMPLETED", "ABANDONED"}


def ensure_storage_files(data_dir: str | Path = ".") -> None:
    """Create empty actual-workout CSV files with headers if they do not exist."""
    root = Path(data_dir)
    for fname, cols in [
        (SESSIONS_FILE, SESSION_COLUMNS),
        (EXERCISES_FILE, EXERCISE_COLUMNS),
        (SETS_FILE, SET_COLUMNS),
    ]:
        path = root / fname
        if not path.exists():
            pd.DataFrame(columns=cols).to_csv(path, index=False)


def _load_tables(root: Path) -> tuple[pd.DataFrame, pd.DataFrame, pd.DataFrame]:
    ensure_storage_files(root)
    sessions = pd.read_csv(root / SESSIONS_FILE, dtype=str).fillna("")
    exercises = pd.read_csv(root / EXERCISES_FILE, dtype=str).fillna("")
    sets = pd.read_csv(root / SETS_FILE, dtype=str).fillna("")
    return sessions, exercises, sets


def _save_tables(
    root: Path, sessions: pd.DataFrame, exercises: pd.DataFrame, sets: pd.DataFrame
) -> None:
    sessions[SESSION_COLUMNS].to_csv(root / SESSIONS_FILE, index=False)
    exercises[EXERCISE_COLUMNS].to_csv(root / EXERCISES_FILE, index=False)
    sets[SET_COLUMNS].to_csv(root / SETS_FILE, index=False)


def _validate_user_and_exercises(root: Path, user_id: str) -> set[str]:
    profiles = pd.read_csv(root / "user_profiles.csv")
    if user_id not in set(profiles["user_id"].astype(str)):
        raise ValueError(f"Unknown user_id '{user_id}' (not in user_profiles.csv).")
    ex_df = pd.read_csv(root / "exercises.csv")
    return set(ex_df["exercise_id"].astype(str))


def _next_session_id(sessions_df: pd.DataFrame) -> str:
    if sessions_df.empty:
        return "ACT-S00001"
    nums: List[int] = []
    for sid in sessions_df["session_id"].astype(str):
        if sid.startswith("ACT-S"):
            try:
                nums.append(int(sid.replace("ACT-S", "")))
            except ValueError:
                pass
    next_num = max(nums, default=0) + 1
    return f"ACT-S{next_num:05d}"


def _now_iso(now: Optional[datetime] = None) -> str:
    dt = now or datetime.now().replace(microsecond=0)
    return dt.isoformat()


def _parse_dt(ts: str) -> datetime:
    return datetime.fromisoformat(ts)


def _recompute_exercise_status(
    exercises_df: pd.DataFrame, sets_df: pd.DataFrame, session_id: str, exercise_id: str
) -> None:
    ex_sets = sets_df[
        (sets_df["session_id"] == session_id) & (sets_df["exercise_id"] == exercise_id)
    ]
    statuses = set(ex_sets["status"].tolist())
    if statuses == {"COMPLETED"}:
        new_status = "COMPLETED"
    elif statuses == {"SKIPPED"}:
        new_status = "SKIPPED"
    elif "COMPLETED" in statuses and ("SKIPPED" in statuses or "PLANNED" in statuses):
        new_status = "PARTIALLY_COMPLETED" if "PLANNED" not in statuses else "IN_PROGRESS"
    elif "PLANNED" in statuses and "SKIPPED" in statuses:
        new_status = "IN_PROGRESS"
    else:
        new_status = "PLANNED"

    mask = (exercises_df["session_id"] == session_id) & (
        exercises_df["exercise_id"] == exercise_id
    )
    exercises_df.loc[mask, "status"] = new_status


def _get_session_row(sessions_df: pd.DataFrame, session_id: str) -> pd.Series:
    if not session_id or not str(session_id).strip():
        raise ValueError("session_id is required.")
    match = sessions_df[sessions_df["session_id"] == session_id]
    if match.empty:
        raise ValueError(f"Session '{session_id}' not found in {SESSIONS_FILE}.")
    return match.iloc[0]


def start_workout(
    user_id: str,
    as_of_date: str,
    data_dir: str | Path = ".",
    recommendation_file: str = "today_workout_recommendations.csv",
    now: Optional[datetime] = None,
) -> Dict[str, Any]:
    """Start a new workout session from the user's latest recommendation CSV."""
    root = Path(data_dir)
    valid_ex_ids = _validate_user_and_exercises(root, user_id)
    sessions_df, exercises_df, sets_df = _load_tables(root)

    # Prevent duplicate active session for the same user.
    active = sessions_df[
        (sessions_df["user_id"] == user_id)
        & (sessions_df["status"].isin(ACTIVE_SESSION_STATUSES))
    ]
    if not active.empty:
        existing_sid = active.iloc[0]["session_id"]
        existing_status = active.iloc[0]["status"]
        raise ValueError(
            f"User '{user_id}' already has an active session '{existing_sid}' ({existing_status}). "
            f"Resume, finish, or abandon it before starting a new session."
        )

    rec_path = root / recommendation_file
    if not rec_path.exists():
        raise FileNotFoundError(f"Recommendation file not found: {rec_path}")
    rec_df = pd.read_csv(rec_path)
    if rec_df.empty:
        raise ValueError(f"Recommendation file {recommendation_file} is empty.")

    user_rec = rec_df[
        (rec_df["user_id"].astype(str) == user_id)
        & (rec_df["as_of_date"].astype(str) == str(as_of_date))
    ].sort_values("exercise_rank")
    if user_rec.empty:
        raise ValueError(
            f"No recommendations found in {recommendation_file} for user_id='{user_id}' and as_of_date='{as_of_date}'."
        )

    session_id = _next_session_id(sessions_df)
    start_ts = _now_iso(now)

    new_session = pd.DataFrame(
        [
            {
                "session_id": session_id,
                "user_id": user_id,
                "workout_date": str(as_of_date),
                "start_time": start_ts,
                "end_time": "",
                "status": "IN_PROGRESS",
                "duration_minutes": "",
                "paused_at": "",
                "paused_seconds": "0.0",
                "data_type": "ACTUAL",
            }
        ]
    )

    ex_rows: List[Dict[str, Any]] = []
    set_rows: List[Dict[str, Any]] = []
    seen_ex: set[str] = set()

    for row in user_rec.itertuples(index=False):
        eid = str(row.exercise_id)
        if eid not in valid_ex_ids:
            raise ValueError(f"Invalid exercise_id '{eid}' in recommendation file.")
        if eid in seen_ex:
            raise ValueError(f"Duplicate exercise_id '{eid}' in recommendation file.")
        seen_ex.add(eid)

        planned_sets = int(row.suggested_sets)
        if planned_sets < 1:
            raise ValueError(f"Invalid suggested_sets={planned_sets} for '{eid}'.")
        planned_reps = str(row.suggested_reps)

        ex_rows.append(
            {
                "session_id": session_id,
                "exercise_id": eid,
                "exercise_order": str(int(row.exercise_rank)),
                "planned_sets": str(planned_sets),
                "status": "PLANNED",
            }
        )
        for s_num in range(1, planned_sets + 1):
            set_rows.append(
                {
                    "session_id": session_id,
                    "exercise_id": eid,
                    "set_number": str(s_num),
                    "planned_reps": planned_reps,
                    "actual_reps": "",
                    "actual_weight_kg": "",
                    "actual_rpe": "",
                    "status": "PLANNED",
                }
            )

    sessions_df = pd.concat([sessions_df, new_session], ignore_index=True)
    exercises_df = pd.concat([exercises_df, pd.DataFrame(ex_rows)], ignore_index=True)
    sets_df = pd.concat([sets_df, pd.DataFrame(set_rows)], ignore_index=True)
    _save_tables(root, sessions_df, exercises_df, sets_df)

    return get_workout_progress(session_id, root)


def log_set(
    session_id: str,
    exercise_id: str,
    set_number: int,
    actual_reps: int,
    actual_weight_kg: float,
    actual_rpe: float,
    data_dir: str | Path = ".",
) -> Dict[str, Any]:
    """Log actual performance for a planned set."""
    root = Path(data_dir)
    sessions_df, exercises_df, sets_df = _load_tables(root)
    sess = _get_session_row(sessions_df, session_id)

    if sess["status"] != "IN_PROGRESS":
        raise ValueError(
            f"Cannot log set when session '{session_id}' is '{sess['status']}'. Must be IN_PROGRESS."
        )

    ex_df = pd.read_csv(root / "exercises.csv")
    if exercise_id not in set(ex_df["exercise_id"].astype(str)):
        raise ValueError(f"Unknown exercise_id '{exercise_id}'.")

    ex_match = exercises_df[
        (exercises_df["session_id"] == session_id)
        & (exercises_df["exercise_id"] == exercise_id)
    ]
    if ex_match.empty:
        raise ValueError(
            f"Exercise '{exercise_id}' is not part of session '{session_id}'."
        )

    # Validate set values.
    if not isinstance(set_number, int) or set_number < 1:
        raise ValueError(f"set_number must be a positive integer, got {set_number}.")
    if not isinstance(actual_reps, int) or actual_reps < 1 or actual_reps > 300:
        raise ValueError(f"actual_reps must be between 1 and 300, got {actual_reps}.")
    if actual_weight_kg is None or float(actual_weight_kg) < 0.0 or float(actual_weight_kg) > 1000.0:
        raise ValueError(
            f"actual_weight_kg must be between 0.0 and 1000.0, got {actual_weight_kg}."
        )
    if actual_rpe is None or float(actual_rpe) < 1.0 or float(actual_rpe) > 10.0:
        raise ValueError(f"actual_rpe must be between 1.0 and 10.0, got {actual_rpe}.")

    set_mask = (
        (sets_df["session_id"] == session_id)
        & (sets_df["exercise_id"] == exercise_id)
        & (sets_df["set_number"] == str(set_number))
    )
    matched_sets = sets_df[set_mask]
    if matched_sets.empty:
        raise ValueError(
            f"Set {set_number} for exercise '{exercise_id}' not found in session '{session_id}'."
        )
    cur_status = matched_sets.iloc[0]["status"]
    if cur_status != "PLANNED":
        raise ValueError(
            f"Duplicate/invalid set log: Set {set_number} for '{exercise_id}' is already '{cur_status}'."
        )

    sets_df.loc[set_mask, "actual_reps"] = str(int(actual_reps))
    sets_df.loc[set_mask, "actual_weight_kg"] = f"{float(actual_weight_kg):.1f}"
    sets_df.loc[set_mask, "actual_rpe"] = f"{float(actual_rpe):.1f}"
    sets_df.loc[set_mask, "status"] = "COMPLETED"

    _recompute_exercise_status(exercises_df, sets_df, session_id, exercise_id)
    _save_tables(root, sessions_df, exercises_df, sets_df)
    return get_workout_progress(session_id, root)


def skip_set(
    session_id: str,
    exercise_id: str,
    set_number: int,
    data_dir: str | Path = ".",
) -> Dict[str, Any]:
    """Mark an individual planned set as SKIPPED."""
    root = Path(data_dir)
    sessions_df, exercises_df, sets_df = _load_tables(root)
    sess = _get_session_row(sessions_df, session_id)
    if sess["status"] != "IN_PROGRESS":
        raise ValueError(
            f"Cannot skip set when session '{session_id}' is '{sess['status']}'."
        )

    set_mask = (
        (sets_df["session_id"] == session_id)
        & (sets_df["exercise_id"] == exercise_id)
        & (sets_df["set_number"] == str(set_number))
    )
    matched = sets_df[set_mask]
    if matched.empty:
        raise ValueError(
            f"Set {set_number} for exercise '{exercise_id}' not found in session '{session_id}'."
        )
    if matched.iloc[0]["status"] != "PLANNED":
        raise ValueError(
            f"Set {set_number} for '{exercise_id}' is already '{matched.iloc[0]['status']}'."
        )

    sets_df.loc[set_mask, "status"] = "SKIPPED"
    _recompute_exercise_status(exercises_df, sets_df, session_id, exercise_id)
    _save_tables(root, sessions_df, exercises_df, sets_df)
    return get_workout_progress(session_id, root)


def skip_exercise(
    session_id: str,
    exercise_id: str,
    data_dir: str | Path = ".",
) -> Dict[str, Any]:
    """Skip all remaining PLANNED sets for an exercise."""
    root = Path(data_dir)
    sessions_df, exercises_df, sets_df = _load_tables(root)
    sess = _get_session_row(sessions_df, session_id)
    if sess["status"] != "IN_PROGRESS":
        raise ValueError(
            f"Cannot skip exercise when session '{session_id}' is '{sess['status']}'."
        )

    ex_mask = (exercises_df["session_id"] == session_id) & (
        exercises_df["exercise_id"] == exercise_id
    )
    if exercises_df[ex_mask].empty:
        raise ValueError(f"Exercise '{exercise_id}' not found in session '{session_id}'.")

    planned_mask = (
        (sets_df["session_id"] == session_id)
        & (sets_df["exercise_id"] == exercise_id)
        & (sets_df["status"] == "PLANNED")
    )
    if not planned_mask.any():
        raise ValueError(f"Exercise '{exercise_id}' has no remaining PLANNED sets to skip.")

    sets_df.loc[planned_mask, "status"] = "SKIPPED"
    _recompute_exercise_status(exercises_df, sets_df, session_id, exercise_id)
    _save_tables(root, sessions_df, exercises_df, sets_df)
    return get_workout_progress(session_id, root)


def pause_workout(
    session_id: str,
    data_dir: str | Path = ".",
    now: Optional[datetime] = None,
) -> Dict[str, Any]:
    """Pause an IN_PROGRESS workout session."""
    root = Path(data_dir)
    sessions_df, exercises_df, sets_df = _load_tables(root)
    sess = _get_session_row(sessions_df, session_id)
    if sess["status"] != "IN_PROGRESS":
        raise ValueError(
            f"Cannot pause session '{session_id}' from status '{sess['status']}'."
        )

    mask = sessions_df["session_id"] == session_id
    sessions_df.loc[mask, "status"] = "PAUSED"
    sessions_df.loc[mask, "paused_at"] = _now_iso(now)
    _save_tables(root, sessions_df, exercises_df, sets_df)
    return get_workout_progress(session_id, root)


def resume_workout(
    session_id: str,
    data_dir: str | Path = ".",
    now: Optional[datetime] = None,
) -> Dict[str, Any]:
    """Resume a PAUSED workout session and accumulate paused duration."""
    root = Path(data_dir)
    sessions_df, exercises_df, sets_df = _load_tables(root)
    sess = _get_session_row(sessions_df, session_id)
    if sess["status"] != "PAUSED":
        raise ValueError(
            f"Cannot resume session '{session_id}' from status '{sess['status']}'."
        )

    resumed_dt = now or datetime.now().replace(microsecond=0)
    paused_at_str = sess["paused_at"]
    extra_paused = 0.0
    if paused_at_str:
        extra_paused = max(0.0, (resumed_dt - _parse_dt(paused_at_str)).total_seconds())
    prev_paused = float(sess["paused_seconds"] or 0.0)

    mask = sessions_df["session_id"] == session_id
    sessions_df.loc[mask, "status"] = "IN_PROGRESS"
    sessions_df.loc[mask, "paused_at"] = ""
    sessions_df.loc[mask, "paused_seconds"] = f"{prev_paused + extra_paused:.1f}"
    _save_tables(root, sessions_df, exercises_df, sets_df)
    return get_workout_progress(session_id, root)


def _compute_active_duration_minutes(sess: pd.Series, end_dt: datetime) -> float:
    start_dt = _parse_dt(sess["start_time"])
    paused_sec = float(sess["paused_seconds"] or 0.0)
    if sess["status"] == "PAUSED" and sess["paused_at"]:
        paused_sec += max(0.0, (end_dt - _parse_dt(sess["paused_at"])).total_seconds())
    active_sec = max(0.0, (end_dt - start_dt).total_seconds() - paused_sec)
    return round(active_sec / 60.0, 2)


def finish_workout(
    session_id: str,
    data_dir: str | Path = ".",
    now: Optional[datetime] = None,
) -> Dict[str, Any]:
    """Finish a workout and record COMPLETED or PARTIALLY_COMPLETED status."""
    root = Path(data_dir)
    sessions_df, exercises_df, sets_df = _load_tables(root)
    sess = _get_session_row(sessions_df, session_id)
    if sess["status"] not in ACTIVE_SESSION_STATUSES:
        raise ValueError(
            f"Cannot finish session '{session_id}' from terminal status '{sess['status']}'."
        )

    sess_sets = sets_df[sets_df["session_id"] == session_id]
    completed_count = int((sess_sets["status"] == "COMPLETED").sum())
    if completed_count == 0:
        raise ValueError(
            f"Cannot finish session '{session_id}' with 0 completed sets. Use abandon_workout() instead."
        )

    # Any remaining PLANNED sets stay uncompleted (marked SKIPPED at finish? No: keep PLANNED or mark SKIPPED?
    # Keeping unlogged sets as PLANNED or marking exercises PARTIALLY_COMPLETED preserves truth without assuming completion).
    all_completed = bool((sess_sets["status"] == "COMPLETED").all())
    final_status = "COMPLETED" if all_completed else "PARTIALLY_COMPLETED"

    end_dt = now or datetime.now().replace(microsecond=0)
    duration_min = _compute_active_duration_minutes(sess, end_dt)

    # Update any IN_PROGRESS exercises that have remaining PLANNED sets to PARTIALLY_COMPLETED
    for eid in exercises_df[exercises_df["session_id"] == session_id]["exercise_id"].tolist():
        ex_sets = sess_sets[sess_sets["exercise_id"] == eid]
        ex_statuses = set(ex_sets["status"].tolist())
        if "COMPLETED" in ex_statuses and ex_statuses != {"COMPLETED"}:
            ex_mask = (exercises_df["session_id"] == session_id) & (
                exercises_df["exercise_id"] == eid
            )
            exercises_df.loc[ex_mask, "status"] = "PARTIALLY_COMPLETED"

    mask = sessions_df["session_id"] == session_id
    sessions_df.loc[mask, "status"] = final_status
    sessions_df.loc[mask, "end_time"] = _now_iso(end_dt)
    sessions_df.loc[mask, "paused_at"] = ""
    sessions_df.loc[mask, "duration_minutes"] = f"{duration_min:.2f}"
    _save_tables(root, sessions_df, exercises_df, sets_df)
    return get_workout_progress(session_id, root)


def abandon_workout(
    session_id: str,
    data_dir: str | Path = ".",
    now: Optional[datetime] = None,
) -> Dict[str, Any]:
    """Abandon an active workout without falsely marking it completed."""
    root = Path(data_dir)
    sessions_df, exercises_df, sets_df = _load_tables(root)
    sess = _get_session_row(sessions_df, session_id)
    if sess["status"] not in ACTIVE_SESSION_STATUSES:
        raise ValueError(
            f"Cannot abandon session '{session_id}' from terminal status '{sess['status']}'."
        )

    end_dt = now or datetime.now().replace(microsecond=0)
    duration_min = _compute_active_duration_minutes(sess, end_dt)

    mask = sessions_df["session_id"] == session_id
    sessions_df.loc[mask, "status"] = "ABANDONED"
    sessions_df.loc[mask, "end_time"] = _now_iso(end_dt)
    sessions_df.loc[mask, "paused_at"] = ""
    sessions_df.loc[mask, "duration_minutes"] = f"{duration_min:.2f}"
    _save_tables(root, sessions_df, exercises_df, sets_df)
    return get_workout_progress(session_id, root)


def get_workout_progress(session_id: str, data_dir: str | Path = ".") -> Dict[str, Any]:
    """Return full session, exercise, and set progress for a session."""
    root = Path(data_dir)
    sessions_df, exercises_df, sets_df = _load_tables(root)
    sess = _get_session_row(sessions_df, session_id).to_dict()
    sess_ex = exercises_df[exercises_df["session_id"] == session_id].copy()
    sess_sets = sets_df[sets_df["session_id"] == session_id].copy()

    return {
        "session": sess,
        "exercises": sess_ex,
        "sets": sess_sets,
        "summary": {
            "total_sets": len(sess_sets),
            "completed_sets": int((sess_sets["status"] == "COMPLETED").sum()),
            "skipped_sets": int((sess_sets["status"] == "SKIPPED").sum()),
            "planned_sets_remaining": int((sess_sets["status"] == "PLANNED").sum()),
        },
    }


def _print_progress(progress: Dict[str, Any]) -> None:
    s = progress["session"]
    sm = progress["summary"]
    print(
        f"\nSession {s['session_id']} | User: {s['user_id']} | Date: {s['workout_date']} | "
        f"Status: {s['status']} | Completed: {sm['completed_sets']}/{sm['total_sets']} sets "
        f"(Skipped: {sm['skipped_sets']}, Remaining: {sm['planned_sets_remaining']})"
    )
    if s["duration_minutes"]:
        print(f"Active Duration: {s['duration_minutes']} min")
    for _, ex in progress["exercises"].iterrows():
        print(
            f"  [{ex['exercise_order']}] {ex['exercise_id']} | Planned: {ex['planned_sets']} sets | Status: {ex['status']}"
        )
        ex_sets = progress["sets"][progress["sets"]["exercise_id"] == ex["exercise_id"]]
        for _, st in ex_sets.iterrows():
            perf = (
                f"{st['actual_reps']} reps @ {st['actual_weight_kg']} kg (RPE {st['actual_rpe']})"
                if st["status"] == "COMPLETED"
                else f"planned {st['planned_reps']}"
            )
            print(f"      Set {st['set_number']}: {st['status']} ({perf})")


def run_interactive_loop(session_id: str, data_dir: str | Path = ".") -> None:
    """Simple offline interactive CLI loop for executing a workout."""
    while True:
        prog = get_workout_progress(session_id, data_dir)
        _print_progress(prog)
        if prog["session"]["status"] in TERMINAL_SESSION_STATUSES:
            print("Session is in terminal state. Exiting.")
            break

        print(
            "\nActions: [1] Log set  [2] Skip set  [3] Skip exercise  "
            "[4] Pause  [5] Resume  [6] Finish  [7] Abandon  [0] Exit"
        )
        choice = input("Select action: ").strip()
        try:
            if choice == "1":
                eid = input("Exercise ID (e.g. EX001): ").strip()
                snum = int(input("Set number: ").strip())
                reps = int(input("Actual reps: ").strip())
                wt = float(input("Actual weight (kg): ").strip())
                rpe = float(input("Actual RPE (1-10): ").strip())
                log_set(session_id, eid, snum, reps, wt, rpe, data_dir)
            elif choice == "2":
                eid = input("Exercise ID: ").strip()
                snum = int(input("Set number: ").strip())
                skip_set(session_id, eid, snum, data_dir)
            elif choice == "3":
                eid = input("Exercise ID: ").strip()
                skip_exercise(session_id, eid, data_dir)
            elif choice == "4":
                pause_workout(session_id, data_dir)
            elif choice == "5":
                resume_workout(session_id, data_dir)
            elif choice == "6":
                finish_workout(session_id, data_dir)
            elif choice == "7":
                abandon_workout(session_id, data_dir)
            elif choice == "0":
                print("Saved session state. You can resume later.")
                break
            else:
                print("Invalid choice.")
        except Exception as exc:
            print(f"Error: {exc}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Step 6: Offline Workout Execution CLI")
    sub = parser.add_subparsers(dest="command", required=True)

    p_start = sub.add_parser("start", help="Start a workout from recommendations CSV")
    p_start.add_argument("--user-id", required=True)
    p_start.add_argument("--as-of-date", default="2026-12-13")
    p_start.add_argument("--data-dir", default=".")
    p_start.add_argument("--recommendation-file", default="today_workout_recommendations.csv")
    p_start.add_argument("--interactive", action="store_true", help="Enter interactive loop after starting")

    p_log = sub.add_parser("log-set", help="Log a completed set")
    p_log.add_argument("--session-id", required=True)
    p_log.add_argument("--exercise-id", required=True)
    p_log.add_argument("--set-number", type=int, required=True)
    p_log.add_argument("--reps", type=int, required=True)
    p_log.add_argument("--weight", type=float, required=True)
    p_log.add_argument("--rpe", type=float, required=True)
    p_log.add_argument("--data-dir", default=".")

    p_skip_s = sub.add_parser("skip-set", help="Skip a planned set")
    p_skip_s.add_argument("--session-id", required=True)
    p_skip_s.add_argument("--exercise-id", required=True)
    p_skip_s.add_argument("--set-number", type=int, required=True)
    p_skip_s.add_argument("--data-dir", default=".")

    p_skip_e = sub.add_parser("skip-exercise", help="Skip remaining sets of an exercise")
    p_skip_e.add_argument("--session-id", required=True)
    p_skip_e.add_argument("--exercise-id", required=True)
    p_skip_e.add_argument("--data-dir", default=".")

    for cmd_name in ["pause", "resume", "finish", "abandon", "status", "interactive"]:
        p = sub.add_parser(cmd_name, help=f"{cmd_name.capitalize()} a workout session")
        p.add_argument("--session-id", required=True)
        p.add_argument("--data-dir", default=".")

    args = parser.parse_args()

    if args.command == "start":
        prog = start_workout(
            user_id=args.user_id,
            as_of_date=args.as_of_date,
            data_dir=args.data_dir,
            recommendation_file=args.recommendation_file,
        )
        _print_progress(prog)
        if args.interactive:
            run_interactive_loop(prog["session"]["session_id"], args.data_dir)
    elif args.command == "log-set":
        _print_progress(
            log_set(
                args.session_id,
                args.exercise_id,
                args.set_number,
                args.reps,
                args.weight,
                args.rpe,
                args.data_dir,
            )
        )
    elif args.command == "skip-set":
        _print_progress(
            skip_set(args.session_id, args.exercise_id, args.set_number, args.data_dir)
        )
    elif args.command == "skip-exercise":
        _print_progress(skip_exercise(args.session_id, args.exercise_id, args.data_dir))
    elif args.command == "pause":
        _print_progress(pause_workout(args.session_id, args.data_dir))
    elif args.command == "resume":
        _print_progress(resume_workout(args.session_id, args.data_dir))
    elif args.command == "finish":
        _print_progress(finish_workout(args.session_id, args.data_dir))
    elif args.command == "abandon":
        _print_progress(abandon_workout(args.session_id, args.data_dir))
    elif args.command == "status":
        _print_progress(get_workout_progress(args.session_id, args.data_dir))
    elif args.command == "interactive":
        run_interactive_loop(args.session_id, args.data_dir)


if __name__ == "__main__":
    main()
