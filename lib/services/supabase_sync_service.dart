import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fitcheck/models/fitcheck_models.dart';

class SupabaseSyncService {
  SupabaseSyncService();

  static const String _envUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  bool _initialized = false;
  RealtimeChannel? _realtimeChannel;
  String? _activeUrl;

  bool get isConnected => _initialized;
  String? get activeUrl => _activeUrl;

  SupabaseClient? get client {
    if (!_initialized) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  User? get currentUser => client?.auth.currentUser;

  static SupabaseCredentials resolveInitialCredentials(
    SupabaseCredentials? saved,
  ) {
    if (_envUrl.isNotEmpty && _envAnonKey.isNotEmpty) {
      return const SupabaseCredentials(url: _envUrl, anonKey: _envAnonKey);
    }
    if (saved != null && saved.isConfigured) {
      return saved;
    }
    return const SupabaseCredentials(url: '', anonKey: '');
  }

  Future<bool> initialize(SupabaseCredentials credentials) async {
    if (!credentials.isConfigured) {
      _initialized = false;
      _activeUrl = null;
      return false;
    }

    if (_initialized && _activeUrl == credentials.url.trim()) {
      return true;
    }

    try {
      await Supabase.initialize(
        url: credentials.url.trim(),
        publishableKey: credentials.anonKey.trim(),
      );
      _initialized = true;
      _activeUrl = credentials.url.trim();
      return true;
    } catch (e) {
      // Supabase.initialize throws if already initialized in the same process.
      if (_isAlreadyInitializedError(e)) {
        _initialized = true;
        _activeUrl = credentials.url.trim();
        return true;
      }
      debugPrint('Supabase init error: $e');
      _initialized = false;
      return false;
    }
  }

  bool _isAlreadyInitializedError(Object e) {
    return e.toString().toLowerCase().contains('already initialized');
  }

  Future<AuthResponse?> signIn({
    required String email,
    required String password,
  }) async {
    final c = client;
    if (c == null) return null;
    return c.auth.signInWithPassword(email: email.trim(), password: password);
  }

  Future<AuthResponse?> signUp({
    required String email,
    required String password,
    required String name,
  }) async {
    final c = client;
    if (c == null) return null;
    return c.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'name': name.trim()},
    );
  }

  Future<void> signOut() async {
    final c = client;
    if (c == null) return;
    await unsubscribeRealtime();
    await c.auth.signOut();
  }

  Future<void> subscribeRealtime({
    required String userId,
    required VoidCallback onRemoteChange,
  }) async {
    final c = client;
    if (c == null) return;
    await unsubscribeRealtime();

    _realtimeChannel = c
        .channel('fitcheck_user_$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'workout_sessions',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) => onRemoteChange(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'workout_sets',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) => onRemoteChange(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'body_weight_logs',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) => onRemoteChange(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'personal_records',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) => onRemoteChange(),
        )
        .subscribe();
  }

  Future<void> unsubscribeRealtime() async {
    if (_realtimeChannel != null && client != null) {
      await client!.removeChannel(_realtimeChannel!);
      _realtimeChannel = null;
    }
  }

  Future<RemoteFitcheckSnapshot?> pullSnapshot(String userId) async {
    final c = client;
    if (c == null) return null;

    final daysResp = await c
        .from('workout_days')
        .select()
        .order('day_of_week', ascending: true);
    final exResp = await c.from('exercises').select().order('name');
    final weResp = await c
        .from('workout_exercises')
        .select()
        .order('sort_order', ascending: true);

    final profileResp = await c
        .from('users_profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();

    final sessionsResp = await c
        .from('workout_sessions')
        .select()
        .eq('user_id', userId)
        .order('session_date', ascending: false);

    final setsResp = await c
        .from('workout_sets')
        .select()
        .eq('user_id', userId)
        .order('set_number', ascending: true);

    final weightsResp = await c
        .from('body_weight_logs')
        .select()
        .eq('user_id', userId)
        .order('logged_date', ascending: false);

    final prsResp =
        await c.from('personal_records').select().eq('user_id', userId);

    return RemoteFitcheckSnapshot(
      workoutDays: (daysResp as List)
          .map((e) => WorkoutDay.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      exercises: (exResp as List)
          .map((e) => Exercise.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      workoutExercises: (weResp as List)
          .map((e) => WorkoutExercise.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      profile: profileResp != null
          ? UserProfile.fromJson(Map<String, dynamic>.from(profileResp))
          : null,
      sessions: (sessionsResp as List)
          .map((e) => WorkoutSession.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      sets: (setsResp as List)
          .map((e) => WorkoutSet.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      bodyWeightLogs: (weightsResp as List)
          .map((e) => BodyWeightLog.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      personalRecords: (prsResp as List)
          .map((e) => PersonalRecord.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }

  Future<void> upsertProfile(UserProfile profile) async {
    final c = client;
    if (c == null || currentUser == null) return;
    await c.from('users_profiles').upsert(profile.toJson());
  }

  Future<void> upsertSession(WorkoutSession session) async {
    final c = client;
    if (c == null || currentUser == null) return;
    await c.from('workout_sessions').upsert(session.toJson());
  }

  Future<void> upsertSet(WorkoutSet set) async {
    final c = client;
    if (c == null || currentUser == null) return;
    await c.from('workout_sets').upsert(set.toJson());
  }

  Future<void> upsertSetsBatch(List<WorkoutSet> sets) async {
    final c = client;
    if (c == null || currentUser == null || sets.isEmpty) return;
    await c.from('workout_sets').upsert(sets.map((s) => s.toJson()).toList());
  }

  Future<void> deleteSet(String setId) async {
    final c = client;
    if (c == null || currentUser == null) return;
    await c.from('workout_sets').delete().eq('id', setId);
  }

  Future<void> upsertBodyWeightLog(BodyWeightLog log) async {
    final c = client;
    if (c == null || currentUser == null) return;
    await c.from('body_weight_logs').upsert(
          log.toJson(),
          onConflict: 'user_id,logged_date',
        );
  }

  Future<void> deleteBodyWeightLog(String logId) async {
    final c = client;
    if (c == null || currentUser == null) return;
    await c.from('body_weight_logs').delete().eq('id', logId);
  }

  Future<void> upsertPersonalRecord(PersonalRecord pr) async {
    final c = client;
    if (c == null || currentUser == null) return;
    await c.from('personal_records').upsert(
          pr.toJson(),
          onConflict: 'user_id,exercise_id',
        );
  }
}

class RemoteFitcheckSnapshot {
  const RemoteFitcheckSnapshot({
    required this.workoutDays,
    required this.exercises,
    required this.workoutExercises,
    required this.profile,
    required this.sessions,
    required this.sets,
    required this.bodyWeightLogs,
    required this.personalRecords,
  });

  final List<WorkoutDay> workoutDays;
  final List<Exercise> exercises;
  final List<WorkoutExercise> workoutExercises;
  final UserProfile? profile;
  final List<WorkoutSession> sessions;
  final List<WorkoutSet> sets;
  final List<BodyWeightLog> bodyWeightLogs;
  final List<PersonalRecord> personalRecords;
}
