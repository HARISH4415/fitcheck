#!/usr/bin/env python3
"""
Step 5: Subdivision-Based Exercise Selection Engine
Offline, explainable 3-stage recommendation engine:
  Stage A: Subdivision Slot Allocation (previous session + 7d/14d recency-weighted workload)
  Stage B: Exercise Selection (regional emphasis, freshness, diversity, equipment, experience)
  Stage C: Set, Rep, and Rest Allocation (goal, experience, weekly/secondary volume, duration)

User-controlled muscle groups and requested exercise counts are always preserved.
Recovery readiness (from Step 3 `muscle_recovery.py`) is strictly ADVISORY.
All weights, targets, and duration estimates are provisional heuristic assumptions.
"""
from __future__ import annotations

import argparse
from datetime import date, datetime
import json
import math
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Dict, List, Optional, Sequence, Tuple, Union

import numpy as np
import pandas as pd

from muscle_recovery import calculate_readiness
from session_history import (
    extract_subdivision_recommendation_history,
    load_user_recommendation_sessions,
    save_recommendation_session,
)

MUSCLES = [
    "Chest",
    "Back",
    "Shoulders",
    "Biceps",
    "Triceps",
    "Legs",
    "Core",
    "Forearms",
]
MUSCLE_LOOKUP = {m.lower(): m for m in MUSCLES}

GENERIC_SUBDIVISIONS = {
    "Chest (General)",
    "Biceps (General)",
    "All heads",
    "Core",
    "Legs",
    "Shoulder endurance",
    "Lower-body endurance",
}


@dataclass
class SelectionConfig:
    """Configurable provisional assumptions for 3-stage subdivision selection."""

    default_exercises_per_muscle: int = 2

    # Stage A: Recency-weighted subdivision workload weights.
    weight_prev_session: float = 0.60
    weight_7d_volume: float = 0.25
    weight_14d_volume: float = 0.15
    prev_exercise_penalty: float = 10.0
    small_pool_decay_bonus: float = 60.0  # extra decay when subdivision has <= 2 exercises
    base_slot_decay: float = 35.0
    rec_prev_slot_penalty: float = 35.0
    rec_older_slot_penalty: float = 10.0
    rec_history_window: int = 3

    # Stage B: Exercise scoring weights (must sum to 1.0).
    weight_subdivision_fit: float = 0.50
    weight_freshness: float = 0.30
    weight_profile_fit: float = 0.20
    same_equipment_penalty: float = 18.0

    # Repetition avoidance (sessions ago -> freshness 0-100).
    recent_sessions_lookback: int = 5
    consecutive_session_freshness: float = 10.0
    two_sessions_ago_freshness: float = 45.0
    three_sessions_ago_freshness: float = 70.0
    four_sessions_ago_freshness: float = 85.0

    # Stage C: Weekly volume targets (soft optimization targets) & rest durations.
    weekly_volume_targets: Dict[str, float] = field(
        default_factory=lambda: {
            "Muscle hypertrophy": 10.0,
            "Strength": 8.0,
            "General fitness": 6.0,
        }
    )
    default_weekly_volume_target: float = 8.0
    advisory_low_readiness_threshold: float = 70.0

    rest_seconds_by_goal: Dict[str, Tuple[int, int]] = field(
        default_factory=lambda: {
            "Strength": (180, 120),  # (compound_sec, isolation_sec)
            "Muscle hypertrophy": (120, 75),
            "General fitness": (75, 60),
        }
    )
    set_execution_seconds: int = 45
    transition_seconds_per_exercise: int = 90

    def validate(self) -> None:
        total_b = self.weight_subdivision_fit + self.weight_freshness + self.weight_profile_fit
        if abs(total_b - 1.0) > 1e-6:
            raise ValueError(f"Stage B weights must sum to 1.0, got {total_b:.4f}")


def parse_muscle_requests(
    raw_input: Union[Dict[str, int], Sequence[str], str],
    default_count: int = 2,
) -> Dict[str, int]:
    """Parse user-selected muscle groups and requested exercise counts."""
    requests: Dict[str, int] = {}

    if isinstance(raw_input, dict):
        items = list(raw_input.items())
        for k, v in items:
            canon = MUSCLE_LOOKUP.get(str(k).strip().lower())
            if not canon:
                raise ValueError(f"Invalid muscle group '{k}'. Valid: {', '.join(MUSCLES)}")
            cnt = int(v)
            if cnt < 1:
                raise ValueError(f"Exercise count for '{canon}' must be >= 1, got {cnt}.")
            requests[canon] = cnt
        if not requests:
            raise ValueError("At least one muscle group must be selected.")
        return requests

    if isinstance(raw_input, str):
        tokens = [t.strip() for t in raw_input.split(",") if t.strip()]
    else:
        tokens = []
        for item in raw_input:
            tokens.extend([t.strip() for t in str(item).split(",") if t.strip()])

    if not tokens:
        raise ValueError(f"At least one muscle group must be selected. Valid: {', '.join(MUSCLES)}")

    for tok in tokens:
        if ":" in tok:
            name_part, cnt_part = tok.split(":", 1)
            try:
                cnt = int(cnt_part.strip())
            except ValueError as exc:
                raise ValueError(
                    f"Exercise count for '{name_part.strip()}' must be an integer, got '{cnt_part.strip()}'."
                ) from exc
        else:
            name_part, cnt = tok, default_count

        if cnt < 1:
            raise ValueError(f"Exercise count for '{name_part}' must be >= 1, got {cnt}.")
        low = name_part.strip().lower()
        if low == "all":
            for m in MUSCLES:
                requests[m] = cnt
        elif low in MUSCLE_LOOKUP:
            requests[MUSCLE_LOOKUP[low]] = cnt
        else:
            raise ValueError(
                f"Invalid muscle group '{name_part}'. Valid: {', '.join(MUSCLES)}, or 'all'."
            )
    return requests


def _get_deduplicated_subdivision_mapping(mapping_df: pd.DataFrame) -> pd.DataFrame:
    """Deduplicate (exercise_id, muscle_group, muscle_detail) preserving Primary over Secondary."""
    mmap = mapping_df[mapping_df["muscle_group"].isin(MUSCLES)].copy()
    mmap["mapping_weight"] = (
        pd.to_numeric(mmap["mapping_weight"], errors="coerce").fillna(0.0).clip(0.0, 1.0)
    )
    mmap["is_primary"] = (
        mmap["involvement"].astype(str).str.strip().isin(["Primary", "Primary/focus"])
    )
    mmap["muscle_detail"] = mmap["muscle_detail"].astype(str).str.strip()
    return mmap.groupby(["exercise_id", "muscle_group", "muscle_detail"], as_index=False).agg(
        is_primary=("is_primary", "max"), mapping_weight=("mapping_weight", "max")
    )


def _get_deduplicated_muscle_mapping(mapping_df: pd.DataFrame) -> pd.DataFrame:
    """Deduplicate (exercise_id, muscle_group) for broad muscle volume."""
    sub = _get_deduplicated_subdivision_mapping(mapping_df)
    return sub.groupby(["exercise_id", "muscle_group"], as_index=False).agg(
        is_primary=("is_primary", "max"), mapping_weight=("mapping_weight", "max")
    )


VALID_MOVEMENT_TYPES = {"Compound", "Isolation"}


