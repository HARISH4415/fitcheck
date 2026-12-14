-- FITCHECK: Complete Supabase Schema, RLS Policies, Triggers & Seed Data
-- Run this migration in your Supabase SQL Editor or via `supabase db push`.

create extension if not exists pgcrypto;

-- ============================================================================
-- 1. TABLES
-- ============================================================================

create table if not exists public.users_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null default '',
  age integer check (age is null or (age >= 10 and age <= 120)),
  height_cm numeric(5,2) check (height_cm is null or height_cm > 0),
  current_weight_kg numeric(5,2) check (current_weight_kg is null or current_weight_kg > 0),
  target_weight_kg numeric(5,2) check (target_weight_kg is null or target_weight_kg > 0),
  fitness_goal text not null default 'Muscle Gain',
  experience_level text not null default 'Intermediate',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.workout_days (
  id uuid primary key default gen_random_uuid(),
  day_of_week integer not null unique check (day_of_week between 1 and 7),
  day_name text not null unique,
  workout_name text not null,
  description text not null default '',
  is_rest_day boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.exercises (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  category text not null check (
    category in (
      'Chest',
      'Back',
      'Shoulders',
      'Biceps',
      'Triceps',
      'Forearms',
      'Quadriceps',
      'Hamstrings',
      'Glutes',
      'Calves',
      'Core / Abs'
    )
  ),
  equipment text not null default '',
  instructions text not null default '',
  created_at timestamptz not null default now()
);

create table if not exists public.workout_exercises (
  id uuid primary key default gen_random_uuid(),
  workout_day_id uuid not null references public.workout_days(id) on delete cascade,
  exercise_id uuid not null references public.exercises(id) on delete cascade,
  sort_order integer not null,
  target_sets integer not null check (target_sets > 0),
  target_reps text not null,
  default_rest_seconds integer not null default 90,
  unique (workout_day_id, sort_order)
);

create table if not exists public.workout_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  workout_day_id uuid not null references public.workout_days(id) on delete restrict,
  session_date date not null,
  status text not null default 'in_progress' check (status in ('in_progress', 'completed')),
  started_at timestamptz not null default now(),
  completed_at timestamptz,
  exercise_notes jsonb not null default '{}'::jsonb,
  skipped_exercise_ids jsonb not null default '[]'::jsonb,
  notes text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, workout_day_id, session_date)
);

create table if not exists public.workout_sets (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.workout_sessions(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  workout_exercise_id uuid not null references public.workout_exercises(id) on delete restrict,
  exercise_id uuid not null references public.exercises(id) on delete restrict,
  set_number integer not null check (set_number > 0),
  weight_kg numeric(6,2) not null default 0 check (weight_kg >= 0),
  reps_completed integer not null default 0 check (reps_completed >= 0),
  is_completed boolean not null default false,
  is_extra_set boolean not null default false,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (session_id, workout_exercise_id, set_number)
);

create table if not exists public.body_weight_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  logged_date date not null,
  weight_kg numeric(5,2) not null check (weight_kg > 0),
  note text not null default '',
  created_at timestamptz not null default now(),
  unique (user_id, logged_date)
);

create table if not exists public.personal_records (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  exercise_id uuid not null references public.exercises(id) on delete cascade,
  max_weight_kg numeric(6,2) not null default 0,
  best_reps integer not null default 0,
  best_volume_kg numeric(8,2) not null default 0,
  achieved_at timestamptz not null default now(),
  session_id uuid references public.workout_sessions(id) on delete set null,
  updated_at timestamptz not null default now(),
  unique (user_id, exercise_id)
);

-- ============================================================================
-- 2. INDEXES
-- ============================================================================

create index if not exists idx_workout_exercises_day on public.workout_exercises(workout_day_id, sort_order);
create index if not exists idx_workout_sessions_user_date on public.workout_sessions(user_id, session_date desc);
create index if not exists idx_workout_sets_session on public.workout_sets(session_id);
create index if not exists idx_workout_sets_user_exercise on public.workout_sets(user_id, exercise_id);
create index if not exists idx_body_weight_logs_user_date on public.body_weight_logs(user_id, logged_date desc);
create index if not exists idx_personal_records_user on public.personal_records(user_id);

-- ============================================================================
-- 3. UPDATED_AT & AUTH TRIGGERS
-- ============================================================================

create or replace function public.handle_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_users_profiles_updated_at on public.users_profiles;
create trigger trg_users_profiles_updated_at
  before update on public.users_profiles
  for each row execute function public.handle_updated_at();

