import 'package:fitcheck/models/fitcheck_models.dart';

/// All 11 required muscle group categories in display order.
const List<String> exerciseCategories = [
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
  'Core / Abs',
];

const List<String> fitnessGoalOptions = [
  'Muscle Gain',
  'Strength',
  'Fat Loss',
  'Body Recomposition',
  'General Fitness',
];

const List<String> experienceLevelOptions = [
  'Beginner',
  'Intermediate',
  'Advanced',
];

/// Predefined Monday–Sunday weekly split.
const List<WorkoutDay> seedWorkoutDays = [
  WorkoutDay(
    id: '10000000-0000-4000-8000-000000000001',
    dayOfWeek: 1,
    dayName: 'Monday',
    workoutName: 'Upper A',
    description: 'Chest, back, and shoulder compound & hypertrophy focus',
    isRestDay: false,
  ),
  WorkoutDay(
    id: '10000000-0000-4000-8000-000000000002',
    dayOfWeek: 2,
    dayName: 'Tuesday',
    workoutName: 'Lower A',
    description: 'Quad, posterior chain, calves, and core stability',
    isRestDay: false,
  ),
  WorkoutDay(
    id: '10000000-0000-4000-8000-000000000003',
    dayOfWeek: 3,
    dayName: 'Wednesday',
    workoutName: 'Arms + Shoulders',
    description: 'Biceps, triceps, and lateral delt isolation',
    isRestDay: false,
  ),
  WorkoutDay(
    id: '10000000-0000-4000-8000-000000000004',
    dayOfWeek: 4,
    dayName: 'Thursday',
    workoutName: 'Upper B',
    description: 'Incline chest, horizontal & vertical rows, overhead press',
    isRestDay: false,
  ),
  WorkoutDay(
    id: '10000000-0000-4000-8000-000000000005',
    dayOfWeek: 5,
    dayName: 'Friday',
    workoutName: 'Lower B',
    description: 'Leg press, hip thrust, unilateral quads, and hamstrings',
    isRestDay: false,
  ),
  WorkoutDay(
    id: '10000000-0000-4000-8000-000000000006',
    dayOfWeek: 6,
    dayName: 'Saturday',
    workoutName: 'Arms + Forearms',
    description: 'Arm hypertrophy and forearm strength finisher',
    isRestDay: false,
  ),
  WorkoutDay(
    id: '10000000-0000-4000-8000-000000000007',
    dayOfWeek: 7,
    dayName: 'Sunday',
    workoutName: 'Complete Rest',
    description: 'Full recovery day with light mobility, walking, and hydration',
    isRestDay: true,
  ),
];