def _build_exercise_catalog(
    exercises_df: pd.DataFrame, mapping_df: pd.DataFrame
) -> pd.DataFrame:
    """Build resistance exercise catalog and validate movement_type."""
    if "movement_type" not in exercises_df.columns:
        raise ValueError("exercises.csv is missing required 'movement_type' column.")

    sub_map = _get_deduplicated_subdivision_mapping(mapping_df)
    broad_map = _get_deduplicated_muscle_mapping(mapping_df)

    records: List[Dict[str, Any]] = []
    for ex in exercises_df.itertuples(index=False):
        if str(ex.category).strip().lower() == "cardio":
            continue
        mtype = str(ex.movement_type).strip()
        if mtype not in VALID_MOVEMENT_TYPES:
            raise ValueError(
                f"Invalid movement_type '{ex.movement_type}' for exercise '{ex.exercise_id}'. "
                f"Supported: {sorted(VALID_MOVEMENT_TYPES)}."
            )
        ex_sub = sub_map[sub_map["exercise_id"] == ex.exercise_id]
        ex_broad = broad_map[broad_map["exercise_id"] == ex.exercise_id]
        if ex_broad.empty:
            continue

        prim_muscles = sorted(ex_broad[ex_broad["is_primary"]]["muscle_group"].tolist())
        sec_muscles = sorted(ex_broad[~ex_broad["is_primary"]]["muscle_group"].tolist())
        broad_weights = dict(zip(ex_broad["muscle_group"], ex_broad["mapping_weight"]))

        prim_subs_by_group: Dict[str, List[str]] = {}
        sec_subs_by_group: Dict[str, List[str]] = {}
        for _, r in ex_sub.iterrows():
            mg, det = r["muscle_group"], r["muscle_detail"]
            if r["is_primary"]:
                prim_subs_by_group.setdefault(mg, []).append(det)
            else:
                sec_subs_by_group.setdefault(mg, []).append(det)

        records.append(
            {
                "exercise_id": ex.exercise_id,
                "exercise_name": ex.exercise_name,
                "category": ex.category,
                "equipment": ex.equipment,
                "movement_type": mtype,
                "suggested_sets_raw": ex.suggested_sets,
                "suggested_reps_raw": ex.suggested_reps_or_duration,
                "primary_muscles": prim_muscles,
                "secondary_muscles": sec_muscles,
                "broad_weights": broad_weights,
                "primary_subdivisions": prim_subs_by_group,
                "secondary_subdivisions": sec_subs_by_group,
                "sub_rows": ex_sub.to_dict("records"),
            }
        )
    return pd.DataFrame(records)


def _get_exercise_history_info(
    user_id: str,
    as_of: pd.Timestamp,
    history_df: pd.DataFrame,
    sets_df: pd.DataFrame,
    lookback: int,
) -> Tuple[Dict[str, int], Dict[str, str]]:
    hist = history_df[
        (history_df["user_id"] == user_id)
        & (history_df["session_status"].astype(str).str.lower() == "completed")
        & (history_df["session_date"] <= as_of)
    ].sort_values(["session_date", "session_id"], ascending=[False, False])
    if hist.empty:
        return {}, {}

    user_sets = sets_df[sets_df["user_id"] == user_id].merge(
        hist[["session_id", "session_date"]], on="session_id", how="inner"
    )
    last_dates = (
        user_sets.groupby("exercise_id")["session_date"].max().dt.date.astype(str).to_dict()
    )
    recent_sessions = hist.head(lookback)["session_id"].tolist()
    recency: Dict[str, int] = {}
    for idx, sid in enumerate(recent_sessions, start=1):
        for eid in user_sets[user_sets["session_id"] == sid]["exercise_id"].unique():
            if eid not in recency:
                recency[eid] = idx
    return recency, last_dates


def _compute_subdivision_history(
    user_id: str,
    as_of: pd.Timestamp,
    history_df: pd.DataFrame,
    sets_df: pd.DataFrame,
    sub_map: pd.DataFrame,
    broad_map: Optional[pd.DataFrame] = None,
) -> Tuple[Dict[Tuple[str, str], Dict[str, Any]], Dict[str, Dict[str, Any]]]:
    """Compute previous-session, 7d, and 14d effective sets & previous-session metadata."""
    hist = history_df[
        (history_df["user_id"] == user_id)
        & (history_df["session_status"].astype(str).str.lower() == "completed")
        & (history_df["session_date"] <= as_of)
    ].sort_values(["session_date", "session_id"], ascending=[False, False])

    stats: Dict[Tuple[str, str], Dict[str, Any]] = {}
    prev_meta: Dict[str, Dict[str, Any]] = {}
    if hist.empty:
        return stats, prev_meta

    joined = (
        sets_df[sets_df["user_id"] == user_id]
        .merge(hist[["session_id", "session_date"]], on="session_id", how="inner")
        .merge(sub_map, on="exercise_id", how="inner")
    )
    if joined.empty:
        return stats, prev_meta

    broad_joined = None
    if broad_map is not None:
        broad_joined = (
            sets_df[sets_df["user_id"] == user_id]
            .merge(hist[["session_id", "session_date"]], on="session_id", how="inner")
            .merge(broad_map, on="exercise_id", how="inner")
        )

    # Find immediately previous session per muscle_group (any session where muscle_group was Primary or Secondary).
    prev_session_by_group: Dict[str, str] = {}
    for mg in MUSCLES:
        mg_rows = joined[joined["muscle_group"] == mg].sort_values(
            ["session_date", "session_id"], ascending=[False, False]
        )
        if not mg_rows.empty:
            prev_sid = str(mg_rows.iloc[0]["session_id"])
            prev_date = mg_rows.iloc[0]["session_date"].date().isoformat()
            prev_session_by_group[mg] = prev_sid
            broad_prev_eff = 0.0
            if broad_joined is not None:
                b_rows = broad_joined[
                    (broad_joined["muscle_group"] == mg) & (broad_joined["session_id"] == prev_sid)
                ]
                broad_prev_eff = round(float(b_rows["mapping_weight"].sum()), 2)
            prev_meta[mg] = {
                "prev_session_id": prev_sid,
                "prev_session_date": prev_date,
                "prev_broad_eff_sets": broad_prev_eff,
            }

    d7_start = as_of - pd.Timedelta(days=6)
    d14_start = as_of - pd.Timedelta(days=13)
    d7_prev_end = as_of - pd.Timedelta(days=7)

    for (mg, det), grp in joined.groupby(["muscle_group", "muscle_detail"]):
        prev_sid = prev_session_by_group.get(mg)
        prev_rows = grp[grp["session_id"] == prev_sid] if prev_sid else grp.iloc[0:0]
        non_prev = grp[grp["session_id"] != prev_sid] if prev_sid else grp

        r7_excl = non_prev[(non_prev["session_date"] >= d7_start) & (non_prev["session_date"] <= as_of)]
        r8_14_excl = non_prev[(non_prev["session_date"] >= d14_start) & (non_prev["session_date"] <= d7_prev_end)]

        r7_total = grp[(grp["session_date"] >= d7_start) & (grp["session_date"] <= as_of)]
        r14_total = grp[(grp["session_date"] >= d14_start) & (grp["session_date"] <= as_of)]
        last_dt = grp["session_date"].max()
        days_since = float((as_of - last_dt).days) if pd.notna(last_dt) else 30.0

        stats[(mg, det)] = {
            "prev_eff_sets": round(float(prev_rows["mapping_weight"].sum()), 2),
            "prev_exercises": int(prev_rows["exercise_id"].nunique()),
            "recent_7d_excl_prev": round(float(r7_excl["mapping_weight"].sum()), 2),
            "prior_8_to_14d_excl_prev": round(float(r8_14_excl["mapping_weight"].sum()), 2),
            "vol_7d": round(float(r7_total["mapping_weight"].sum()), 2),
            "vol_14d": round(float(r14_total["mapping_weight"].sum()), 2),
            "last_trained_date": last_dt.date().isoformat() if pd.notna(last_dt) else "Never",
            "days_since": days_since,
        }
    return stats, prev_meta