drop trigger if exists trg_workout_sessions_updated_at on public.workout_sessions;
create trigger trg_workout_sessions_updated_at
  before update on public.workout_sessions
  for each row execute function public.handle_updated_at();

drop trigger if exists trg_workout_sets_updated_at on public.workout_sets;
create trigger trg_workout_sets_updated_at
  before update on public.workout_sets
  for each row execute function public.handle_updated_at();

drop trigger if exists trg_personal_records_updated_at on public.personal_records;
create trigger trg_personal_records_updated_at
  before update on public.personal_records
  for each row execute function public.handle_updated_at();

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.users_profiles (id, name)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'name', split_part(new.email, '@', 1))
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ============================================================================
-- 4. ROW LEVEL SECURITY (RLS)
-- ============================================================================

alter table public.users_profiles enable row level security;
alter table public.workout_days enable row level security;
alter table public.exercises enable row level security;
alter table public.workout_exercises enable row level security;
alter table public.workout_sessions enable row level security;
alter table public.workout_sets enable row level security;
alter table public.body_weight_logs enable row level security;
alter table public.personal_records enable row level security;

-- Public/authenticated read-only program tables
drop policy if exists "workout_days_select_all" on public.workout_days;
create policy "workout_days_select_all" on public.workout_days
  for select to anon, authenticated using (true);

drop policy if exists "exercises_select_all" on public.exercises;
create policy "exercises_select_all" on public.exercises
  for select to anon, authenticated using (true);

drop policy if exists "workout_exercises_select_all" on public.workout_exercises;
create policy "workout_exercises_select_all" on public.workout_exercises
  for select to anon, authenticated using (true);

-- User profile policies
drop policy if exists "users_profiles_select_own" on public.users_profiles;
create policy "users_profiles_select_own" on public.users_profiles
  for select to authenticated using (auth.uid() = id);

drop policy if exists "users_profiles_insert_own" on public.users_profiles;
create policy "users_profiles_insert_own" on public.users_profiles
  for insert to authenticated with check (auth.uid() = id);

drop policy if exists "users_profiles_update_own" on public.users_profiles;
create policy "users_profiles_update_own" on public.users_profiles
  for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

-- Workout sessions policies
drop policy if exists "workout_sessions_own_all" on public.workout_sessions;
create policy "workout_sessions_own_all" on public.workout_sessions
  for all to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Workout sets policies
drop policy if exists "workout_sets_own_all" on public.workout_sets;
create policy "workout_sets_own_all" on public.workout_sets
  for all to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Body weight logs policies
drop policy if exists "body_weight_logs_own_all" on public.body_weight_logs;
create policy "body_weight_logs_own_all" on public.body_weight_logs
  for all to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Personal records policies
drop policy if exists "personal_records_own_all" on public.personal_records;
create policy "personal_records_own_all" on public.personal_records
  for all to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ============================================================================
-- 5. REALTIME PUBLICATION
-- ============================================================================

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    begin
      alter publication supabase_realtime add table public.workout_sessions;
    exception when duplicate_object then null;
    end;
    begin
      alter publication supabase_realtime add table public.workout_sets;
    exception when duplicate_object then null;
    end;
    begin
      alter publication supabase_realtime add table public.body_weight_logs;
    exception when duplicate_object then null;
    end;
    begin
      alter publication supabase_realtime add table public.personal_records;
    exception when duplicate_object then null;
    end;
  end if;
end $$;

-- ============================================================================
-- 6. SEED DATA: PREDEFINED WEEKLY SCHEDULE & DEDUPLICATED EXERCISES
-- ============================================================================

insert into public.workout_days (day_of_week, day_name, workout_name, description, is_rest_day)
values
  (1, 'Monday', 'Upper A', 'Chest, back, and shoulder compound & hypertrophy focus', false),
  (2, 'Tuesday', 'Lower A', 'Quad, posterior chain, calves, and core stability', false),
  (3, 'Wednesday', 'Arms + Shoulders', 'Biceps, triceps, and lateral delt isolation', false),
  (4, 'Thursday', 'Upper B', 'Incline chest, horizontal & vertical rows, overhead press', false),
  (5, 'Friday', 'Lower B', 'Leg press, hip thrust, unilateral quads, and hamstrings', false),
  (6, 'Saturday', 'Arms + Forearms', 'Arm hypertrophy and forearm strength finisher', false),
  (7, 'Sunday', 'Complete Rest', 'Full recovery day with light mobility and hydration', true)
