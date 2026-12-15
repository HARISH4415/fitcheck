# GymCore: Muscle Subdivision Mapping Proposal

**Date:** 2026-12-13  
**Status:** Proposal Only — **Awaiting Review & Approval (No CSVs or Python files modified)**  
**Constraint:** Preserves all existing `exercise_id`s, broad `muscle_group`s, and `Primary`/`Secondary` involvement distinctions. Avoids inventing anatomical precision where `exercises.csv` does not support it.

---

## 1. Executive Summary: Feasibility by Muscle Group

| Broad Group / Target | Requested Subdivisions | Feasible in Current Dataset? | Recommended Subdivision Taxonomy |
|---|---|---|---|
| **Chest** | Upper, Mid, Lower | **Yes (Full)** | `Upper chest`, `Mid chest`, `Lower chest` |
| **Shoulders** | Front delts, Side delts, Rear delts | **Yes (Already mapped)** | `Front delts`, `Side delts`, `Rear delts` (`Rotator cuff` Secondary-only) |
| **Triceps** | Long head, Lateral head, Medial head | **Partial** | `Long head`, `Lateral/medial heads`, `Triceps (all heads)` — cannot honestly split Lateral vs. Medial |
| **Biceps** | Long head, Short head, Brachialis | **Partial** | `Long head` (`EX047`), `Brachialis` (`EX045, EX048, EX052`), `Biceps (general)` — `Short head` (`EX049, EX050`) is Low/Medium confidence |
| **Back** | Lats, Upper back, Traps, Lower back | **Yes (Full)** | `Lats`, `Upper back`, `Traps`, `Lower back` |
| **Quadriceps** | Rectus femoris, Vastus lateralis, Vastus medialis | **No** | Keep `Quads` (all 5 primary exercises are compound squats/lunges; no isolation) |
| **Hamstrings** | Biceps femoris, Semitendinosus, Semimembranosus | **No** | Keep `Hamstrings` (only 2 primary hip-hinge exercises; no knee-flexion isolation) |
| **Glutes** | Gluteus maximus, Gluteus medius, Gluteus minimus | **Partial** | `Gluteus maximus` (Primary), `Gluteus medius` (Secondary-only on `EX069`), `Gluteus minimus` (unsupported, 0 exercises) |

---

## 2. Detailed Subdivision Mapping Proposal

### A. Chest (`Upper chest`, `Mid chest`, `Lower chest`)

| Exercise ID(s) | Exercise Name(s) | Existing `muscle_detail` (Involvement) | Proposed `muscle_detail` | Reason | Confidence |
|---|---|---|---|---|---|
| `EX002, EX005, EX007, EX010` | Incline Barbell/DB Press, Incline DB Fly, Low-to-High Cable Fly | `Upper chest` (Primary) | `Upper chest` (no change) | Already mapped from `Upper pectoralis major` (clavicular head emphasis). | **High** |
| `EX037, EX041` | Dumbbell Front Raise, Cable Front Raise | `Upper chest` (Secondary) | `Upper chest` (no change) | Shoulder flexion involves clavicular fibers secondarily. | **High** |
| `EX001, EX004, EX006, EX011, EX012` | Flat Barbell/DB Press, Flat DB Fly, Mid Cable Fly, Standing Cable Chest Press | `Chest` (Primary) | `Mid chest` | Horizontal adduction/pressing at sternal level emphasizes mid/sternal pectoralis major. | **High** |
| `EX055` | Close-Grip Bench Press | `Chest` (Secondary) | `Mid chest` | Flat bench pressing angle involves sternal pectoralis major secondarily. | **High** |
| `EX003, EX009` | Decline Barbell Bench Press, High-to-Low Cable Fly | `Chest` (Primary) | `Lower chest` | `source_muscle_term` in `muscle_mapping.csv` already states `Pectoralis major (lower emphasis)`. | **High** |
| `EX008` | Dumbbell Pullover | `Chest` (Primary) | `Mid chest` *(Ambiguous)* | Pullover involves sternal/lower pecs and lats; does not cleanly isolate one chest subdivision. | **Low (Manual Review)** |

---

### B. Shoulders (`Front delts`, `Side delts`, `Rear delts`)

- **No changes required for deltoid subdivisions**: All primary and secondary shoulder exercises in `muscle_mapping.csv` already use `Front delts`, `Side delts`, and `Rear delts` accurately.
- `Rotator cuff` (`EX018, EX023, EX036, EX042`) remains **Secondary-only** (`0` primary exercises) and must be excluded from primary slot allocation.

---

### C. Triceps (`Long head`, `Lateral/medial heads`, `Triceps (all heads)`)

`muscle_mapping.csv` already distinguishes `Triceps long head` vs. `Triceps lateral and medial heads` in `source_muscle_term`, but collapsed all of them into `muscle_detail = "Triceps"`. **Note:** No exercise in `exercises.csv` isolates the Lateral head separately from the Medial head.