def _compute_weekly_broad_sets(
    user_id: str,
    as_of: pd.Timestamp,
    history_df: pd.DataFrame,
    sets_df: pd.DataFrame,
    broad_map: pd.DataFrame,
) -> Dict[str, float]:
    hist = history_df[
        (history_df["user_id"] == user_id)
        & (history_df["session_status"].astype(str).str.lower() == "completed")
        & (history_df["session_date"] >= as_of - pd.Timedelta(days=6))
        & (history_df["session_date"] <= as_of)
    ]
    if hist.empty:
        return {m: 0.0 for m in MUSCLES}
    joined = (
        sets_df[sets_df["user_id"] == user_id]
        .merge(hist[["session_id"]], on="session_id", how="inner")
        .merge(broad_map, on="exercise_id", how="inner")
    )
    grouped = joined.groupby("muscle_group")["mapping_weight"].sum().to_dict()
    return {m: round(float(grouped.get(m, 0.0)), 2) for m in MUSCLES}


def _freshness_score(sessions_ago: Optional[int], cfg: SelectionConfig) -> float:
    if sessions_ago is None:
        return 100.0
    if sessions_ago == 1:
        return cfg.consecutive_session_freshness
    if sessions_ago == 2:
        return cfg.two_sessions_ago_freshness
    if sessions_ago == 3:
        return cfg.three_sessions_ago_freshness
    if sessions_ago == 4:
        return cfg.four_sessions_ago_freshness
    return 100.0


def _parse_base_sets(raw_val: Any) -> int:
    if pd.isna(raw_val):
        return 3
    s = str(raw_val).strip()
    if "-" in s:
        parts = s.split("-")
        try:
            return int(round((int(parts[0]) + int(parts[1])) / 2.0))
        except ValueError:
            return 3
    try:
        return int(float(s))
    except ValueError:
        return 3


def _prescribe_sets_reps_rest(
    base_sets: int,
    raw_reps: Any,
    experience_level: str,
    goal: str,
    is_compound: bool,
    broad_vol_7d: float,
    today_broad_eff: float,
    weekly_target: float,
    cfg: SelectionConfig,
) -> Tuple[int, str, int, float]:
    """Stage C: Calculate exercise-specific sets, rep range, rest seconds, and duration."""
    if experience_level == "Beginner":
        sets_out = 3 if is_compound else 2
    elif experience_level == "Intermediate":
        sets_out = max(3, base_sets) if is_compound else max(2, min(3, base_sets))
    else:  # Advanced
        sets_out = 4 if is_compound else max(3, base_sets)

    # Adjust sets for recent weekly + today secondary volume (never below 2 sets).
    projected_after = broad_vol_7d + today_broad_eff + sets_out
    if projected_after > weekly_target + 1.0 or today_broad_eff >= 3.0:
        sets_out = max(2, sets_out - 1)
    elif broad_vol_7d == 0.0 and is_compound and experience_level in {"Intermediate", "Advanced"}:
        sets_out = min(4, sets_out + 1)

    raw_reps_str = "" if pd.isna(raw_reps) else str(raw_reps).strip()
    if any(tok in raw_reps_str.lower() for tok in ["sec", "min", "side", "arm", "leg", "direction"]):
        reps_out = raw_reps_str
    elif goal == "Strength":
        reps_out = "5-8" if is_compound else "8-10"
    elif goal == "Muscle hypertrophy":
        reps_out = "8-12" if is_compound else (raw_reps_str if raw_reps_str else "10-15")
    elif goal == "General fitness":
        reps_out = raw_reps_str if raw_reps_str else "12-15"
    else:
        reps_out = raw_reps_str or "8-12"

    comp_rest, iso_rest = cfg.rest_seconds_by_goal.get(goal, (90, 60))
    rest_sec = comp_rest if is_compound else iso_rest
    est_min = round(
        (sets_out * cfg.set_execution_seconds + max(0, sets_out - 1) * rest_sec + cfg.transition_seconds_per_exercise) / 60.0,
        1,
    )
    return sets_out, reps_out, rest_sec, est_min


def _has_valid_matching(
    slots: Sequence[str],
    sub_exercise_ids: Dict[str, set[str]],
    allowed_ids: set[str],
) -> bool:
    """Return True iff every slot in `slots` can be assigned a distinct exercise in `allowed_ids`."""
    if not slots:
        return True
    match_ex_to_slot: Dict[str, int] = {}

    def _dfs(slot_idx: int, seen_ex: set[str]) -> bool:
        det = slots[slot_idx]
        for eid in sorted(sub_exercise_ids.get(det, set()) & allowed_ids):
            if eid in seen_ex:
                continue
            seen_ex.add(eid)
            if eid not in match_ex_to_slot or _dfs(match_ex_to_slot[eid], seen_ex):
                match_ex_to_slot[eid] = slot_idx
                return True
        return False

    for i in range(len(slots)):
        if not _dfs(i, set()):
            return False
    return True


def _allocate_subdivision_slots(
    muscle_group: str,
    requested_count: int,
    available_catalog: pd.DataFrame,
    sub_history: Dict[Tuple[str, str], Dict[str, Any]],
    cfg: SelectionConfig,
    rec_sub_history: Optional[Dict[str, Dict[str, int]]] = None,
) -> Tuple[List[str], Dict[str, Dict[str, Any]], List[Dict[str, Any]], List[str]]:
    """Stage A: Distribute requested_count slots using exact bipartite matching feasibility."""
    warnings: List[str] = []

    sub_exercise_ids: Dict[str, set[str]] = {}
    unique_group_exercise_ids: set[str] = set()
    for ex in available_catalog.itertuples(index=False):
        subs = ex.primary_subdivisions.get(muscle_group, [])
        if subs:
            unique_group_exercise_ids.add(ex.exercise_id)
            for det in subs:
                sub_exercise_ids.setdefault(det, set()).add(ex.exercise_id)

    sub_exercise_counts = {det: len(eids) for det, eids in sub_exercise_ids.items()}
    if not sub_exercise_counts:
        warnings.append(f"No primary exercises available for '{muscle_group}' with current equipment.")
        return [], {}, [], warnings

    regional_subs = [s for s in sub_exercise_counts if s not in GENERIC_SUBDIVISIONS]
    generic_subs = [s for s in sub_exercise_counts if s in GENERIC_SUBDIVISIONS]

    ordered_pool = sorted(regional_subs) if regional_subs else sorted(generic_subs)
    fallback_pool = sorted(generic_subs) if regional_subs else []

    scores: Dict[str, float] = {}
    details_table: Dict[str, Dict[str, Any]] = {}
    for det in sorted(sub_exercise_counts):
        st = sub_history.get(
            (muscle_group, det),
            {
                "prev_eff_sets": 0.0,
                "prev_exercises": 0,
                "recent_7d_excl_prev": 0.0,
                "prior_8_to_14d_excl_prev": 0.0,
                "vol_7d": 0.0,
                "vol_14d": 0.0,
                "last_trained_date": "Never",
                "days_since": 30.0,
            },
        )
        weighted_load = (
            cfg.weight_prev_session * st["prev_eff_sets"]
            + cfg.weight_7d_volume * st["recent_7d_excl_prev"]
            + cfg.weight_14d_volume * st["prior_8_to_14d_excl_prev"]
        )
        neglect_bonus = min(15.0, st["days_since"])
        rec_st = (rec_sub_history or {}).get(det, {"prev_rec_slots": 0, "older_rec_slots": 0})
        rec_penalty = (
            cfg.rec_prev_slot_penalty * rec_st["prev_rec_slots"]
            + cfg.rec_older_slot_penalty * rec_st["older_rec_slots"]
        )
        need_score = (
            100.0
            - 14.0 * weighted_load
            - cfg.prev_exercise_penalty * st["prev_exercises"]
            - rec_penalty
            + neglect_bonus
        )
        if det in GENERIC_SUBDIVISIONS and regional_subs:
            need_score -= 40.0
        scores[det] = round(need_score, 2)
        details_table[det] = {
            **st,
            "available_exercises": sub_exercise_counts[det],
            "initial_need_score": round(need_score, 2),
            "score_after_slots": [],
        }

    allocated_slots: List[str] = []
    total_unique_available = len(unique_group_exercise_ids)
    target_total = min(requested_count, total_unique_available)
    if target_total < requested_count:
        warnings.append(
            f"Requested {requested_count} exercises for {muscle_group}, but only {total_unique_available} distinct exercises exist."
        )

    allocation_trace: List[Dict[str, Any]] = []
    for slot_idx in range(1, target_total + 1):
        # Exact bipartite matching check guarantees every allocated slot can receive a distinct exercise ID.
        eligible = [
            det
            for det in ordered_pool
            if _has_valid_matching(allocated_slots + [det], sub_exercise_ids, unique_group_exercise_ids)
        ]
        if not eligible:
            eligible = [
                det
                for det in fallback_pool
                if _has_valid_matching(allocated_slots + [det], sub_exercise_ids, unique_group_exercise_ids)
            ]
        if not eligible:
            break

        best_det = max(
            eligible,
            key=lambda d: (scores[d], sub_exercise_counts[d], d),
        )
        score_before = round(scores[best_det], 2)
        allocated_slots.append(best_det)

        decay = cfg.base_slot_decay + (
            cfg.small_pool_decay_bonus if sub_exercise_counts[best_det] <= 2 else 0.0
        )
        scores[best_det] = round(scores[best_det] - decay, 2)
        details_table[best_det]["score_after_slots"].append(scores[best_det])

        st_best = details_table[best_det]
        allocation_trace.append(
            {
                "slot": slot_idx,
                "subdivision": best_det,
                "score_before": score_before,
                "score_after": scores[best_det],
                "reason": (
                    f"Highest need ({score_before:.1f}) among feasible subdivisions "
                    f"(prev={st_best['prev_eff_sets']:.1f}, 7d={st_best['vol_7d']:.1f}, 14d={st_best['vol_14d']:.1f})."
                ),
            }
        )

    return allocated_slots, details_table, allocation_trace, warnings