on conflict (day_of_week) do update set
  day_name = excluded.day_name,
  workout_name = excluded.workout_name,
  description = excluded.description,
  is_rest_day = excluded.is_rest_day;

insert into public.exercises (name, category, equipment, instructions)
values
  ('Flat Dumbbell Press', 'Chest', 'Dumbbells & Flat Bench', 'Lower dumbbells with control to chest level, keep shoulder blades retracted, and press smoothly.'),
  ('Incline Dumbbell Press', 'Chest', 'Dumbbells & Incline Bench', 'Set bench to 30 degrees, control the eccentric, and press up over the upper chest.'),
  ('Cable Chest Fly', 'Chest', 'Dual Cable Machine', 'Keep a slight elbow bend and squeeze palms together across the chest midline.'),
  ('Lat Pulldown', 'Back', 'Cable Machine', 'Pull bar toward upper chest by driving elbows down and squeezing lats.'),
  ('Seated Cable Row', 'Back', 'Cable Row Machine', 'Keep torso upright, pull handle to lower ribs, and pause briefly at peak contraction.'),
  ('Bent-Over Barbell Row', 'Back', 'Barbell', 'Hinge at the hips with a flat back and row barbell toward the lower abdomen.'),
  ('Single-Arm Dumbbell Row', 'Back', 'Dumbbell & Bench', 'Brace on bench, pull dumbbell toward hip, and avoid twisting the torso.'),
  ('Dumbbell Lateral Raise', 'Shoulders', 'Dumbbells', 'Raise arms out to the sides with soft elbows up to shoulder height without swinging.'),
  ('Cable Face Pull', 'Shoulders', 'Cable Rope', 'Pull rope toward forehead while externally rotating shoulders and squeezing rear delts.'),
  ('Dumbbell Shoulder Press', 'Shoulders', 'Dumbbells', 'Press dumbbells overhead from shoulder height while bracing the core.'),
  ('Standing Barbell Curl', 'Biceps', 'Barbell', 'Keep elbows pinned at sides and curl barbell smoothly without leaning back.'),
  ('Incline Dumbbell Curl', 'Biceps', 'Dumbbells & Incline Bench', 'Let arms hang behind torso on an incline bench for a full biceps stretch.'),
  ('Hammer Curl', 'Biceps', 'Dumbbells', 'Use a neutral palms-facing grip to target biceps and brachialis.'),
  ('Alternating Dumbbell Curl', 'Biceps', 'Dumbbells', 'Curl one arm at a time with supination at the top and controlled lowering.'),
  ('Cable Biceps Curl', 'Biceps', 'Cable Machine', 'Maintain constant cable tension through the full range of motion.'),
  ('Rope Triceps Pushdown', 'Triceps', 'Cable Rope', 'Keep elbows tucked and spread the rope ends apart at full extension.'),
  ('Dumbbell French Press', 'Triceps', 'Dumbbell', 'Hold one dumbbell overhead with both hands, lower slowly behind your head with elbows tucked, and extend back up.'),
  ('Barbell Skull Crushers', 'Triceps', 'EZ-Bar / Barbell', 'Lower bar slowly toward forehead/crown with stationary elbows, then extend.'),
  ('Reverse Barbell Curl', 'Forearms', 'Barbell', 'Curl with an overhand pronated grip to target brachioradialis and forearm extensors.'),
  ('Dumbbell Wrist Curl', 'Forearms', 'Dumbbells', 'Rest forearms on bench palms up and curl wrists smoothly through full range.'),
  ('Reverse Wrist Curl', 'Forearms', 'Dumbbells', 'Rest forearms on bench palms down and extend wrists upward under control.'),
  ('Goblet Squat', 'Quadriceps', 'Dumbbell / Kettlebell', 'Hold weight at chest, keep torso tall, and squat deep with knees tracking over toes.'),
  ('Leg Press', 'Quadriceps', 'Leg Press Machine', 'Lower sled under control without lifting lower back off the pad, then drive through mid-foot.'),
  ('Bulgarian Split Squat', 'Quadriceps', 'Dumbbells & Bench', 'Rear foot elevated on bench, lower back knee down and drive through front heel.'),
  ('Barbell Romanian Deadlift', 'Hamstrings', 'Barbell', 'Push hips back with soft knees while keeping bar close to legs until hamstring stretch.'),
  ('Leg Curl', 'Hamstrings', 'Leg Curl Machine', 'Curl pad smoothly toward glutes and control the negative phase.'),
  ('Barbell Hip Thrust', 'Glutes', 'Barbell & Bench', 'Upper back on bench, drive hips to full extension with ribs tucked and pause at top.'),
  ('Standing Calf Raise', 'Calves', 'Calf Raise Machine / Step', 'Pause in a deep stretch at the bottom and press fully onto toes at the top.'),
  ('Dead Bug', 'Core / Abs', 'Bodyweight / Mat', 'Press lower back into the floor while extending opposite arm and leg slowly.')