| Exercise ID(s) | Exercise Name(s) | Existing `muscle_detail` (Involvement) | Proposed `muscle_detail` | Reason | Confidence |
|---|---|---|---|---|---|
| `EX056, EX058, EX061` | Overhead DB Triceps Ext., Two-Hand DB Overhead Ext., Overhead Cable Triceps Ext. | `Triceps` (Primary) + `Triceps` (Secondary) | Primary: `Long head`; Secondary: `Lateral/medial heads` | Overhead shoulder flexion places the long head at a lengthened position; matches `source_muscle_term`. | **High** |
| `EX057, EX059` | Dumbbell Triceps Kickback, Rope Triceps Pushdown | `Triceps` (Primary) + `Triceps` (Secondary) | Primary: `Lateral/medial heads`; Secondary: `Long head` | Neutral/extended shoulder position shifts primary emphasis to lateral/medial heads; matches `source_muscle_term`. | **High** |
| `EX008, EX022` | Dumbbell Pullover, Straight-Arm Cable Pulldown | `Triceps` (Secondary) | `Long head` (Secondary) | `source_muscle_term` already specifies `Triceps long head` (shoulder extension synergist). | **High** |
| `EX054, EX055, EX060, EX062` | Barbell Skull Crushers, Close-Grip Bench Press, Straight-Bar Pushdown, Reverse-Grip Cable Pushdown | `Triceps` (Primary) | `Triceps (all heads)` | Balanced multi-head recruitment; splitting into a single head would invent precision. | **High** |
| `EX001–EX005, EX012, EX033, EX035, EX039` | Bench Presses & Overhead Presses | `Triceps` (Secondary) | `Triceps (all heads)` (Secondary) | Compound pressing recruits all three heads as elbow-extension synergists. | **High** |

---

### D. Biceps (`Long head`, `Short head`, `Brachialis`, `Biceps (general)`)

| Exercise ID(s) | Exercise Name(s) | Existing `muscle_detail` (Involvement) | Proposed `muscle_detail` | Reason | Confidence |
|---|---|---|---|---|---|
| `EX045, EX048, EX052` | Reverse Barbell Curl, Hammer Curl, Cable Rope Hammer Curl | `Brachialis` (Primary), `Biceps` (Secondary) | Keep `Brachialis` (Primary), `Biceps (general)` (Secondary) | Pronated/neutral grip biases brachialis over biceps brachii. | **High** |
| `EX047` | Incline Dumbbell Curl | `Biceps` (Primary), `Brachialis` (Secondary) | Primary: `Long head`; Secondary: `Brachialis` | Shoulder hyperextension stretches the long head; `source_muscle_term` already states `Biceps brachii (long-head emphasis)`. | **High** |
| `EX049, EX050` | Concentration Curl, Dumbbell Preacher Curl | `Biceps` (Primary), `Brachialis` (Secondary) | `Short head` *(Ambiguous)* or `Biceps (general)` | Shoulder flexion shortens the long head, slightly biasing the short head, though both heads remain active. | **Low–Medium (Manual Review)** |
| `EX044, EX046, EX051, EX053` | Standing Barbell Curl, Alternating DB Curl, Cable Biceps Curl, Single-Arm Cable Curl | `Biceps` (Primary), `Brachialis` (Secondary) | `Biceps (general)` | Neutral shoulder alignment recruits both long and short heads together without reliable single-head isolation. | **High** |
| `EX013, EX014, EX016, EX017, EX020, EX021, EX024, EX034, EX043` | Rows, Pulldowns, Upright Rows | `Biceps` (Secondary) | `Biceps (general)` (Secondary) | Pulling movements involve biceps brachii generally as elbow flexors. | **High** |

---

### E. Back (`Lats`, `Upper back`, `Traps`, `Lower back`)