def _load_user_profile(root: Path, user_id: str) -> Tuple[Dict[str, Any], bool]:
    """Load only the specified user's profile; raise ValueError if missing or invalid."""
    if not isinstance(user_id, str) or not user_id.strip():
        raise ValueError("user_id must be a non-empty string.")
    uid = user_id.strip()
    profiles = pd.read_csv(root / "user_profiles.csv")
    user_row = profiles[profiles["user_id"].astype(str) == uid]
    if user_row.empty:
        raise ValueError(f"User ID '{uid}' not found in user_profiles.csv")
    has_eq_col = "available_equipment" in profiles.columns
    return user_row.iloc[0].to_dict(), has_eq_col


def _load_user_history_and_sets(
    root: Path, user_id: str
) -> Tuple[pd.DataFrame, pd.DataFrame]:
    """Load only the specified user's workout history and sets."""
    history_df = pd.read_csv(root / "workout_history.csv", parse_dates=["session_date"])
    history_df["session_date"] = pd.to_datetime(history_df["session_date"]).dt.normalize()
    history_df = history_df[history_df["user_id"].astype(str) == user_id].copy()

    sets_df = pd.read_csv(root / "workout_sets.csv")
    sets_df = sets_df[sets_df["user_id"].astype(str) == user_id].copy()
    return history_df, sets_df


