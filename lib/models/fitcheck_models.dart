import 'dart:convert';

class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    this.age,
    this.heightCm,
    this.currentWeightKg,
    this.targetWeightKg,
    this.fitnessGoal = 'Muscle Gain',
    this.experienceLevel = 'Intermediate',
    this.updatedAt,
  });

  final String id;
  final String name;
  final int? age;
  final double? heightCm;
  final double? currentWeightKg;
  final double? targetWeightKg;
  final String fitnessGoal;
  final String experienceLevel;
  final DateTime? updatedAt;

  String get displayName => name.trim().isEmpty ? 'Athlete' : name.trim();

  String get initials {
    final parts = displayName.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'FC';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  UserProfile copyWith({
    String? id,
    String? name,
    int? age,
    bool clearAge = false,
    double? heightCm,
    bool clearHeight = false,
    double? currentWeightKg,
    bool clearCurrentWeight = false,
    double? targetWeightKg,
    bool clearTargetWeight = false,
    String? fitnessGoal,
    String? experienceLevel,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      age: clearAge ? null : (age ?? this.age),
      heightCm: clearHeight ? null : (heightCm ?? this.heightCm),
      currentWeightKg: clearCurrentWeight ? null : (currentWeightKg ?? this.currentWeightKg),
      targetWeightKg: clearTargetWeight ? null : (targetWeightKg ?? this.targetWeightKg),
      fitnessGoal: fitnessGoal ?? this.fitnessGoal,
      experienceLevel: experienceLevel ?? this.experienceLevel,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'age': age,
        'height_cm': heightCm,
        'current_weight_kg': currentWeightKg,
        'target_weight_kg': targetWeightKg,
        'fitness_goal': fitnessGoal,
        'experience_level': experienceLevel,
        'updated_at': (updatedAt ?? DateTime.now()).toIso8601String(),
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        id: json['id'] as String? ?? 'local-user',
        name: json['name'] as String? ?? 'Athlete',
        age: (json['age'] as num?)?.toInt(),
        heightCm: (json['height_cm'] as num?)?.toDouble(),
        currentWeightKg: (json['current_weight_kg'] as num?)?.toDouble(),
        targetWeightKg: (json['target_weight_kg'] as num?)?.toDouble(),
        fitnessGoal: json['fitness_goal'] as String? ?? 'Muscle Gain',
        experienceLevel: json['experience_level'] as String? ?? 'Intermediate',
        updatedAt: json['updated_at'] != null
            ? DateTime.tryParse(json['updated_at'] as String)
            : null,
      );
}

class WorkoutDay {
  const WorkoutDay({
    required this.id,
    required this.dayOfWeek,
    required this.dayName,
    required this.workoutName,
    required this.description,
    required this.isRestDay,
  });

  final String id;
  final int dayOfWeek; // 1 = Monday .. 7 = Sunday (matches DateTime.weekday)
  final String dayName;
  final String workoutName;
  final String description;
  final bool isRestDay;

  String get shortDay => dayName.substring(0, 3).toUpperCase();

  Map<String, dynamic> toJson() => {
        'id': id,
        'day_of_week': dayOfWeek,
        'day_name': dayName,
        'workout_name': workoutName,
        'description': description,
        'is_rest_day': isRestDay,
      };

  factory WorkoutDay.fromJson(Map<String, dynamic> json) => WorkoutDay(
        id: json['id'] as String,
        dayOfWeek: (json['day_of_week'] as num).toInt(),
        dayName: json['day_name'] as String,
        workoutName: json['workout_name'] as String,
        description: json['description'] as String? ?? '',
        isRestDay: json['is_rest_day'] as bool? ?? false,
      );
}

class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.category,
    required this.equipment,
    required this.instructions,
    this.videoAsset,
  });

  final String id;
  final String name;
  final String category;
  final String equipment;
  final String instructions;
  final String? videoAsset;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'equipment': equipment,
        'instructions': instructions,
      };

  factory Exercise.fromJson(Map<String, dynamic> json) => Exercise(
        id: json['id'] as String,
        name: json['name'] as String,
        category: json['category'] as String,
        equipment: json['equipment'] as String? ?? '',
        instructions: json['instructions'] as String? ?? '',
        videoAsset: json['video_asset'] as String?,
      );
}

class WorkoutExercise {
  const WorkoutExercise({
    required this.id,
    required this.workoutDayId,
    required this.exerciseId,
    required this.sortOrder,
    required this.targetSets,
    required this.targetReps,
    this.defaultRestSeconds = 90,
  });

  final String id;
  final String workoutDayId;
  final String exerciseId;
  final int sortOrder;
  final int targetSets;
  final String targetReps;
  final int defaultRestSeconds;

  /// Parses a sensible initial rep value from strings like "8–12" or "10 reps each side".
  int get defaultRepTarget {
    final match = RegExp(r'\d+').firstMatch(targetReps);
    if (match == null) return 10;
    return int.tryParse(match.group(0)!) ?? 10;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'workout_day_id': workoutDayId,
        'exercise_id': exerciseId,
        'sort_order': sortOrder,
        'target_sets': targetSets,
        'target_reps': targetReps,
        'default_rest_seconds': defaultRestSeconds,
      };

