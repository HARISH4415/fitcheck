# FITCHECK Supabase Setup

FITCHECK works out of the box in persistent local mode and syncs seamlessly with Supabase once connected.

## 1. Create Schema & Prepopulate Schedule

1. Open your Supabase project dashboard -> **SQL Editor**.
2. Paste and run [`001_initial_schema.sql`](migrations/001_initial_schema.sql).
   This creates all 8 tables (`users_profiles`, `workout_days`, `exercises`, `workout_exercises`, `workout_sessions`, `workout_sets`, `body_weight_logs`, `personal_records`), Row Level Security policies, triggers, Realtime publication, and seeds the Mon–Sun schedule and 29 exercises.

## 2. Connect FITCHECK to Supabase

You can connect in either of two ways:

- **In-app**: Open **Profile -> Cloud Sync (Supabase)** and enter your **Project URL** and **Anon Key**.
- **At build/run time**:
  ```bash
  flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
  ```