| Exercise ID(s) | Exercise Name(s) | Existing `muscle_detail` (Involvement) | Proposed `muscle_detail` | Reason | Confidence |
|---|---|---|---|---|---|
| `EX008, EX013, EX014, EX016, EX017, EX020, EX021, EX022, EX024` | Pullovers, Rows, Pulldowns | `Lats` (Primary) | `Lats` (no change) | Directly targets latissimus dorsi. | **High** |
| `EX015` | Conventional Deadlift | `Lats (stabilization)` (Secondary) | `Lats` (Secondary) | Consolidates redundant label while keeping Secondary involvement. | **High** |
| `EX013, EX014, EX017, EX018, EX021, EX023` | Rows, Reverse Fly, Face Pull | `Rhomboids`, `Mid traps`, `Mid/lower traps` (Primary/Secondary) | `Upper back` *(or keep `Rhomboids` + `Mid traps`)* | Consolidates scapular retractors (`Rhomboids` + `Mid traps`) into requested `Upper back` category. *(See Manual Review note below on `Mid traps` vs `Traps`.)* | **Medium–High** |
| `EX019, EX034, EX043` | Dumbbell Shrugs, Barbell/Cable Upright Row | `Upper traps` (Primary) | `Traps` (Primary) | Targets upper trapezius cleanly. | **High** |
| `EX015, EX016, EX033, EX035, EX036, EX039, EX040, EX076` | Deadlift, DB Row, Overhead Presses, Lateral Raises, Farmer's Carry | `Traps`, `Upper traps` (Secondary) | `Traps` (Secondary) | Unifies secondary trapezius involvement. | **High** |
| `EX015` | Conventional Deadlift | `Spinal erectors` (Primary) | `Lower back` (Primary) | Erector spinae are the primary lower-back extensors. | **High** |
| `EX013, EX014, EX026` | Bent-Over Row, Pendlay Row, Romanian Deadlift | `Spinal erectors` (Secondary) | `Lower back` (Secondary) | Isometric lower-back stabilization during hip-hinge postures. | **High** |
| `EX020, EX022, EX024, EX027` | Pulldowns, Front Squat | `Teres major`, `Serratus anterior`, `Upper back` (Secondary) | Keep as **Secondary-only** (`Teres major`, `Serratus anterior`, `Upper back`) | Never allocated primary slots. | **High** |

---

### F. Legs: Quadriceps, Hamstrings, and Glutes

| Muscle Group / Target | Exercises Affected | Existing `muscle_detail` | Proposed `muscle_detail` | Reason & Confidence |
|---|---|---|---|---|
| **Quadriceps** (`EX025, EX027, EX029, EX030, EX031`) | Back/Front/Goblet Squat, Walking Lunges, Bulgarian Split Squat | `Quads` (Primary) | **Keep `Quads`** (do NOT split into `Rectus femoris`, `Vastus lateralis`, `Vastus medialis`) | All 5 exercises are compound knee+hip movements. Splitting into individual heads without knee-extension or stance-specific isolation data would invent unsupported anatomical precision. (**High** confidence to keep unified) |
| **Hamstrings** (`EX015, EX026` Primary; `EX025, EX028, EX029, EX030` Secondary) | Deadlift, RDL, Squats, Hip Thrust, Lunges | `Hamstrings` | **Keep `Hamstrings`** (do NOT split into `Biceps femoris`, `Semitendinosus`, `Semimembranosus`) | Only 2 primary exercises exist (both hip hinges; no seated/lying leg curls). Cannot distinguish medial vs. lateral hamstring heads. (**High** confidence to keep unified) |
| **Glutes** (`EX015, EX025, EX026, EX028–EX031` Primary; `EX027` Secondary) | Deadlift, RDL, Hip Thrust, Squats, Lunges | `Glutes` | `Gluteus maximus` (Primary/Secondary) | `source_muscle_term` already specifies `Gluteus maximus` for these movements. (**High**) |
| **Glute medius** (`EX069` Side Plank) | Side Plank | `Glute medius` (Secondary) | `Gluteus medius` (**Secondary-only**) | Only appears as Secondary on `EX069`; excluded from primary allocation. (**High**) |
| **Gluteus minimus** | *None* | *None* | **Unsupported (Omit)** | Zero exercises in `exercises.csv` target or isolate gluteus minimus. (**High**) |

---

## 3. Ambiguous Mappings Requiring Manual Review

1. **`EX008` Dumbbell Pullover (`Chest`)**:
   - Currently `Primary: Chest` and `Primary: Lats`. Should it map to `Mid chest`, `Lower chest`, or remain `Chest (general)`?
2. **`EX049` Concentration Curl & `EX050` Dumbbell Preacher Curl (`Biceps`)**:
   - Should they be mapped to `Short head` (for slot-distribution variety against `EX047 Long head`) or kept as `Biceps (general)` since both heads remain active?
3. **`Mid traps` (`EX013, EX014, EX017, EX018, EX021, EX038, EX042`)**:
   - Should `Mid traps` be grouped under **`Upper back`** (alongside `Rhomboids`) or under **`Traps`** (alongside `Upper traps`)? Grouping `Mid traps + Rhomboids -> Upper back` and `Upper traps -> Traps` gives the cleanest functional separation between horizontal-pulling upper-back work and vertical/shrug trap work.
4. **Triceps `Lateral/medial heads` vs. `Triceps (all heads)`**:
   - Confirm whether `Lateral/medial heads` (`EX057, EX059`) and `Triceps (all heads)` (`EX054, EX055, EX060, EX062`) are acceptable instead of forcing artificial `Lateral head` vs. `Medial head` splits.

---

*No CSV files or Python scripts were modified. Please review and confirm your decisions on the 4 manual-review items above before implementation.*