def select_workout(
    user_id: str,
    as_of_date: str,
    selected_muscles: Union[Dict[str, int], Sequence[str], str],
    data_dir: str | Path = ".",
    available_equipment: Optional[Sequence[str]] = None,
    config: Optional[SelectionConfig] = None,
) -> Dict[str, Any]:
    """Run the 3-stage subdivision-based recommendation engine for a single user."""
    cfg = config or SelectionConfig()
    cfg.validate()
    muscle_requests = parse_muscle_requests(
        selected_muscles, default_count=cfg.default_exercises_per_muscle
    )

    root = Path(data_dir)
    as_of = pd.Timestamp(as_of_date).normalize()
    warnings: List[str] = []

    profile, has_eq_col = _load_user_profile(root, user_id)
    user_id = str(profile["user_id"])

    exercises_df = pd.read_csv(root / "exercises.csv")
    mapping_df = pd.read_csv(root / "muscle_mapping.csv")
    history_df, sets_df = _load_user_history_and_sets(root, user_id)

    # Advisory recovery calculation isolated to this single user (never excludes exercises).
    user_readiness = calculate_readiness(root, as_of.date().isoformat(), user_id=user_id)
    readiness_map: Dict[str, Dict[str, Any]] = {}
    for _, row in user_readiness.iterrows():
        readiness_map[str(row["muscle_group"])] = {
            "readiness_score": float(row["readiness_score"]),
            "readiness_band": str(row["readiness_band"]),
            "last_trained_date": (
                str(row["last_trained_date"])
                if pd.notna(row["last_trained_date"]) and str(row["last_trained_date"]).strip()
                else "Never"
            ),
        }

    # General check-in soreness alerts.
    safety_alerts: List[str] = []
    general_checkin_info: Dict[str, Any] = {}
    if not user_readiness.empty and "reported_soreness_1_to_5" in user_readiness.columns:
        sample = user_readiness.iloc[0]
        sore = sample.get("reported_soreness_1_to_5")
        fat = sample.get("reported_fatigue_1_to_5")
        sleep = sample.get("sleep_hours")
        cdate = sample.get("latest_checkin_date")
        if pd.notna(sore) or pd.notna(fat):
            general_checkin_info = {
                "latest_checkin_date": str(cdate) if pd.notna(cdate) else "Unknown",
                "soreness": int(sore) if pd.notna(sore) else None,
                "fatigue": int(fat) if pd.notna(fat) else None,
                "sleep_hours": float(sleep) if pd.notna(sleep) else None,
            }
            if pd.notna(sore) and float(sore) >= 5:
                safety_alerts.append(
                    f"SAFETY WARNING (General Check-In {general_checkin_info['latest_checkin_date']}): Severe whole-body soreness (5/5)."
                )
            elif pd.notna(sore) and float(sore) >= 4:
                warnings.append(
                    f"General soreness note ({general_checkin_info['latest_checkin_date']}): Whole-body soreness is {int(sore)}/5 (not muscle-specific)."
                )

    # Equipment filtering.
    if available_equipment is not None:
        allowed_eq = {e.strip().lower() for e in available_equipment if e.strip()}
    elif has_eq_col and pd.notna(profile.get("available_equipment")):
        allowed_eq = {
            e.strip().lower() for e in str(profile["available_equipment"]).split(";") if e.strip()
        }
    else:
        allowed_eq = set(exercises_df["equipment"].dropna().astype(str).str.strip().str.lower().unique())
        warnings.append(
            "user_profiles.csv has no 'available_equipment' column; assuming all equipment in exercises.csv is available."
        )

    catalog = _build_exercise_catalog(exercises_df, mapping_df)
    available_catalog = catalog[
        catalog["equipment"].astype(str).str.strip().str.lower().isin(allowed_eq)
    ].copy()

    sub_map = _get_deduplicated_subdivision_mapping(mapping_df)
    broad_map = _get_deduplicated_muscle_mapping(mapping_df)
    sub_history, prev_session_meta = _compute_subdivision_history(
        user_id, as_of, history_df, sets_df, sub_map, broad_map
    )
    weekly_broad_sets = _compute_weekly_broad_sets(user_id, as_of, history_df, sets_df, broad_map)
    recency_map, last_dates_map = _get_exercise_history_info(
        user_id, as_of, history_df, sets_df, cfg.recent_sessions_lookback
    )

    exp_level = str(profile["experience_level"])
    goal = str(profile["goal"])
    target_duration = float(profile["session_duration_target_min"])
    weekly_target = cfg.weekly_volume_targets.get(goal, cfg.default_weekly_volume_target)

    # Stage A: Allocate subdivision slots for each requested muscle group.
    allocation_plan: List[Tuple[str, str]] = []
    initial_allocation: Dict[str, Dict[str, int]] = {}
    final_allocation: Dict[str, Dict[str, int]] = {mg: {} for mg in muscle_requests}
    allocation_traces: Dict[str, List[Dict[str, Any]]] = {}
    subdivision_history_summary: Dict[str, Dict[str, Dict[str, Any]]] = {}

    rec_sessions, rec_hist_warns = load_user_recommendation_sessions(
        root, user_id, as_of_date=as_of.date().isoformat()
    )
    warnings.extend(rec_hist_warns)

    for mg, req_cnt in muscle_requests.items():
        rec_sub_hist = extract_subdivision_recommendation_history(
            rec_sessions, mg, recent_window=cfg.rec_history_window
        )
        slots, det_table, trace, alloc_warns = _allocate_subdivision_slots(
            mg, req_cnt, available_catalog, sub_history, cfg, rec_sub_history=rec_sub_hist
        )
        warnings.extend(alloc_warns)
        subdivision_history_summary[mg] = det_table
        allocation_traces[mg] = trace
        dist: Dict[str, int] = {}
        for s in slots:
            allocation_plan.append((mg, s))
            dist[s] = dist.get(s, 0) + 1
        initial_allocation[mg] = dist

    # Stage B & C: Select distinct exercises for each allocated slot & assign sets/reps/rest.
    selected_rows: List[Dict[str, Any]] = []
    used_exercise_ids: set[str] = set()
    used_equipment_by_group: Dict[str, set[str]] = {mg: set() for mg in muscle_requests}
    today_broad_eff: Dict[str, float] = {m: 0.0 for m in MUSCLES}
    total_duration_min = 0.0

    # Precompute subdivision -> exercise_id map per muscle group so Stage B preserves matching feasibility.
    group_sub_ex_ids: Dict[str, Dict[str, set[str]]] = {mg: {} for mg in muscle_requests}
    group_all_ex_ids: Dict[str, set[str]] = {mg: set() for mg in muscle_requests}
    for ex in available_catalog.itertuples(index=False):
        for mg in muscle_requests:
            subs = ex.primary_subdivisions.get(mg, [])
            if subs:
                group_all_ex_ids[mg].add(ex.exercise_id)
                for det in subs:
                    group_sub_ex_ids[mg].setdefault(det, set()).add(ex.exercise_id)

    for idx_plan, (mg, target_sub) in enumerate(allocation_plan):
        rank = idx_plan + 1
        remaining_slots_for_mg = [
            s for j, (m_j, s) in enumerate(allocation_plan) if j > idx_plan and m_j == mg
        ]

        # Candidate exercises targeting (mg, target_sub) as Primary, not yet selected,
        # and preserving bipartite matching feasibility for all remaining slots of mg.
        def _find_candidates(sub_name: str, enforce_feasibility: bool = True) -> List[Dict[str, Any]]:
            cands: List[Dict[str, Any]] = []
            for ex in available_catalog.itertuples(index=False):
                if ex.exercise_id in used_exercise_ids:
                    continue
                if sub_name not in ex.primary_subdivisions.get(mg, []):
                    continue
                if enforce_feasibility and remaining_slots_for_mg:
                    rem_allowed = group_all_ex_ids[mg] - used_exercise_ids - {ex.exercise_id}
                    if not _has_valid_matching(remaining_slots_for_mg, group_sub_ex_ids[mg], rem_allowed):
                        continue

                is_regional = sub_name not in GENERIC_SUBDIVISIONS
                sub_fit = 100.0 if is_regional else 75.0
                freshness = _freshness_score(recency_map.get(ex.exercise_id), cfg)
                is_compound = ex.movement_type == "Compound"
                if exp_level == "Beginner":
                    prof_fit = 90.0 if ex.equipment in {"Bodyweight", "Dumbbell", "Cable"} else 70.0
                elif exp_level == "Intermediate":
                    prof_fit = 88.0 if is_compound else 82.0
                else:
                    prof_fit = 95.0 if is_compound else 82.0

                score = (
                    cfg.weight_subdivision_fit * sub_fit
                    + cfg.weight_freshness * freshness
                    + cfg.weight_profile_fit * prof_fit
                )
                if ex.equipment in used_equipment_by_group[mg]:
                    score -= cfg.same_equipment_penalty

                cands.append(
                    {
                        "ex": ex,
                        "is_compound": is_compound,
                        "freshness": freshness,
                        "score": round(score, 2),
                    }
                )
            return cands

        cands = _find_candidates(target_sub)
        actual_sub = target_sub
        fallback_used = False
        if not cands:
            # Prefer regional primary subdivisions before generic subdivisions; never secondary-only.
            mg_subs = sorted(subdivision_history_summary.get(mg, {}))
            ordered_alts = [s for s in mg_subs if s not in GENERIC_SUBDIVISIONS] + [
                s for s in mg_subs if s in GENERIC_SUBDIVISIONS
            ]
            for alt_sub in ordered_alts:
                alt_cands = _find_candidates(alt_sub)
                if alt_cands:
                    cands = alt_cands
                    actual_sub = alt_sub
                    fallback_used = True
                    warnings.append(
                        f"Redistributed slot for {mg} ({target_sub} -> {actual_sub}) due to exhausted distinct exercises."
                    )
                    break
        if not cands:
            warnings.append(f"Could not fill slot #{rank} for {mg} ({target_sub}) without duplicating exercises.")
            continue

        best = max(cands, key=lambda c: (c["score"], -recency_map.get(c["ex"].exercise_id, 99), c["ex"].exercise_id))
        ex = best["ex"]
        used_exercise_ids.add(ex.exercise_id)
        used_equipment_by_group[mg].add(ex.equipment)
        final_allocation[mg][actual_sub] = final_allocation[mg].get(actual_sub, 0) + 1

        # Stage C: Sets, reps, rest, and duration.
        base_sets = _parse_base_sets(ex.suggested_sets_raw)
        sug_sets, sug_reps, rest_sec, est_min = _prescribe_sets_reps_rest(
            base_sets=base_sets,
            raw_reps=ex.suggested_reps_raw,
            experience_level=exp_level,
            goal=goal,
            is_compound=best["is_compound"],
            broad_vol_7d=weekly_broad_sets.get(mg, 0.0),
            today_broad_eff=today_broad_eff.get(mg, 0.0),
            weekly_target=weekly_target,
            cfg=cfg,
        )

        # Accumulate today's effective sets across all involved broad muscles.
        eff_parts: List[str] = []
        for pm in ex.primary_muscles:
            w = ex.broad_weights.get(pm, 1.0)
            today_broad_eff[pm] = round(today_broad_eff.get(pm, 0.0) + sug_sets * w, 2)
            eff_parts.append(f"{pm}: {sug_sets * w:.1f} direct")
        for sm in ex.secondary_muscles:
            w = ex.broad_weights.get(sm, 0.5)
            today_broad_eff[sm] = round(today_broad_eff.get(sm, 0.0) + sug_sets * w, 2)
            eff_parts.append(f"{sm}: {sug_sets * w:.1f} sec")

        # Advisory recovery warnings (never exclude exercises).
        rec_warns: List[str] = []
        for m in ex.primary_muscles + ex.secondary_muscles:
            r_info = readiness_map.get(m)
            if r_info and r_info["readiness_score"] < cfg.advisory_low_readiness_threshold:
                role = "primary" if m in ex.primary_muscles else "secondary"
                rec_warns.append(
                    f"{m} ({role}) heuristic readiness {r_info['readiness_score']:.1f}% ({r_info['readiness_band']})"
                )

        sub_st = subdivision_history_summary[mg].get(actual_sub, {})
        fb_note = f" [redistributed from {target_sub}]" if fallback_used else ""
        reason = (
            f"Allocated to {mg} -> {actual_sub}{fb_note} (prev={sub_st.get('prev_eff_sets', 0.0):.1f}, "
            f"7d={sub_st.get('vol_7d', 0.0):.1f}, 14d={sub_st.get('vol_14d', 0.0):.1f}); "
            f"type={ex.movement_type}; equipment={ex.equipment}; freshness={best['freshness']:.0f}."
        )

        total_duration_min = round(total_duration_min + est_min, 1)
        selected_rows.append(
            {
                "user_id": user_id,
                "as_of_date": as_of.date().isoformat(),
                "exercise_rank": len(selected_rows) + 1,
                "exercise_id": ex.exercise_id,
                "exercise_name": ex.exercise_name,
                "target_muscle": mg,
                "target_subdivision": actual_sub,
                "movement_type": ex.movement_type,
                "primary_muscles": "; ".join(ex.primary_muscles),
                "secondary_muscles": "; ".join(ex.secondary_muscles) if ex.secondary_muscles else "None",
                "suggested_sets": sug_sets,
                "suggested_reps": sug_reps,
                "rest_duration_sec": rest_sec,
                "estimated_duration_min": est_min,
                "effective_sets_contribution": "; ".join(eff_parts),
                "selection_score": best["score"],
                "exercise_freshness": best["freshness"],
                "last_performed_date": last_dates_map.get(ex.exercise_id, "Never"),
                "recovery_warning": "; ".join(rec_warns) if rec_warns else "None",
                "selection_reason": reason,
            }
        )

    if total_duration_min > target_duration:
        warnings.append(
            f"Estimated duration ({total_duration_min:.1f} min) exceeds target ({target_duration:.0f} min) to honor all requested exercise counts."
        )

    columns = [
        "user_id",
        "as_of_date",
        "exercise_rank",
        "exercise_id",
        "exercise_name",
        "target_muscle",
        "target_subdivision",
        "movement_type",
        "primary_muscles",
        "secondary_muscles",
        "suggested_sets",
        "suggested_reps",
        "rest_duration_sec",
        "estimated_duration_min",
        "effective_sets_contribution",
        "selection_score",
        "exercise_freshness",
        "last_performed_date",
        "recovery_warning",
        "selection_reason",
    ]
    rec_df = pd.DataFrame(selected_rows, columns=columns)
    delivered_counts = {
        mg: (len(rec_df[rec_df["target_muscle"] == mg]) if not rec_df.empty else 0)
        for mg in muscle_requests
    }

    # Broad vs subdivision volume interaction notes.
    broad_vs_sub_notes: List[str] = []
    for mg in muscle_requests:
        b_vol = weekly_broad_sets.get(mg, 0.0)
        if b_vol >= weekly_target:
            neglected_subs = [
                det
                for det, st in subdivision_history_summary[mg].items()
                if det not in GENERIC_SUBDIVISIONS and st["vol_7d"] == 0.0
            ]
            if neglected_subs:
                broad_vs_sub_notes.append(
                    f"{mg}: broad 7d volume is high ({b_vol:.1f}/{weekly_target:.1f}), but neglected subdivision(s) "
                    f"{neglected_subs} kept Stage A priority while Stage C trimmed set counts to manage broad fatigue."
                )

    # Console report.
    report_lines = [
        "=" * 80,
        f"SUBDIVISION-BASED WORKOUT RECOMMENDATION | User: {user_id} | Date: {as_of.date().isoformat()}",
        "=" * 80,
        "1. USER PROFILE & REQUESTED vs DELIVERED COUNTS:",
        f"   Experience: {exp_level} | Goal: {goal} | Target Duration: {target_duration:.0f} min | Weekly Target: {weekly_target:.1f} eff. sets",
    ]
    for mg, req_cnt in muscle_requests.items():
        pm = prev_session_meta.get(mg, {"prev_session_id": "None", "prev_session_date": "None", "prev_broad_eff_sets": 0.0})
        report_lines.append(
            f"   - {mg:10s}: Requested={req_cnt} | Delivered={delivered_counts[mg]} | "
            f"Initial Alloc={initial_allocation[mg]} | Final Alloc={final_allocation[mg]}"
        )
        report_lines.append(
            f"     Prev Session: {pm['prev_session_id']} ({pm['prev_session_date']}) | "
            f"Broad Prev Eff Sets={pm['prev_broad_eff_sets']:.1f} | Broad 7d={weekly_broad_sets.get(mg, 0.0):.1f}/{weekly_target:.1f}"
        )

    report_lines.extend(["", "2. SUBDIVISION WORKLOAD HISTORY & ALLOCATION TRACE:"])
    for mg in muscle_requests:
        report_lines.append(f"   [{mg}]")
        for det, st in subdivision_history_summary[mg].items():
            report_lines.append(
                f"     - {det:20s} | Prev: {st['prev_eff_sets']:4.1f} ({st['prev_exercises']} ex) | "
                f"7d: {st['vol_7d']:4.1f} | 14d: {st['vol_14d']:4.1f} | "
                f"InitNeed: {st['initial_need_score']:5.1f} | AfterSlots: {st['score_after_slots']}"
            )
        for tr in allocation_traces[mg]:
            report_lines.append(
                f"       Slot #{tr['slot']} -> {tr['subdivision']} ({tr['score_before']} -> {tr['score_after']}): {tr['reason']}"
            )

    if safety_alerts:
        report_lines.extend(["", "3. SAFETY ALERTS:"])
        for a in safety_alerts:
            report_lines.append(f"   ! {a}")

    report_lines.extend(["", "4. RECOMMENDED WORKOUT:"])
    for row in selected_rows:
        report_lines.append(
            f"   #{row['exercise_rank']} [{row['exercise_id']}] {row['exercise_name']} ({row['movement_type']}) "
            f"| {row['target_muscle']} -> {row['target_subdivision']} "
            f"| {row['suggested_sets']} sets x {row['suggested_reps']} (Rest {row['rest_duration_sec']}s, Est {row['estimated_duration_min']}m)"
        )
        report_lines.append(f"      Primary: {row['primary_muscles']} | Secondary: {row['secondary_muscles']}")
        report_lines.append(f"      Why: {row['selection_reason']}")
        if row["recovery_warning"] != "None":
            report_lines.append(f"      ADVISORY RECOVERY WARNING: {row['recovery_warning']}")

    for bn in broad_vs_sub_notes:
        report_lines.append(f"   * Broad vs Subdivision Note: {bn}")

    report_lines.extend(
        [
            "",
            f"5. ESTIMATED WORKING-SET & TRANSITION DURATION: {total_duration_min:.1f} min (Target: {target_duration:.0f} min; excludes general warm-up and optional warm-up sets)",
            "",
            "6. ADVISORY NOTES & LIMITATIONS:",
            "   - User-selected muscle groups and exercise counts are always honored.",
            "   - Duration estimate covers working sets and transitions only (excludes general warm-up and optional warm-up sets).",
            "   - Readiness percentages are heuristic estimates from synthetic data, not medically validated.",
        ]
    )
    for w in warnings:
        report_lines.append(f"   - {w}")
    report_lines.append("=" * 80)

    return {
        "recommendations_df": rec_df,
        "report_text": "\n".join(report_lines),
        "metadata": {
            "user_id": user_id,
            "as_of_date": as_of.date().isoformat(),
            "user_profile": profile,
            "requested_counts": muscle_requests,
            "delivered_counts": delivered_counts,
            "initial_allocation": initial_allocation,
            "final_allocation": final_allocation,
            "allocated_distribution": final_allocation,
            "allocation_traces": allocation_traces,
            "subdivision_history": subdivision_history_summary,
            "previous_sessions": prev_session_meta,
            "broad_vs_subdivision_notes": broad_vs_sub_notes,
            "readiness_summary": {m: readiness_map.get(m) for m in muscle_requests},
            "today_broad_effective_sets": {m: v for m, v in today_broad_eff.items() if v > 0},
            "weekly_broad_existing_sets": {m: weekly_broad_sets.get(m, 0.0) for m in muscle_requests},
            "safety_alerts": safety_alerts,
            "total_estimated_duration_min": total_duration_min,
            "warnings": warnings,
        },
    }


