#!/usr/bin/env python3
"""
Step 4: Muscle Group Prioritization Engine
Offline, explainable heuristic. Uses the Step 3 readiness output plus workout history,
sets, exercise-to-muscle mapping, and user profiles.

Important: all score weights and weekly targets are provisional modeling assumptions.
They are not validated physiological thresholds.
"""
from pathlib import Path
import argparse
import pandas as pd
import numpy as np

MUSCLES = ["Chest", "Back", "Shoulders", "Biceps", "Triceps", "Legs", "Core", "Forearms"]

# Provisional weekly effective-set targets by stated training goal.
WEEKLY_SET_TARGETS = {
    "Muscle hypertrophy": 10.0,
    "Strength": 8.0,
    "General fitness": 6.0,
}
DEFAULT_TARGET = 8.0

def safe_days_since(value, as_of):
    if pd.isna(value) or str(value).strip() == "":
        return 14.0
    d = (as_of - pd.to_datetime(value).normalize()).days
    return max(0.0, float(d))

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--data-dir", default=".")
    parser.add_argument("--as-of-date", default=None, help="YYYY-MM-DD; defaults to latest workout/readiness date")
    args = parser.parse_args()
    root = Path(args.data_dir)

    profiles = pd.read_csv(root / "user_profiles.csv")
    history = pd.read_csv(root / "workout_history.csv", parse_dates=["session_date"])
    sets = pd.read_csv(root / "workout_sets.csv")
    mapping = pd.read_csv(root / "muscle_mapping.csv")
    readiness_path = root / "muscle_readiness.csv"
    if not readiness_path.exists():
        readiness_path = root / "muscle_readiness_2026-12-13.csv"
    readiness = pd.read_csv(readiness_path, parse_dates=["as_of_date", "last_trained_date"])

    if args.as_of_date:
        as_of = pd.Timestamp(args.as_of_date).normalize()
    else:
        dates = [history["session_date"].max(), readiness["as_of_date"].max()]
        as_of = max(d for d in dates if pd.notna(d)).normalize()

    history["session_date"] = pd.to_datetime(history["session_date"]).dt.normalize()
    history = history[history["session_status"].astype(str).str.lower().eq("completed")].copy()

    # Effective sets: primary = 1.0, secondary = 0.5 (initial assumptions from mapping).
    muscle_map = mapping[mapping["muscle_group"].isin(MUSCLES)].copy()
    muscle_map["mapping_weight"] = pd.to_numeric(muscle_map["mapping_weight"], errors="coerce").fillna(0)
    joined = sets.merge(
        muscle_map[["exercise_id", "muscle_group", "involvement", "mapping_weight"]],
        on="exercise_id", how="inner"
    )
    joined = joined.merge(
        history[["session_id", "session_date", "session_status"]],
        on="session_id", how="inner"
    )
    joined["effective_sets"] = joined["mapping_weight"].clip(lower=0, upper=1)
    joined["session_date"] = pd.to_datetime(joined["session_date"]).dt.normalize()

    rows = []
    for profile in profiles.itertuples(index=False):
        uid = profile.user_id
        goal = str(profile.goal)
        target = WEEKLY_SET_TARGETS.get(goal, DEFAULT_TARGET)
        user_rows = readiness[
            (readiness["user_id"] == uid) &
            (readiness["muscle_group"].isin(MUSCLES))
        ]
        user_work = joined[joined["user_id"] == uid]

        for muscle in MUSCLES:
            r = user_rows[user_rows["muscle_group"] == muscle]
            if r.empty:
                continue
            r = r.iloc[0]
            ready = float(r["readiness_score"])
            muscle_work = user_work[user_work["muscle_group"] == muscle]

            last7 = muscle_work[
                (muscle_work["session_date"] >= as_of - pd.Timedelta(days=6)) &
                (muscle_work["session_date"] <= as_of)
            ]
            last14 = muscle_work[
                (muscle_work["session_date"] >= as_of - pd.Timedelta(days=13)) &
                (muscle_work["session_date"] <= as_of)
            ]

            volume_7d = float(last7["effective_sets"].sum())
            sessions_7d = int(last7["session_id"].nunique())
            sessions_14d = int(last14["session_id"].nunique())
            days_since = safe_days_since(r["last_trained_date"], as_of)

            # Normalize each signal to 0-100. Higher means greater training priority.
            volume_need = max(0.0, min(100.0, (target - volume_7d) / target * 100.0))
            frequency_target = 2.0 if goal == "Muscle hypertrophy" else 1.5
            frequency_need = max(0.0, min(100.0, (frequency_target - sessions_7d) / frequency_target * 100.0))
            neglect_need = max(0.0, min(100.0, days_since / 7.0 * 100.0))

            # Readiness is a positive contribution, while the other signals measure need.
            raw_score = (
                0.35 * ready +
                0.30 * volume_need +
                0.20 * neglect_need +
                0.15 * frequency_need
            )

            # Recovery gate: do not recommend training a muscle with a low readiness score.
            if ready < 50:
                score = 0.0
                status = "Recovery required"
            else:
                score = round(raw_score, 1)
                if ready < 70:
                    status = "Train cautiously"
                elif score >= 70:
                    status = "High priority"
                elif score >= 45:
                    status = "Moderate priority"
                else:
                    status = "Low priority"

            rows.append({
                "user_id": uid,
                "as_of_date": as_of.date().isoformat(),
                "goal": goal,
                "muscle_group": muscle,
                "priority_score": score,
                "priority_status": status,
                "readiness_score": round(ready, 1),
                "effective_sets_last_7d": round(volume_7d, 1),
                "weekly_set_target_assumption": target,
                "sessions_last_7d": sessions_7d,
                "sessions_last_14d": sessions_14d,
                "days_since_last_trained": round(days_since, 1),
                "volume_need_score": round(volume_need, 1),
                "frequency_need_score": round(frequency_need, 1),
                "neglect_score": round(neglect_need, 1),
                "data_type": "SYNTHETIC_INPUT"
            })

    out = pd.DataFrame(rows)
    out = out.sort_values(["user_id", "priority_score"], ascending=[True, False])
    out.to_csv(root / "muscle_priorities.csv", index=False)
    print(f"Saved {len(out)} muscle-priority rows to {root / 'muscle_priorities.csv'}")
    print("\\nTop priorities for first user:")
    print(out[out["user_id"] == profiles.iloc[0]["user_id"]][
        ["muscle_group", "priority_score", "priority_status", "readiness_score",
         "effective_sets_last_7d", "days_since_last_trained"]
    ].to_string(index=False))

if __name__ == "__main__":
    main()
