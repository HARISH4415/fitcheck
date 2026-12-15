#!/usr/bin/env python3
"""
Persistent Per-User Workout Recommendation Session History (JSONL).

Stores generated workout recommendations (status = "recommended") separately
from actual completed workout history (workout_history.csv / workout_sets.csv).
Never treats recommended sets as completed sets.
"""
from __future__ import annotations

from datetime import datetime
import json
import os
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

SESSIONS_DIR_NAME = "gymcore_sessions"
SESSIONS_FILENAME = "sessions.jsonl"
REQUIRED_RECORD_KEYS = {
    "session_id",
    "user_id",
    "recommendation_date",
    "selected_muscles",
    "subdivision_allocations",
    "status",
}


def get_user_sessions_path(data_dir: str | Path, user_id: str) -> Path:
    """Return `<data_dir>/gymcore_sessions/<user_id>/sessions.jsonl`."""
    safe_uid = str(user_id).strip()
    if not safe_uid:
        raise ValueError("user_id must be non-empty for session storage.")
    return Path(data_dir) / SESSIONS_DIR_NAME / safe_uid / SESSIONS_FILENAME


def load_user_recommendation_sessions(
    data_dir: str | Path,
    user_id: str,
    as_of_date: Optional[str] = None,
) -> Tuple[List[Dict[str, Any]], List[str]]:
    """
    Load valid saved recommendation sessions for `user_id` only.

    Malformed lines are skipped with a warning without corrupting valid history.
    If `as_of_date` is provided, only sessions with `recommendation_date <= as_of_date`
    are returned (in chronological order).
    """
    path = get_user_sessions_path(data_dir, user_id)
    if not path.exists():
        return [], []

    sessions: List[Dict[str, Any]] = []
    warnings: List[str] = []
    malformed_count = 0

    with path.open("r", encoding="utf-8") as fh:
        for line in fh:
            stripped = line.strip()
            if not stripped:
                continue
            try:
                rec = json.loads(stripped)
            except json.JSONDecodeError:
                malformed_count += 1
                continue
            if not isinstance(rec, dict) or not REQUIRED_RECORD_KEYS.issubset(rec.keys()):
                malformed_count += 1
                continue
            if str(rec.get("user_id")) != str(user_id):
                malformed_count += 1
                continue
            if as_of_date is not None and str(rec.get("recommendation_date", "")) > str(as_of_date):
                continue
            sessions.append(rec)

    if malformed_count > 0:
        warnings.append(
            f"Skipped {malformed_count} malformed session record(s) in {path.name}."
        )
    return sessions, warnings


def extract_subdivision_recommendation_history(
    sessions: List[Dict[str, Any]],
    muscle_group: str,
    recent_window: int = 3,
) -> Dict[str, Dict[str, int]]:
    """
    For `muscle_group`, retrieve its most recent previous recommendation's subdivision
    counts (`prev_slots`) and earlier recent counts (`older_slots`).

    Sessions that did not include `muscle_group` are ignored so each muscle group
    maintains an independent recommendation history.
    """
    relevant = [
        s
        for s in sessions
        if muscle_group in s.get("subdivision_allocations", {}).get("final", {})
    ]
    if not relevant:
        return {}

    prev_session = relevant[-1]
    prev_final = prev_session["subdivision_allocations"]["final"].get(muscle_group, {})

    older_sessions = relevant[:-1][-(max(0, recent_window - 1)) :]
    older_counts: Dict[str, int] = {}
    for sess in older_sessions:
        dist = sess["subdivision_allocations"]["final"].get(muscle_group, {})
        for det, cnt in dist.items():
            older_counts[det] = older_counts.get(det, 0) + int(cnt)

    all_subs = set(prev_final.keys()) | set(older_counts.keys())
    return {
        det: {
            "prev_rec_slots": int(prev_final.get(det, 0)),
            "older_rec_slots": int(older_counts.get(det, 0)),
        }
        for det in all_subs
    }


def save_recommendation_session(
    data_dir: str | Path,
    payload: Dict[str, Any],
    request_id: Optional[str] = None,
    now: Optional[datetime] = None,
) -> Tuple[Dict[str, Any], Path, bool]:
    """
    Append a recommendation session record to `<data_dir>/gymcore_sessions/<user_id>/sessions.jsonl`.

    Prevents duplicate saves when `request_id` already exists in the user's file.
    Returns `(record, path, created_new)`.
    """
    user_id = str(payload["user_id"])
    rec_date = str(payload["as_of_date"])
    path = get_user_sessions_path(data_dir, user_id)
    path.parent.mkdir(parents=True, exist_ok=True)

    existing, _ = load_user_recommendation_sessions(data_dir, user_id)
    if request_id is not None:
        for rec in existing:
            if rec.get("request_id") == request_id:
                return rec, path, False

    seq = len(existing) + 1
    date_compact = rec_date.replace("-", "")
    session_id = f"REC-{user_id}-{date_compact}-{seq:04d}"
    existing_ids = {r.get("session_id") for r in existing}
    while session_id in existing_ids:
        seq += 1
        session_id = f"REC-{user_id}-{date_compact}-{seq:04d}"

    ts = (now or datetime.now().replace(microsecond=0)).isoformat()
    record: Dict[str, Any] = {
        "session_id": session_id,
        "request_id": request_id,
        "user_id": user_id,
        "recommendation_date": rec_date,
        "timestamp": ts,
        "status": "recommended",
        "selected_muscles": list(payload["requested_counts"].keys()),
        "requested_counts": payload["requested_counts"],
        "delivered_counts": payload["delivered_counts"],
        "estimated_duration_min": payload["estimated_duration_min"],
        "subdivision_allocations": payload["subdivision_allocations"],
        "recommended_exercises": [
            {
                "exercise_id": ex["exercise_id"],
                "exercise_name": ex["exercise_name"],
                "target_muscle": ex["target_muscle"],
                "target_subdivision": ex["target_subdivision"],
                "movement_type": ex["movement_type"],
                "suggested_sets": ex["suggested_sets"],
                "suggested_reps": ex["suggested_reps"],
                "rest_duration_sec": ex["rest_duration_sec"],
                "estimated_duration_min": ex["estimated_duration_min"],
            }
            for ex in payload["recommended_exercises"]
        ],
    }

    line = json.dumps(record, allow_nan=False) + "\n"
    with path.open("a", encoding="utf-8") as fh:
        fh.write(line)
        fh.flush()
        os.fsync(fh.fileno())

    return record, path, True