/// Deduplicated Exercise Library (29 unique exercises across 11 muscle groups).
const List<Exercise> seedExercises = [
  // Chest
  Exercise(
    id: '20000000-0000-4000-8000-000000000001',
    name: 'Flat Dumbbell Press',
    category: 'Chest',
    equipment: 'Dumbbells & Flat Bench',
    instructions:
        'Lower dumbbells with control to chest level, keep shoulder blades retracted, and press smoothly.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000002',
    name: 'Incline Dumbbell Press',
    category: 'Chest',
    equipment: 'Dumbbells & Incline Bench',
    instructions:
        'Set bench to 30 degrees, control the eccentric, and press up over the upper chest.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000003',
    name: 'Cable Chest Fly',
    category: 'Chest',
    equipment: 'Dual Cable Machine',
    instructions:
        'Keep a slight elbow bend and squeeze palms together across the chest midline.',
  ),
  // Back
  Exercise(
    id: '20000000-0000-4000-8000-000000000004',
    name: 'Lat Pulldown',
    category: 'Back',
    equipment: 'Cable Machine',
    instructions:
        'Pull bar toward upper chest by driving elbows down and squeezing lats.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000005',
    name: 'Seated Cable Row',
    category: 'Back',
    equipment: 'Cable Row Machine',
    instructions:
        'Keep torso upright, pull handle to lower ribs, and pause briefly at peak contraction.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000006',
    name: 'Bent-Over Barbell Row',
    category: 'Back',
    equipment: 'Barbell',
    instructions:
        'Hinge at the hips with a flat back and row barbell toward the lower abdomen.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000007',
    name: 'Single-Arm Dumbbell Row',
    category: 'Back',
    equipment: 'Dumbbell & Bench',
    instructions:
        'Brace on bench, pull dumbbell toward hip, and avoid twisting the torso.',
  ),
  // Shoulders
  Exercise(
    id: '20000000-0000-4000-8000-000000000008',
    name: 'Dumbbell Lateral Raise',
    category: 'Shoulders',
    equipment: 'Dumbbells',
    instructions:
        'Raise arms out to the sides with soft elbows up to shoulder height without swinging.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000009',
    name: 'Cable Face Pull',
    category: 'Shoulders',
    equipment: 'Cable Rope',
    instructions:
        'Pull rope toward forehead while externally rotating shoulders and squeezing rear delts.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000010',
    name: 'Dumbbell Shoulder Press',
    category: 'Shoulders',
    equipment: 'Dumbbells',
    instructions:
        'Press dumbbells overhead from shoulder height while bracing the core.',
  ),
  // Biceps
  Exercise(
    id: '20000000-0000-4000-8000-000000000011',
    name: 'Standing Barbell Curl',
    category: 'Biceps',
    equipment: 'Barbell',
    instructions:
        'Keep elbows pinned at sides and curl barbell smoothly without leaning back.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000012',
    name: 'Incline Dumbbell Curl',
    category: 'Biceps',
    equipment: 'Dumbbells & Incline Bench',
    instructions:
        'Let arms hang behind torso on an incline bench for a full biceps stretch.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000013',
    name: 'Hammer Curl',
    category: 'Biceps',
    equipment: 'Dumbbells',
    instructions:
        'Use a neutral palms-facing grip to target biceps and brachialis.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000014',
    name: 'Alternating Dumbbell Curl',
    category: 'Biceps',
    equipment: 'Dumbbells',
    instructions:
        'Curl one arm at a time with supination at the top and controlled lowering.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000015',
    name: 'Cable Biceps Curl',
    category: 'Biceps',
    equipment: 'Cable Machine',
    instructions:
        'Maintain constant cable tension through the full range of motion.',
  ),
  // Triceps
  Exercise(
    id: '20000000-0000-4000-8000-000000000016',
    name: 'Rope Triceps Pushdown',
    category: 'Triceps',
    equipment: 'Cable Rope',
    instructions:
        'Keep elbows tucked and spread the rope ends apart at full extension.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000017',
    name: 'Dumbbell French Press',
    category: 'Triceps',
    equipment: 'Dumbbell',
    instructions:
        'Hold one dumbbell overhead with both hands, lower slowly behind your head with elbows tucked, and extend back up.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000018',
    name: 'Barbell Skull Crushers',
    category: 'Triceps',
    equipment: 'EZ-Bar / Barbell',
    instructions:
        'Lower bar slowly toward forehead with stationary elbows, then extend.',
  ),
  // Forearms
  Exercise(
    id: '20000000-0000-4000-8000-000000000019',
    name: 'Reverse Barbell Curl',
    category: 'Forearms',
    equipment: 'Barbell',
    instructions:
        'Curl with an overhand pronated grip to target brachioradialis and forearm extensors.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000020',
    name: 'Dumbbell Wrist Curl',
    category: 'Forearms',
    equipment: 'Dumbbells',
    instructions:
        'Rest forearms on bench palms up and curl wrists smoothly through full range.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000021',
    name: 'Reverse Wrist Curl',
    category: 'Forearms',
    equipment: 'Dumbbells',
    instructions:
        'Rest forearms on bench palms down and extend wrists upward under control.',
  ),
  // Quadriceps
  Exercise(
    id: '20000000-0000-4000-8000-000000000022',
    name: 'Goblet Squat',
    category: 'Quadriceps',
    equipment: 'Dumbbell / Kettlebell',
    instructions:
        'Hold weight at chest, keep torso tall, and squat deep with knees tracking over toes.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000023',
    name: 'Leg Press',
    category: 'Quadriceps',
    equipment: 'Leg Press Machine',
    instructions:
        'Lower sled under control without lifting lower back off the pad, then drive through mid-foot.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000024',
    name: 'Bulgarian Split Squat',
    category: 'Quadriceps',
    equipment: 'Dumbbells & Bench',
    instructions:
        'Rear foot elevated on bench, lower back knee down and drive through front heel.',
  ),
  // Hamstrings
  Exercise(
    id: '20000000-0000-4000-8000-000000000025',
    name: 'Barbell Romanian Deadlift',
    category: 'Hamstrings',
    equipment: 'Barbell',
    instructions:
        'Push hips back with soft knees while keeping bar close to legs until hamstring stretch.',
  ),
  Exercise(
    id: '20000000-0000-4000-8000-000000000026',
    name: 'Leg Curl',
    category: 'Hamstrings',
    equipment: 'Leg Curl Machine',
    instructions:
        'Curl pad smoothly toward glutes and control the negative phase.',
  ),
  // Glutes
  Exercise(
    id: '20000000-0000-4000-8000-000000000027',
    name: 'Barbell Hip Thrust',
    category: 'Glutes',
    equipment: 'Barbell & Bench',
    instructions:
        'Upper back on bench, drive hips to full extension with ribs tucked and pause at top.',
  ),
  // Calves
  Exercise(
    id: '20000000-0000-4000-8000-000000000028',
    name: 'Standing Calf Raise',
    category: 'Calves',
    equipment: 'Calf Raise Machine / Step',
    instructions:
        'Pause in a deep stretch at the bottom and press fully onto toes at the top.',
  ),
  // Core / Abs
  Exercise(
    id: '20000000-0000-4000-8000-000000000029',
    name: 'Dead Bug',
    category: 'Core / Abs',
    equipment: 'Bodyweight / Mat',
    instructions:
        'Press lower back into the floor while extending opposite arm and leg slowly.',
  ),
];