def _to_json_safe(obj: Any) -> Any:
    """Recursively sanitize objects into strict JSON-serializable Python types."""
    if obj is None or isinstance(obj, (bool, str)):
        return obj
    if isinstance(obj, np.bool_):
        return bool(obj)
    if isinstance(obj, (int, np.integer)):
        return int(obj)
    if isinstance(obj, (float, np.floating)):
        val = float(obj)
        return None if (math.isnan(val) or math.isinf(val)) else val
    if isinstance(obj, (pd.Timestamp, datetime, date)):
        return obj.isoformat()
    if isinstance(obj, Path):
        return str(obj)
    if isinstance(obj, pd.DataFrame):
        return [_to_json_safe(row) for row in obj.to_dict("records")]
    if isinstance(obj, pd.Series):
        return _to_json_safe(obj.to_dict())
    if isinstance(obj, dict):
        return {str(k): _to_json_safe(v) for k, v in obj.items()}
    if isinstance(obj, (list, tuple)):
        return [_to_json_safe(v) for v in obj]
    if isinstance(obj, set):
        return [_to_json_safe(v) for v in sorted(obj)]
    try:
        if pd.isna(obj):
            return None
    except (TypeError, ValueError):
        pass
    raise TypeError(
        f"Unsupported non-JSON-serializable type in recommendation response: {type(obj).__name__}"
    )