on conflict (name) do update set
  category = excluded.category,
  equipment = excluded.equipment,
  instructions = excluded.instructions;

-- Seed workout_exercises cleanly (idempotent)
with schedule_items (day_of_week, sort_order, exercise_name, target_sets, target_reps, default_rest_seconds) as (
  values
    -- Monday - Upper A
    (1, 1, 'Flat Dumbbell Press', 3, '8–12', 120),
    (1, 2, 'Incline Dumbbell Press', 2, '8–12', 90),
    (1, 3, 'Lat Pulldown', 3, '8–12', 90),
    (1, 4, 'Seated Cable Row', 3, '10–12', 90),
    (1, 5, 'Dumbbell Lateral Raise', 2, '12–15', 60),
    (1, 6, 'Cable Face Pull', 2, '12–15', 60),
    -- Tuesday - Lower A
    (2, 1, 'Goblet Squat', 3, '10–12', 120),
    (2, 2, 'Barbell Romanian Deadlift', 3, '8–12', 120),
    (2, 3, 'Leg Press', 2, '10–12', 120),
    (2, 4, 'Standing Calf Raise', 2, '12–20', 60),
    (2, 5, 'Dead Bug', 2, '10 reps each side', 60),
    -- Wednesday - Arms + Shoulders
    (3, 1, 'Standing Barbell Curl', 2, '10–12', 90),
    (3, 2, 'Incline Dumbbell Curl', 2, '10–12', 75),
    (3, 3, 'Hammer Curl', 2, '10–12', 75),
    (3, 4, 'Rope Triceps Pushdown', 2, '10–12', 75),
    (3, 5, 'Dumbbell French Press', 2, '10–12', 75),
    (3, 6, 'Dumbbell Lateral Raise', 2, '12–15', 60),
    -- Thursday - Upper B
    (4, 1, 'Incline Dumbbell Press', 3, '8–12', 120),
    (4, 2, 'Cable Chest Fly', 2, '12–15', 60),
    (4, 3, 'Bent-Over Barbell Row', 3, '8–12', 120),
    (4, 4, 'Single-Arm Dumbbell Row', 2, '10–12', 90),
    (4, 5, 'Dumbbell Shoulder Press', 2, '8–12', 90),
    (4, 6, 'Cable Face Pull', 2, '12–15', 60),
    -- Friday - Lower B
    (5, 1, 'Leg Press', 3, '10–12', 120),
    (5, 2, 'Barbell Hip Thrust', 3, '10–12', 120),
    (5, 3, 'Bulgarian Split Squat', 2, '8–10 reps each leg', 90),
    (5, 4, 'Leg Curl', 2, '10–12', 90),
    (5, 5, 'Standing Calf Raise', 2, '12–20', 60),
    -- Saturday - Arms + Forearms
    (6, 1, 'Alternating Dumbbell Curl', 2, '10–12', 75),
    (6, 2, 'Cable Biceps Curl', 2, '10–12', 75),
    (6, 3, 'Reverse Barbell Curl', 2, '10–12', 75),
    (6, 4, 'Barbell Skull Crushers', 2, '12–15', 90),
    (6, 5, 'Rope Triceps Pushdown', 2, '12–15', 75),
    (6, 6, 'Dumbbell Wrist Curl', 2, '12–15', 60),
    (6, 7, 'Reverse Wrist Curl', 2, '12–15', 60)
)
insert into public.workout_exercises (
  workout_day_id,
  exercise_id,
  sort_order,
  target_sets,
  target_reps,
  default_rest_seconds
)
select
  wd.id,
  e.id,
  si.sort_order,
  si.target_sets,
  si.target_reps,
  si.default_rest_seconds
from schedule_items si
join public.workout_days wd on wd.day_of_week = si.day_of_week
join public.exercises e on e.name = si.exercise_name
on conflict (workout_day_id, sort_order) do update set
  exercise_id = excluded.exercise_id,
  target_sets = excluded.target_sets,
  target_reps = excluded.target_reps,
  default_rest_seconds = excluded.default_rest_seconds;