/// Exact weekly exercise assignments (preserving schedule, order, sets, and reps).
const List<WorkoutExercise> seedWorkoutExercises = [
  // Monday – Upper A
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000101',
    workoutDayId: '10000000-0000-4000-8000-000000000001',
    exerciseId: '20000000-0000-4000-8000-000000000001',
    sortOrder: 1,
    targetSets: 3,
    targetReps: '8–12',
    defaultRestSeconds: 120,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000102',
    workoutDayId: '10000000-0000-4000-8000-000000000001',
    exerciseId: '20000000-0000-4000-8000-000000000002',
    sortOrder: 2,
    targetSets: 2,
    targetReps: '8–12',
    defaultRestSeconds: 90,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000103',
    workoutDayId: '10000000-0000-4000-8000-000000000001',
    exerciseId: '20000000-0000-4000-8000-000000000004',
    sortOrder: 3,
    targetSets: 3,
    targetReps: '8–12',
    defaultRestSeconds: 90,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000104',
    workoutDayId: '10000000-0000-4000-8000-000000000001',
    exerciseId: '20000000-0000-4000-8000-000000000005',
    sortOrder: 4,
    targetSets: 3,
    targetReps: '10–12',
    defaultRestSeconds: 90,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000105',
    workoutDayId: '10000000-0000-4000-8000-000000000001',
    exerciseId: '20000000-0000-4000-8000-000000000008',
    sortOrder: 5,
    targetSets: 2,
    targetReps: '12–15',
    defaultRestSeconds: 60,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000106',
    workoutDayId: '10000000-0000-4000-8000-000000000001',
    exerciseId: '20000000-0000-4000-8000-000000000009',
    sortOrder: 6,
    targetSets: 2,
    targetReps: '12–15',
    defaultRestSeconds: 60,
  ),

  // Tuesday – Lower A
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000201',
    workoutDayId: '10000000-0000-4000-8000-000000000002',
    exerciseId: '20000000-0000-4000-8000-000000000022',
    sortOrder: 1,
    targetSets: 3,
    targetReps: '10–12',
    defaultRestSeconds: 120,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000202',
    workoutDayId: '10000000-0000-4000-8000-000000000002',
    exerciseId: '20000000-0000-4000-8000-000000000025',
    sortOrder: 2,
    targetSets: 3,
    targetReps: '8–12',
    defaultRestSeconds: 120,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000203',
    workoutDayId: '10000000-0000-4000-8000-000000000002',
    exerciseId: '20000000-0000-4000-8000-000000000023',
    sortOrder: 3,
    targetSets: 2,
    targetReps: '10–12',
    defaultRestSeconds: 120,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000204',
    workoutDayId: '10000000-0000-4000-8000-000000000002',
    exerciseId: '20000000-0000-4000-8000-000000000028',
    sortOrder: 4,
    targetSets: 2,
    targetReps: '12–20',
    defaultRestSeconds: 60,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000205',
    workoutDayId: '10000000-0000-4000-8000-000000000002',
    exerciseId: '20000000-0000-4000-8000-000000000029',
    sortOrder: 5,
    targetSets: 2,
    targetReps: '10 reps each side',
    defaultRestSeconds: 60,
  ),

  // Wednesday – Arms + Shoulders
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000301',
    workoutDayId: '10000000-0000-4000-8000-000000000003',
    exerciseId: '20000000-0000-4000-8000-000000000011',
    sortOrder: 1,
    targetSets: 2,
    targetReps: '10–12',
    defaultRestSeconds: 90,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000302',
    workoutDayId: '10000000-0000-4000-8000-000000000003',
    exerciseId: '20000000-0000-4000-8000-000000000012',
    sortOrder: 2,
    targetSets: 2,
    targetReps: '10–12',
    defaultRestSeconds: 75,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000303',
    workoutDayId: '10000000-0000-4000-8000-000000000003',
    exerciseId: '20000000-0000-4000-8000-000000000013',
    sortOrder: 3,
    targetSets: 2,
    targetReps: '10–12',
    defaultRestSeconds: 75,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000304',
    workoutDayId: '10000000-0000-4000-8000-000000000003',
    exerciseId: '20000000-0000-4000-8000-000000000016',
    sortOrder: 4,
    targetSets: 2,
    targetReps: '10–12',
    defaultRestSeconds: 75,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000305',
    workoutDayId: '10000000-0000-4000-8000-000000000003',
    exerciseId: '20000000-0000-4000-8000-000000000017',
    sortOrder: 5,
    targetSets: 2,
    targetReps: '10–12',
    defaultRestSeconds: 75,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000306',
    workoutDayId: '10000000-0000-4000-8000-000000000003',
    exerciseId: '20000000-0000-4000-8000-000000000008',
    sortOrder: 6,
    targetSets: 2,
    targetReps: '12–15',
    defaultRestSeconds: 60,
  ),

  // Thursday – Upper B
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000401',
    workoutDayId: '10000000-0000-4000-8000-000000000004',
    exerciseId: '20000000-0000-4000-8000-000000000002',
    sortOrder: 1,
    targetSets: 3,
    targetReps: '8–12',
    defaultRestSeconds: 120,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000402',
    workoutDayId: '10000000-0000-4000-8000-000000000004',
    exerciseId: '20000000-0000-4000-8000-000000000003',
    sortOrder: 2,
    targetSets: 2,
    targetReps: '12–15',
    defaultRestSeconds: 60,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000403',
    workoutDayId: '10000000-0000-4000-8000-000000000004',
    exerciseId: '20000000-0000-4000-8000-000000000006',
    sortOrder: 3,
    targetSets: 3,
    targetReps: '8–12',
    defaultRestSeconds: 120,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000404',
    workoutDayId: '10000000-0000-4000-8000-000000000004',
    exerciseId: '20000000-0000-4000-8000-000000000007',
    sortOrder: 4,
    targetSets: 2,
    targetReps: '10–12',
    defaultRestSeconds: 90,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000405',
    workoutDayId: '10000000-0000-4000-8000-000000000004',
    exerciseId: '20000000-0000-4000-8000-000000000010',
    sortOrder: 5,
    targetSets: 2,
    targetReps: '8–12',
    defaultRestSeconds: 90,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000406',
    workoutDayId: '10000000-0000-4000-8000-000000000004',
    exerciseId: '20000000-0000-4000-8000-000000000009',
    sortOrder: 6,
    targetSets: 2,
    targetReps: '12–15',
    defaultRestSeconds: 60,
  ),

  // Friday – Lower B
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000501',
    workoutDayId: '10000000-0000-4000-8000-000000000005',
    exerciseId: '20000000-0000-4000-8000-000000000023',
    sortOrder: 1,
    targetSets: 3,
    targetReps: '10–12',
    defaultRestSeconds: 120,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000502',
    workoutDayId: '10000000-0000-4000-8000-000000000005',
    exerciseId: '20000000-0000-4000-8000-000000000027',
    sortOrder: 2,
    targetSets: 3,
    targetReps: '10–12',
    defaultRestSeconds: 120,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000503',
    workoutDayId: '10000000-0000-4000-8000-000000000005',
    exerciseId: '20000000-0000-4000-8000-000000000024',
    sortOrder: 3,
    targetSets: 2,
    targetReps: '8–10 reps each leg',
    defaultRestSeconds: 90,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000504',
    workoutDayId: '10000000-0000-4000-8000-000000000005',
    exerciseId: '20000000-0000-4000-8000-000000000026',
    sortOrder: 4,
    targetSets: 2,
    targetReps: '10–12',
    defaultRestSeconds: 90,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000505',
    workoutDayId: '10000000-0000-4000-8000-000000000005',
    exerciseId: '20000000-0000-4000-8000-000000000028',
    sortOrder: 5,
    targetSets: 2,
    targetReps: '12–20',
    defaultRestSeconds: 60,
  ),

  // Saturday – Arms + Forearms
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000601',
    workoutDayId: '10000000-0000-4000-8000-000000000006',
    exerciseId: '20000000-0000-4000-8000-000000000014',
    sortOrder: 1,
    targetSets: 2,
    targetReps: '10–12',
    defaultRestSeconds: 75,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000602',
    workoutDayId: '10000000-0000-4000-8000-000000000006',
    exerciseId: '20000000-0000-4000-8000-000000000015',
    sortOrder: 2,
    targetSets: 2,
    targetReps: '10–12',
    defaultRestSeconds: 75,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000603',
    workoutDayId: '10000000-0000-4000-8000-000000000006',
    exerciseId: '20000000-0000-4000-8000-000000000019',
    sortOrder: 3,
    targetSets: 2,
    targetReps: '10–12',
    defaultRestSeconds: 75,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000604',
    workoutDayId: '10000000-0000-4000-8000-000000000006',
    exerciseId: '20000000-0000-4000-8000-000000000018',
    sortOrder: 4,
    targetSets: 2,
    targetReps: '12–15',
    defaultRestSeconds: 90,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000605',
    workoutDayId: '10000000-0000-4000-8000-000000000006',
    exerciseId: '20000000-0000-4000-8000-000000000016',
    sortOrder: 5,
    targetSets: 2,
    targetReps: '12–15',
    defaultRestSeconds: 75,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000606',
    workoutDayId: '10000000-0000-4000-8000-000000000006',
    exerciseId: '20000000-0000-4000-8000-000000000020',
    sortOrder: 6,
    targetSets: 2,
    targetReps: '12–15',
    defaultRestSeconds: 60,
  ),
  WorkoutExercise(
    id: '30000000-0000-4000-8000-000000000607',
    workoutDayId: '10000000-0000-4000-8000-000000000006',
    exerciseId: '20000000-0000-4000-8000-000000000021',
    sortOrder: 7,
    targetSets: 2,
    targetReps: '12–15',
    defaultRestSeconds: 60,
  ),
];

