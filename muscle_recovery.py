"""
Muscle Recovery Estimator - offline prototype
Inputs:
  exercises.csv (not directly needed after mapping is built)
  muscle_mapping.csv
  workout_history.csv
  workout_sets.csv
  recovery_checkins.csv (optional, surfaced as a separate caution signal)

This is an explainable heuristic prototype, not a validated physiological model.
Run:
  python muscle_recovery.py --data-dir . --as-of-date 2026-12-13
"""
from pathlib import Path
import argparse
import math
import pandas as pd

# Configurable initial assumptions (hours). Calibrate with real feedback later.
HALF_LIFE_HOURS = {
    "Chest": 36,
    "Back": 40,
    "Legs": 48,
    "Calves": 30,
    "Shoulders": 36,
    "Biceps": 30,
    "Triceps": 30,
    "Core": 24,
    "Forearms": 30,
}
DEFAULT_HALF_LIFE_HOURS = 36
FATIGUE_SCALE = 30.0
BASE_SET_STIMULUS = 6.0

def readiness_band(score):
    if score >= 85:
        return "Ready"
    if score >= 70:
        return "Mostly ready"
    if score >= 50:
        return "Recovering"
    return "Needs recovery"

def calculate_readiness(data_dir, as_of_date, user_id=None):
    data_dir = Path(data_dir)
    mapping = pd.read_csv(data_dir / "muscle_mapping.csv")
    history = pd.read_csv(data_dir / "workout_history.csv", parse_dates=["session_date"])
    sets = pd.read_csv(data_dir / "workout_sets.csv")
    profiles = pd.read_csv(data_dir / "user_profiles.csv")
    checkins_path = data_dir / "recovery_checkins.csv"
    checkins = pd.read_csv(checkins_path, parse_dates=["checkin_date"]) if checkins_path.exists() else pd.DataFrame()

    if user_id is not None:
        profiles = profiles[profiles["user_id"] == user_id].copy()
        history = history[history["user_id"] == user_id].copy()
        sets = sets[sets["user_id"] == user_id].copy()
        if not checkins.empty:
            checkins = checkins[checkins["user_id"] == user_id].copy()

    # Only resistance-training mappings contribute to lifting fatigue.
    mapping = mapping[mapping["involvement"].isin(["Primary", "Secondary"])].copy()
    mapping = mapping[mapping["muscle_group"].isin(["Chest", "Back", "Shoulders", "Biceps", "Triceps", "Legs", "Core", "Forearms"])].copy()
    mapping["mapping_weight"] = pd.to_numeric(mapping["mapping_weight"], errors="coerce").fillna(0)

    history["session_date"] = pd.to_datetime(history["session_date"]).dt.normalize()
    as_of = pd.Timestamp(as_of_date).normalize()
    history = history[(history["session_date"] <= as_of) & (history["session_status"] == "Completed")]

    data = sets.merge(
        history[["session_id", "user_id", "session_date"]],
        on=["session_id", "user_id"], how="inner"
    ).merge(
        mapping[["exercise_id", "muscle_group", "involvement", "mapping_weight"]],
        on="exercise_id", how="inner"
    )

    # A simple per-set stimulus proxy. RPE is effort, not a direct measure of muscle damage.
    data["reps"] = pd.to_numeric(data["reps"], errors="coerce").fillna(10)
    data["rpe"] = pd.to_numeric(data["rpe"], errors="coerce").fillna(7)
    data["rep_factor"] = (data["reps"] / 10.0).clip(0.7, 1.3)
    data["effort_factor"] = (0.85 + 0.15 * (data["rpe"] - 7)).clip(0.7, 1.3)
    data["initial_fatigue"] = (
        BASE_SET_STIMULUS * data["rep_factor"] *
        data["effort_factor"] * data["mapping_weight"]
    )
    data["hours_ago"] = (as_of - data["session_date"]).dt.total_seconds() / 3600.0

    # Exponential decay per muscle group. Sum residual fatigue from all past sets.
    data["half_life_hours"] = data["muscle_group"].map(HALF_LIFE_HOURS).fillna(DEFAULT_HALF_LIFE_HOURS)
    data["remaining_fatigue"] = data["initial_fatigue"] * (
        0.5 ** (data["hours_ago"] / data["half_life_hours"])
    )

    users = profiles["user_id"].drop_duplicates().tolist()
    muscles = sorted(mapping["muscle_group"].dropna().unique().tolist())
    rows = []
    for user_id in users:
        user_data = data[data["user_id"] == user_id]
        for muscle in muscles:
            m = user_data[user_data["muscle_group"] == muscle]
            fatigue = float(m["remaining_fatigue"].sum()) if not m.empty else 0.0
            readiness = 100.0 / (1.0 + fatigue / FATIGUE_SCALE)
            last_date = m["session_date"].max() if not m.empty else pd.NaT
            hours_since = (
                (as_of - last_date).total_seconds() / 3600.0
                if pd.notna(last_date) else None
            )
            rows.append({
                "user_id": user_id,
                "as_of_date": as_of.date().isoformat(),
                "muscle_group": muscle,
                "readiness_score": round(readiness, 1),
                "readiness_band": readiness_band(readiness),
                "remaining_fatigue_points": round(fatigue, 2),
                "last_trained_date": last_date.date().isoformat() if pd.notna(last_date) else "",
                "hours_since_last_trained": round(hours_since, 1) if hours_since is not None else "",
                "assumed_half_life_hours": HALF_LIFE_HOURS.get(muscle, DEFAULT_HALF_LIFE_HOURS),
                "data_type": "SYNTHETIC_INPUT"
            })

    result = pd.DataFrame(rows)

    # Keep whole-body check-ins separate: they are not muscle-specific.
    # Attach the latest check-in for each user as context, without pretending it measures each muscle.
    if not checkins.empty:
        checkins["checkin_date"] = pd.to_datetime(checkins["checkin_date"]).dt.normalize()
        checkins = checkins[checkins["checkin_date"] <= as_of].sort_values("checkin_date")
        latest = checkins.groupby("user_id").tail(1)[[
            "user_id", "checkin_date", "reported_soreness_1_to_5",
            "reported_fatigue_1_to_5", "sleep_hours"
        ]].copy()
        latest["latest_checkin_date"] = latest["checkin_date"].dt.date.astype(str)
        latest = latest.drop(columns=["checkin_date"])
        result = result.merge(latest, on="user_id", how="left")

    return result

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--data-dir", default=".")
    parser.add_argument("--as-of-date", default=pd.Timestamp.today().date().isoformat())
    parser.add_argument("--output", default="muscle_readiness.csv")
    args = parser.parse_args()
    output = calculate_readiness(args.data_dir, args.as_of_date)
    output.to_csv(Path(args.data_dir) / args.output, index=False)
    print(f"Saved {len(output)} muscle readiness rows to {Path(args.data_dir) / args.output}")