  factory WorkoutExercise.fromJson(Map<String, dynamic> json) => WorkoutExercise(
        id: json['id'] as String,
        workoutDayId: json['workout_day_id'] as String,
        exerciseId: json['exercise_id'] as String,
        sortOrder: (json['sort_order'] as num).toInt(),
        targetSets: (json['target_sets'] as num).toInt(),
        targetReps: json['target_reps'] as String,
        defaultRestSeconds: (json['default_rest_seconds'] as num?)?.toInt() ?? 90,
      );
}

class WorkoutSet {
  const WorkoutSet({
    required this.id,
    required this.sessionId,
    required this.userId,
    required this.workoutExerciseId,
    required this.exerciseId,
    required this.setNumber,
    required this.weightKg,
    required this.repsCompleted,
    required this.isCompleted,
    this.isExtraSet = false,
    this.completedAt,
  });

  final String id;
  final String sessionId;
  final String userId;
  final String workoutExerciseId;
  final String exerciseId;
  final int setNumber;
  final double weightKg;
  final int repsCompleted;
  final bool isCompleted;
  final bool isExtraSet;
  final DateTime? completedAt;

  double get volumeKg => isCompleted ? weightKg * repsCompleted : 0;

  WorkoutSet copyWith({
    String? id,
    String? sessionId,
    String? userId,
    String? workoutExerciseId,
    String? exerciseId,
    int? setNumber,
    double? weightKg,
    int? repsCompleted,
    bool? isCompleted,
    bool? isExtraSet,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) {
    return WorkoutSet(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      userId: userId ?? this.userId,
      workoutExerciseId: workoutExerciseId ?? this.workoutExerciseId,
      exerciseId: exerciseId ?? this.exerciseId,
      setNumber: setNumber ?? this.setNumber,
      weightKg: weightKg ?? this.weightKg,
      repsCompleted: repsCompleted ?? this.repsCompleted,
      isCompleted: isCompleted ?? this.isCompleted,
      isExtraSet: isExtraSet ?? this.isExtraSet,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'session_id': sessionId,
        'user_id': userId,
        'workout_exercise_id': workoutExerciseId,
        'exercise_id': exerciseId,
        'set_number': setNumber,
        'weight_kg': weightKg,
        'reps_completed': repsCompleted,
        'is_completed': isCompleted,
        'is_extra_set': isExtraSet,
        'completed_at': completedAt?.toIso8601String(),
      };

  factory WorkoutSet.fromJson(Map<String, dynamic> json) => WorkoutSet(
        id: json['id'] as String,
        sessionId: json['session_id'] as String,
        userId: json['user_id'] as String? ?? 'local-user',
        workoutExerciseId: json['workout_exercise_id'] as String,
        exerciseId: json['exercise_id'] as String,
        setNumber: (json['set_number'] as num).toInt(),
        weightKg: (json['weight_kg'] as num?)?.toDouble() ?? 0,
        repsCompleted: (json['reps_completed'] as num?)?.toInt() ?? 0,
        isCompleted: json['is_completed'] as bool? ?? false,
        isExtraSet: json['is_extra_set'] as bool? ?? false,
        completedAt: json['completed_at'] != null
            ? DateTime.tryParse(json['completed_at'] as String)
            : null,
      );
}

enum WorkoutSessionStatus { inProgress, completed }

class WorkoutSession {
  const WorkoutSession({
    required this.id,
    required this.userId,
    required this.workoutDayId,
    required this.sessionDate,
    required this.status,
    required this.startedAt,
    this.completedAt,
    this.exerciseNotes = const {},
    this.skippedWorkoutExerciseIds = const [],
    this.notes = '',
  });

  final String id;
  final String userId;
  final String workoutDayId;
  final String sessionDate; // YYYY-MM-DD in local time
  final WorkoutSessionStatus status;
  final DateTime startedAt;
  final DateTime? completedAt;
  final Map<String, String> exerciseNotes; // workoutExerciseId -> note
  final List<String> skippedWorkoutExerciseIds;
  final String notes;

  bool get isCompleted => status == WorkoutSessionStatus.completed;

  DateTime get parsedLocalDate {
    final parts = sessionDate.split('-');
    if (parts.length != 3) return startedAt;
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  WorkoutSession copyWith({
    String? id,
    String? userId,
    String? workoutDayId,
    String? sessionDate,
    WorkoutSessionStatus? status,
    DateTime? startedAt,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    Map<String, String>? exerciseNotes,
    List<String>? skippedWorkoutExerciseIds,
    String? notes,
  }) {
    return WorkoutSession(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      workoutDayId: workoutDayId ?? this.workoutDayId,
      sessionDate: sessionDate ?? this.sessionDate,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      exerciseNotes: exerciseNotes ?? this.exerciseNotes,
      skippedWorkoutExerciseIds:
          skippedWorkoutExerciseIds ?? this.skippedWorkoutExerciseIds,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'workout_day_id': workoutDayId,
        'session_date': sessionDate,
        'status': isCompleted ? 'completed' : 'in_progress',
        'started_at': startedAt.toIso8601String(),
        'completed_at': completedAt?.toIso8601String(),
        'exercise_notes': exerciseNotes,
        'skipped_exercise_ids': skippedWorkoutExerciseIds,
        'notes': notes,
      };

  factory WorkoutSession.fromJson(Map<String, dynamic> json) {
    final rawNotes = json['exercise_notes'];
    final Map<String, String> parsedNotes = {};
    if (rawNotes is Map) {
      rawNotes.forEach((k, v) {
        if (k != null && v != null) parsedNotes[k.toString()] = v.toString();
      });
    } else if (rawNotes is String && rawNotes.isNotEmpty) {
      final decoded = jsonDecode(rawNotes);
      if (decoded is Map) {
        decoded.forEach((k, v) {
          if (k != null && v != null) parsedNotes[k.toString()] = v.toString();
        });
      }
    }

    final rawSkipped = json['skipped_exercise_ids'];
    final List<String> parsedSkipped = [];
    if (rawSkipped is List) {
      for (final item in rawSkipped) {
        if (item != null) parsedSkipped.add(item.toString());
      }
    } else if (rawSkipped is String && rawSkipped.isNotEmpty) {
      final decoded = jsonDecode(rawSkipped);
      if (decoded is List) {
        for (final item in decoded) {
          if (item != null) parsedSkipped.add(item.toString());
        }
      }
    }

    return WorkoutSession(
      id: json['id'] as String,
      userId: json['user_id'] as String? ?? 'local-user',
      workoutDayId: json['workout_day_id'] as String,
      sessionDate: json['session_date'] as String,
      status: (json['status'] as String?) == 'completed'
          ? WorkoutSessionStatus.completed
          : WorkoutSessionStatus.inProgress,
      startedAt: DateTime.tryParse(json['started_at'] as String? ?? '') ?? DateTime.now(),
      completedAt: json['completed_at'] != null
          ? DateTime.tryParse(json['completed_at'] as String)
          : null,
      exerciseNotes: parsedNotes,
      skippedWorkoutExerciseIds: parsedSkipped,
      notes: json['notes'] as String? ?? '',
    );
  }
}

class BodyWeightLog {
  const BodyWeightLog({
    required this.id,
    required this.userId,
    required this.loggedDate,
    required this.weightKg,
    this.note = '',
  });

  final String id;
  final String userId;
  final String loggedDate; // YYYY-MM-DD
  final double weightKg;
  final String note;

  DateTime get parsedDate {
    final parts = loggedDate.split('-');
    if (parts.length != 3) return DateTime.now();
    return DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'logged_date': loggedDate,
        'weight_kg': weightKg,
        'note': note,
      };

  factory BodyWeightLog.fromJson(Map<String, dynamic> json) => BodyWeightLog(
        id: json['id'] as String,
        userId: json['user_id'] as String? ?? 'local-user',
        loggedDate: json['logged_date'] as String,
        weightKg: (json['weight_kg'] as num).toDouble(),
        note: json['note'] as String? ?? '',
      );
}

class PersonalRecord {
  const PersonalRecord({
    required this.id,
    required this.userId,
    required this.exerciseId,
    required this.maxWeightKg,
    required this.bestReps,
    required this.bestVolumeKg,
    required this.achievedAt,
    this.sessionId,
  });

  final String id;
  final String userId;
  final String exerciseId;
  final double maxWeightKg;
  final int bestReps;
  final double bestVolumeKg;
  final DateTime achievedAt;
  final String? sessionId;

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'exercise_id': exerciseId,
        'max_weight_kg': maxWeightKg,
        'best_reps': bestReps,
        'best_volume_kg': bestVolumeKg,
        'achieved_at': achievedAt.toIso8601String(),
        'session_id': sessionId,
      };

  factory PersonalRecord.fromJson(Map<String, dynamic> json) => PersonalRecord(
        id: json['id'] as String,
        userId: json['user_id'] as String? ?? 'local-user',
        exerciseId: json['exercise_id'] as String,
        maxWeightKg: (json['max_weight_kg'] as num?)?.toDouble() ?? 0,
        bestReps: (json['best_reps'] as num?)?.toInt() ?? 0,
        bestVolumeKg: (json['best_volume_kg'] as num?)?.toDouble() ?? 0,
        achievedAt: DateTime.tryParse(json['achieved_at'] as String? ?? '') ?? DateTime.now(),
        sessionId: json['session_id'] as String?,
      );
}

class SupabaseCredentials {
  const SupabaseCredentials({required this.url, required this.anonKey});

  final String url;
  final String anonKey;

  bool get isConfigured => url.trim().isNotEmpty && anonKey.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {'url': url, 'anon_key': anonKey};

  factory SupabaseCredentials.fromJson(Map<String, dynamic> json) =>
      SupabaseCredentials(
        url: json['url'] as String? ?? '',
        anonKey: json['anon_key'] as String? ?? '',
      );
}