def _build_json_payload(raw: Dict[str, Any]) -> Dict[str, Any]:
    meta = raw["metadata"]
    df = raw["recommendations_df"]
    rec_exercises = df.to_dict("records") if not df.empty else []

    availability_warnings = [
        w
        for w in meta.get("warnings", [])
        if "distinct exercises exist" in w
        or "No primary exercises" in w
        or "Redistributed" in w
    ]

    payload = {
        "user_id": meta["user_id"],
        "as_of_date": meta["as_of_date"],
        "user_profile": meta["user_profile"],
        "requested_counts": meta["requested_counts"],
        "delivered_counts": meta["delivered_counts"],
        "subdivision_allocations": {
            "initial": meta["initial_allocation"],
            "final": meta["final_allocation"],
        },
        "recommended_exercises": rec_exercises,
        "estimated_duration_min": meta["total_estimated_duration_min"],
        "recovery_advisories": {
            "readiness_summary": meta["readiness_summary"],
            "safety_alerts": meta["safety_alerts"],
            "exercise_warnings": [
                {
                    "exercise_id": ex["exercise_id"],
                    "exercise_name": ex["exercise_name"],
                    "recovery_warning": ex["recovery_warning"],
                }
                for ex in rec_exercises
                if str(ex.get("recovery_warning", "None")) != "None"
            ],
        },
        "availability_warnings": availability_warnings,
        "warnings": meta["warnings"],
        "metadata": meta,
        "report_text": raw["report_text"],
        "summary_report_text": _format_normal_report(raw),
    }
    return _to_json_safe(payload)


def recommend_workout(
    user_id: str,
    selected_muscles: Union[Dict[str, int], Sequence[str], str],
    as_of_date: Optional[str] = None,
    data_dir: Optional[Union[str, Path]] = None,
    available_equipment: Optional[Sequence[str]] = None,
    config: Optional[SelectionConfig] = None,
    save_session: bool = False,
    request_id: Optional[str] = None,
) -> Dict[str, Any]:
    """
    Application-facing single-user recommendation interface.

    Receives an authenticated `user_id` and `selected_muscles`, loads only that
    user's profile/history/recovery/recommendation-session data, never prompts on
    stdin/stdout, and returns a strictly JSON-serializable Python dictionary.
    """
    resolved_date = as_of_date or pd.Timestamp.today().date().isoformat()
    resolved_dir = Path(data_dir) if data_dir is not None else Path(__file__).resolve().parent

    raw = select_workout(
        user_id=user_id,
        as_of_date=resolved_date,
        selected_muscles=selected_muscles,
        data_dir=resolved_dir,
        available_equipment=available_equipment,
        config=config,
    )
    sanitized = _build_json_payload(raw)
    if save_session:
        record, sess_path, _ = save_recommendation_session(
            resolved_dir, sanitized, request_id=request_id
        )
        sanitized["session_id"] = record["session_id"]
        sanitized["session_file"] = str(sess_path)
        sanitized["status"] = record["status"]
    return sanitized


CONFIG_FILE = "gymcore_config.json"


def _resolve_cli_user_id(data_dir: str | Path, cli_user_id: Optional[str]) -> str:
    """Resolve active user ID from --user-id override or local gymcore_config.json."""
    if cli_user_id is not None and str(cli_user_id).strip():
        uid = str(cli_user_id).strip()
        _load_user_profile(Path(data_dir), uid)
        return uid

    cfg_path = Path(data_dir) / CONFIG_FILE
    if not cfg_path.exists():
        raise ValueError(
            f"No active user ID configured. Pass --user-id <USER_ID> or create "
            f"{cfg_path} with {{\"active_user_id\": \"<USER_ID>\"}}."
        )
    try:
        data = json.loads(cfg_path.read_text(encoding="utf-8-sig"))
    except json.JSONDecodeError as exc:
        raise ValueError(
            f"Invalid JSON in {cfg_path}: {exc}. Expected {{\"active_user_id\": \"<USER_ID>\"}}."
        ) from exc

    uid = str(data.get("active_user_id", "")).strip() if isinstance(data, dict) else ""
    if not uid:
        raise ValueError(
            f"Missing 'active_user_id' in {cfg_path}. Expected {{\"active_user_id\": \"<USER_ID>\"}}."
        )
    _load_user_profile(Path(data_dir), uid)
    return uid