/// Local `.mp4` demonstration video paths mapped by canonical exercise name.
const Map<String, String> exerciseVideoAssets = {
  'Flat Dumbbell Press': 'assets/flat_dumbbell_press.mp4',
  'Incline Dumbbell Press': 'assets/incline_dumbbell_press.mp4',
  'Cable Chest Fly': 'assets/cable_chest_fly.mp4',
  'Lat Pulldown': 'assets/lat_pulldown.mp4',
  'Seated Cable Row': 'assets/seated_cable_row.mp4',
  'Bent-Over Barbell Row': 'assets/bent_over_barbell_row.mp4',
  'Single-Arm Dumbbell Row': 'assets/single_arm_dumbbell_row.mp4',
  'Dumbbell Lateral Raise': 'assets/dumbbell_lateral_raise.mp4',
  'Cable Face Pull': 'assets/cable_face_pull.mp4',
  'Dumbbell Shoulder Press': 'assets/dumbbell_shoulder_press.mp4',
  'Standing Barbell Curl': 'assets/standing_barbell_curl.mp4',
  'Incline Dumbbell Curl': 'assets/incline_dumbbell_curl.mp4',
  'Hammer Curl': 'assets/hammer_curl.mp4',
  'Alternating Dumbbell Curl': 'assets/alternating_dumbbell_curl.mp4',
  'Cable Biceps Curl': 'assets/cable_biceps_curl.mp4',
  'Rope Triceps Pushdown': 'assets/rope_triceps_pushdown.mp4',
  'Dumbbell French Press': 'assets/dumbbell_french_press.mp4',
  'Barbell Skull Crushers': 'assets/barbell_skull_crushers.mp4',
  'Reverse Barbell Curl': 'assets/reverse_barbell_curl.mp4',
  'Dumbbell Wrist Curl': 'assets/dumbbell_wrist_curl.mp4',
  'Reverse Wrist Curl': 'assets/reverse_wrist_curl.mp4',
  'Goblet Squat': 'assets/goblet_squat.mp4',
  'Leg Press': 'assets/leg_press.mp4',
  'Bulgarian Split Squat': 'assets/bulgarian_split_squat.mp4',
  'Barbell Romanian Deadlift': 'assets/barbell_romanian_deadlift.mp4',
  'Leg Curl': 'assets/leg_curl.mp4',
  'Standing Calf Raise': 'assets/standing_calf_raise.mp4',
};

String? videoAssetForExercise(Exercise exercise) {
  return exercise.videoAsset ?? exerciseVideoAssets[exercise.name];
}