def _collect_interactive_inputs(
    user_id: str,
) -> Optional[Dict[str, int]]:
    """Interactively collect muscle groups, exercise counts, and confirmation for `user_id`."""
    while True:
        print("=" * 50)
        print("             GYMCORE WORKOUT GENERATOR")
        print("=" * 50)
        print(f"Active User: {user_id}")

        # Muscle selection (no User ID prompt)
        print("\nAvailable Muscle Groups:")
        for idx, mg in enumerate(MUSCLES, start=1):
            print(f"{idx}. {mg}")
        print()

        while True:
            raw_count = input("How many muscle groups do you want to train today? ").strip()
            try:
                num_groups = int(raw_count)
            except ValueError:
                print("Error: Please enter a valid integer.")
                continue
            if num_groups < 1 or num_groups > len(MUSCLES):
                print(f"Error: Please enter a number between 1 and {len(MUSCLES)}.")
                continue
            break

        selected: Dict[str, int] = {}
        for i in range(1, num_groups + 1):
            print()
            while True:
                raw_mg = input(f"Select muscle group {i}: ").strip()
                if raw_mg.lstrip("+-").isdigit() and raw_mg:
                    idx_num = int(raw_mg)
                    if 1 <= idx_num <= len(MUSCLES):
                        canon = MUSCLES[idx_num - 1]
                    else:
                        print(
                            f"Error: Invalid muscle number '{raw_mg}'. Choose 1-{len(MUSCLES)} or a muscle name."
                        )
                        continue
                else:
                    canon = MUSCLE_LOOKUP.get(raw_mg.lower())
                    if not canon:
                        print(
                            f"Error: Unknown muscle group '{raw_mg}'. Choose 1-{len(MUSCLES)} or: {', '.join(MUSCLES)}."
                        )
                        continue
                if canon in selected:
                    print(f"Error: '{canon}' has already been selected. Choose a different muscle group.")
                    continue
                break

            while True:
                raw_ex_cnt = input(f"Number of exercises for {canon}: ").strip()
                try:
                    ex_cnt = int(raw_ex_cnt)
                except ValueError:
                    print(f"Error: Exercise count for {canon} must be an integer.")
                    continue
                if ex_cnt < 1:
                    print(f"Error: Exercise count for {canon} must be at least 1.")
                    continue
                selected[canon] = ex_cnt
                break

        # Step 3: Confirmation
        print()
        print("=" * 50)
        print("                 WORKOUT SUMMARY")
        print("=" * 50)
        print()
        print(f"User ID: {user_id}")
        print("\nSelected Muscle Groups:")
        for mg, cnt in selected.items():
            label = "exercise" if cnt == 1 else "exercises"
            print(f"{mg:12s}: {cnt} {label}")
        print(f"\nTotal Requested Exercises: {sum(selected.values())}")
        print()

        while True:
            confirm = input("Generate workout? (Y/N): ").strip().lower()
            if confirm in {"y", "yes"}:
                return selected
            if confirm in {"n", "no"}:
                while True:
                    action = input("Restart input collection or exit? (R/E): ").strip().lower()
                    if action in {"r", "restart"}:
                        break
                    if action in {"e", "exit"}:
                        print("Workout generation cancelled.")
                        return None
                    print("Please enter 'R' to restart or 'E' to exit.")
                break
            print("Please enter 'Y' or 'N'.")


def _format_normal_report(result: Dict[str, Any]) -> str:
    """Format concise user-facing workout summary (normal mode)."""
    meta = result["metadata"]
    df = result["recommendations_df"]
    lines = [
        "=" * 64,
        f"GYMCORE WORKOUT PLAN | User: {meta['user_id']} | Date: {meta['as_of_date']}",
        "=" * 64,
        "Selected Muscle Groups (Requested vs Delivered):",
    ]
    for mg, req in meta["requested_counts"].items():
        deliv = meta["delivered_counts"].get(mg, 0)
        lines.append(f"  - {mg}: {deliv}/{req} exercises")

    lines.append("\nRecommended Exercises:")
    for mg in meta["requested_counts"]:
        mg_rows = df[df["target_muscle"] == mg] if not df.empty else df
        lines.append(f"  [{mg}]")
        if mg_rows.empty:
            lines.append("    (No exercises selected)")
            continue
        for _, r in mg_rows.iterrows():
            lines.append(
                f"    #{r['exercise_rank']} [{r['exercise_id']}] {r['exercise_name']} "
                f"({r['movement_type']}) | {r['target_subdivision']} | "
                f"{r['suggested_sets']} sets x {r['suggested_reps']} | Rest {r['rest_duration_sec']}s"
            )

    lines.append(
        f"\nEstimated Duration: {meta['total_estimated_duration_min']:.1f} min "
        "(working sets & transitions; excludes warm-ups)"
    )

    rec_warnings = []
    if not df.empty:
        for _, r in df.iterrows():
            if str(r["recovery_warning"]) != "None":
                rec_warnings.append(f"[{r['exercise_id']}] {r['exercise_name']}: {r['recovery_warning']}")
    if meta.get("safety_alerts") or rec_warnings:
        lines.append("\nRecovery Warnings (Advisory):")
        for sa in meta.get("safety_alerts", []):
            lines.append(f"  ! {sa}")
        for rw in rec_warnings:
            lines.append(f"  - {rw}")

    avail_warnings = [w for w in meta.get("warnings", []) if "distinct exercises exist" in w or "No primary exercises" in w or "Redistributed" in w]
    if avail_warnings:
        lines.append("\nAvailability Warnings:")
        for aw in avail_warnings:
            lines.append(f"  - {aw}")

    lines.append("=" * 64)
    return "\n".join(lines)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Step 5: Subdivision-Based Offline Exercise Selection Engine"
    )
    parser.add_argument("--user-id", default=None, help="User ID from user_profiles.csv (required in non-interactive mode)")
    parser.add_argument("--as-of-date", default="2026-12-13", help="YYYY-MM-DD")
    parser.add_argument(
        "--muscles",
        nargs="+",
        default=None,
        help="Muscle groups with optional counts, e.g. --muscles Chest:3 Triceps:2. Omit for interactive mode.",
    )
    parser.add_argument("--data-dir", default=".", help="Directory containing CSV datasets")
    parser.add_argument("--available-equipment", default=None, help="Comma-separated equipment list")
    parser.add_argument("--output", default="today_workout_recommendations.csv")
    parser.add_argument("--verbose", action="store_true", help="Show full diagnostic report")
    args = parser.parse_args()

    eq_list = (
        [e.strip() for e in args.available_equipment.split(",") if e.strip()]
        if args.available_equipment
        else None
    )

    if args.muscles is None:
        # Interactive mode: resolve active user ID from --user-id or gymcore_config.json
        try:
            user_id = _resolve_cli_user_id(args.data_dir, args.user_id)
        except ValueError as exc:
            print(f"Validation error: {exc}", file=sys.stderr)
            sys.exit(1)
        try:
            muscle_input = _collect_interactive_inputs(user_id)
        except (EOFError, KeyboardInterrupt):
            print("\nWorkout generation cancelled.")
            sys.exit(0)
        if muscle_input is None:
            sys.exit(0)
    else:
        # Non-interactive mode: --user-id is mandatory unless configured in gymcore_config.json
        if not args.user_id and not (Path(args.data_dir) / CONFIG_FILE).exists():
            parser.error("the following arguments are required: --user-id (or configure active_user_id in gymcore_config.json)")
        try:
            user_id = _resolve_cli_user_id(args.data_dir, args.user_id)
        except ValueError as exc:
            print(f"Validation error: {exc}", file=sys.stderr)
            sys.exit(1)
        muscle_input = args.muscles

    try:
        result = select_workout(
            user_id=user_id,
            as_of_date=args.as_of_date,
            selected_muscles=muscle_input,
            data_dir=args.data_dir,
            available_equipment=eq_list,
        )
    except ValueError as exc:
        print(f"Validation error: {exc}", file=sys.stderr)
        sys.exit(1)
    out_path = Path(args.data_dir) / args.output
    result["recommendations_df"].to_csv(out_path, index=False)
    record, sess_path, _ = save_recommendation_session(args.data_dir, _build_json_payload(result))
    if args.verbose:
        print(result["report_text"])
    else:
        print(_format_normal_report(result))
    print(f"\nSaved {len(result['recommendations_df'])} row(s) to {out_path}")
    print(f"Saved session {record['session_id']} to {sess_path}")


if __name__ == "__main__":
    main()
