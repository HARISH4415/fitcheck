import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:fitcheck/data/seed_data.dart';
import 'package:fitcheck/models/fitcheck_models.dart';
import 'package:fitcheck/services/supabase_sync_service.dart';

class FitcheckStore extends ChangeNotifier {
  FitcheckStore({SupabaseSyncService? syncService})
      : _sync = syncService ?? SupabaseSyncService();

  static const _uuid = Uuid();
  static const _kProfileKey = 'fitcheck_profile_v1';
  static const _kSessionsKey = 'fitcheck_sessions_v1';
  static const _kSetsKey = 'fitcheck_sets_v1';
  static const _kWeightsKey = 'fitcheck_body_weights_v1';
  static const _kPrsKey = 'fitcheck_prs_v1';
  static const _kSupabaseCredsKey = 'fitcheck_supabase_creds_v1';
  static const _kRestChecklistKey = 'fitcheck_rest_checklist_v1';

  final SupabaseSyncService _sync;
  SharedPreferences? _prefs;

  bool _isLoading = true;
  String? _syncError;
  bool _isSyncing = false;

  SupabaseCredentials _supabaseCredentials =
      const SupabaseCredentials(url: '', anonKey: '');

  UserProfile _profile = const UserProfile(
    id: 'local-user',
    name: 'Athlete',
    fitnessGoal: 'Muscle Gain',
    experienceLevel: 'Intermediate',
  );

  List<WorkoutDay> _workoutDays = List<WorkoutDay>.from(seedWorkoutDays);
  List<Exercise> _exercises = List<Exercise>.from(seedExercises);
  List<WorkoutExercise> _workoutExercises =
      List<WorkoutExercise>.from(seedWorkoutExercises);

  List<WorkoutSession> _sessions = [];
  List<WorkoutSet> _sets = [];
  List<BodyWeightLog> _bodyWeightLogs = [];
  Map<String, PersonalRecord> _personalRecords = {};
  Map<String, List<String>> _restChecklistByDate = {};

  // Active navigation & selected workout day
  int _navIndex = 0;
  int _selectedWorkoutDayOfWeek = DateTime.now().weekday;

  // Persistent rest timer state
  Timer? _restTimer;
  Timer? _noteSaveDebounce;
  final ValueNotifier<int> restTickNotifier = ValueNotifier<int>(0);
  int _restRemainingSeconds = 0;
  int _restTotalSeconds = 90;
  bool _isRestRunning = false;
  String? _restExerciseName;

  // Getters
  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  String? get syncError => _syncError;
  bool get isSupabaseConfigured => _supabaseCredentials.isConfigured;
  bool get isSupabaseConnected => _sync.isConnected;
  bool get isAuthenticated => _sync.currentUser != null;
  String? get authenticatedEmail => _sync.currentUser?.email;
  SupabaseCredentials get supabaseCredentials => _supabaseCredentials;

  UserProfile get profile => _profile;
  List<WorkoutDay> get workoutDays => _workoutDays;
  List<Exercise> get exercises => _exercises;
  List<WorkoutExercise> get workoutExercises => _workoutExercises;
  List<WorkoutSession> get sessions => _sessions;
  List<WorkoutSet> get sets => _sets;
  List<BodyWeightLog> get bodyWeightLogs => _bodyWeightLogs;
  Map<String, PersonalRecord> get personalRecords => _personalRecords;

  int get navIndex => _navIndex;
  int get selectedWorkoutDayOfWeek => _selectedWorkoutDayOfWeek;

  int get restRemainingSeconds => _restRemainingSeconds;
  int get restTotalSeconds => _restTotalSeconds;
  bool get isRestRunning => _isRestRunning;
  bool get hasActiveRestTimer =>
      _restRemainingSeconds > 0 || _isRestRunning;
  String? get restExerciseName => _restExerciseName;

  String get activeUserId => _sync.currentUser?.id ?? _profile.id;

  // Date helpers (strictly local date)
  DateTime get nowLocal => DateTime.now();
  int get todayWeekday => nowLocal.weekday; // 1 = Mon .. 7 = Sun

  static String formatDateKey(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

  String get todayDateKey => formatDateKey(nowLocal);

  DateTime dateForCurrentWeekDay(int dayOfWeek) {
    final today = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    return today.add(Duration(days: dayOfWeek - today.weekday));
  }

  String dateKeyForCurrentWeekDay(int dayOfWeek) =>
      formatDateKey(dateForCurrentWeekDay(dayOfWeek));

  WorkoutDay get todayWorkoutDay => workoutDayByWeekday(todayWeekday);
  WorkoutDay get selectedWorkoutDay =>
      workoutDayByWeekday(_selectedWorkoutDayOfWeek);

  WorkoutDay workoutDayByWeekday(int dayOfWeek) {
    return _workoutDays.firstWhere(
      (d) => d.dayOfWeek == dayOfWeek,
      orElse: () => _workoutDays.first,
    );
  }

  WorkoutDay? workoutDayById(String id) {
    for (final d in _workoutDays) {
      if (d.id == id) return d;
    }
    return null;
  }

  Exercise? exerciseById(String id) {
    for (final e in _exercises) {
      if (e.id == id) return e;
    }
    return null;
  }

  List<WorkoutExercise> exercisesForDay(String workoutDayId) {
    final list = _workoutExercises
        .where((we) => we.workoutDayId == workoutDayId)
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return list;
  }

  List<WorkoutDay> workoutDaysForExercise(String exerciseId) {
    final dayIds = _workoutExercises
        .where((we) => we.exerciseId == exerciseId)
        .map((we) => we.workoutDayId)
        .toSet();
    return _workoutDays.where((d) => dayIds.contains(d.id)).toList()
      ..sort((a, b) => a.dayOfWeek.compareTo(b.dayOfWeek));
  }

  /// Initialize local store and optional Supabase connection.
  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    _prefs = await SharedPreferences.getInstance();
    await _loadFromPrefs();

    _supabaseCredentials = SupabaseSyncService.resolveInitialCredentials(
      _supabaseCredentials,
    );

    if (_supabaseCredentials.isConfigured) {
      final ok = await _sync.initialize(_supabaseCredentials);
      if (ok && _sync.currentUser != null) {
        await syncFromSupabase();
        await _sync.subscribeRealtime(
          userId: _sync.currentUser!.id,
          onRemoteChange: () => syncFromSupabase(silent: true),
        );
      }
    }

    _recomputePersonalRecords(saveToDisk: false);
    _isLoading = false;
    notifyListeners();
  }

  Future<void> _loadFromPrefs() async {
    final prefs = _prefs;
    if (prefs == null) return;

    final credsJson = prefs.getString(_kSupabaseCredsKey);
    if (credsJson != null && credsJson.isNotEmpty) {
      _supabaseCredentials = SupabaseCredentials.fromJson(
        Map<String, dynamic>.from(jsonDecode(credsJson)),
      );
    }

    final profileJson = prefs.getString(_kProfileKey);
    if (profileJson != null && profileJson.isNotEmpty) {
      _profile = UserProfile.fromJson(
        Map<String, dynamic>.from(jsonDecode(profileJson)),
      );
    }

    final sessionsJson = prefs.getString(_kSessionsKey);
    if (sessionsJson != null && sessionsJson.isNotEmpty) {
      final list = jsonDecode(sessionsJson) as List;
      _sessions = list
          .map((e) => WorkoutSession.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }

    final setsJson = prefs.getString(_kSetsKey);
    if (setsJson != null && setsJson.isNotEmpty) {
      final list = jsonDecode(setsJson) as List;
      _sets = list
          .map((e) => WorkoutSet.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }

    final weightsJson = prefs.getString(_kWeightsKey);
    if (weightsJson != null && weightsJson.isNotEmpty) {
      final list = jsonDecode(weightsJson) as List;
      _bodyWeightLogs = list
          .map((e) => BodyWeightLog.fromJson(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((a, b) => b.loggedDate.compareTo(a.loggedDate));
    }

    final prsJson = prefs.getString(_kPrsKey);
    if (prsJson != null && prsJson.isNotEmpty) {
      final list = jsonDecode(prsJson) as List;
      _personalRecords = {
        for (final item in list)
          (item['exercise_id'] as String):
              PersonalRecord.fromJson(Map<String, dynamic>.from(item)),
      };
    }

    final restJson = prefs.getString(_kRestChecklistKey);
    if (restJson != null && restJson.isNotEmpty) {
      final map = Map<String, dynamic>.from(jsonDecode(restJson));
      _restChecklistByDate = map.map(
        (k, v) => MapEntry(k, List<String>.from(v as List)),
      );
    }
  }

  Future<void> _saveToPrefs() async {
    final prefs = _prefs;
    if (prefs == null) return;

    await Future.wait([
      prefs.setString(_kProfileKey, jsonEncode(_profile.toJson())),
      prefs.setString(
        _kSessionsKey,
        jsonEncode(_sessions.map((s) => s.toJson()).toList()),
      ),
      prefs.setString(
        _kSetsKey,
        jsonEncode(_sets.map((s) => s.toJson()).toList()),
      ),
      prefs.setString(
        _kWeightsKey,
        jsonEncode(_bodyWeightLogs.map((w) => w.toJson()).toList()),
      ),
      prefs.setString(
        _kPrsKey,
        jsonEncode(_personalRecords.values.map((p) => p.toJson()).toList()),
      ),
      prefs.setString(
        _kSupabaseCredsKey,
        jsonEncode(_supabaseCredentials.toJson()),
      ),
      prefs.setString(_kRestChecklistKey, jsonEncode(_restChecklistByDate)),
    ]);
  }

  // Navigation
  void setNavIndex(int index) {
    _navIndex = index;
    notifyListeners();
  }

  void openWorkoutDay(int dayOfWeek) {
    _selectedWorkoutDayOfWeek = dayOfWeek;
    _navIndex = 1;
    notifyListeners();
  }

  // Supabase Auth & Config
  Future<bool> configureSupabase(SupabaseCredentials creds) async {
    _supabaseCredentials = creds;
    await _saveToPrefs();
    final ok = await _sync.initialize(creds);
    if (ok && _sync.currentUser != null) {
      await syncFromSupabase();
    }
    notifyListeners();
    return ok;
  }

  Future<String?> signInWithEmail(String email, String password) async {
    try {
      _syncError = null;
      final res = await _sync.signIn(email: email, password: password);
      if (res?.user != null) {
        await _migrateLocalUserIds(res!.user!.id);
        await syncFromSupabase();
        await _sync.subscribeRealtime(
          userId: res.user!.id,
          onRemoteChange: () => syncFromSupabase(silent: true),
        );
      }
      notifyListeners();
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> signUpWithEmail({
    required String email,
    required String password,
    required String name,
  }) async {
    try {
      _syncError = null;
      final res = await _sync.signUp(
        email: email,
        password: password,
        name: name,
      );
      if (res?.user != null) {
        _profile = _profile.copyWith(id: res!.user!.id, name: name);
        await _migrateLocalUserIds(res.user!.id);
        await _sync.upsertProfile(_profile);
        await _pushLocalDataToSupabase();
        await _sync.subscribeRealtime(
          userId: res.user!.id,
          onRemoteChange: () => syncFromSupabase(silent: true),
        );
      }
      notifyListeners();
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<void> signOut() async {
    await _sync.signOut();
    notifyListeners();
  }

  Future<void> _migrateLocalUserIds(String newUserId) async {
    _profile = _profile.copyWith(id: newUserId);
    _sessions = _sessions.map((s) => s.copyWith(userId: newUserId)).toList();
    _sets = _sets.map((s) => s.copyWith(userId: newUserId)).toList();
    _bodyWeightLogs = _bodyWeightLogs
        .map(
          (w) => BodyWeightLog(
            id: w.id,
            userId: newUserId,
            loggedDate: w.loggedDate,
            weightKg: w.weightKg,
            note: w.note,
          ),
        )
        .toList();
    _personalRecords = _personalRecords.map(
      (k, v) => MapEntry(
        k,
        PersonalRecord(
          id: v.id,
          userId: newUserId,
          exerciseId: v.exerciseId,
          maxWeightKg: v.maxWeightKg,
          bestReps: v.bestReps,
          bestVolumeKg: v.bestVolumeKg,
          achievedAt: v.achievedAt,
          sessionId: v.sessionId,
        ),
      ),
    );
    await _saveToPrefs();
  }

  Future<void> _pushLocalDataToSupabase() async {
    if (!isAuthenticated) return;
    await _sync.upsertProfile(_profile);
    for (final s in _sessions) {
      await _sync.upsertSession(s);
    }
    await _sync.upsertSetsBatch(_sets);
    for (final w in _bodyWeightLogs) {
      await _sync.upsertBodyWeightLog(w);
    }
    for (final pr in _personalRecords.values) {
      await _sync.upsertPersonalRecord(pr);
    }
  }

  Future<void> syncFromSupabase({bool silent = false}) async {
    final user = _sync.currentUser;
    if (user == null) return;
    if (!silent) {
      _isSyncing = true;
      _syncError = null;
      notifyListeners();
    }

    try {
      final snap = await _sync.pullSnapshot(user.id);
      if (snap != null) {
        if (snap.workoutDays.isNotEmpty) _workoutDays = snap.workoutDays;
        if (snap.exercises.isNotEmpty) _exercises = snap.exercises;
        if (snap.workoutExercises.isNotEmpty) {
          _workoutExercises = snap.workoutExercises;
        }
        if (snap.profile != null) {
          _profile = snap.profile!;
        } else {
          await _sync.upsertProfile(_profile.copyWith(id: user.id));
        }
        if (snap.sessions.isNotEmpty) {
          _sessions = snap.sessions;
          _sets = snap.sets;
        } else if (_sessions.isNotEmpty) {
          await _pushLocalDataToSupabase();
        }
        if (snap.bodyWeightLogs.isNotEmpty) {
          _bodyWeightLogs = snap.bodyWeightLogs;
        }
        if (snap.personalRecords.isNotEmpty) {
          _personalRecords = {
            for (final pr in snap.personalRecords) pr.exerciseId: pr,
          };
        }
        _recomputePersonalRecords(saveToDisk: false);
        await _saveToPrefs();
      }
    } catch (e) {
      _syncError = e.toString();
      debugPrint('Supabase sync error: $e');
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  // Session & Set Lookup
  WorkoutSession? sessionForDayAndDate(String workoutDayId, String dateKey) {
    for (final s in _sessions) {
      if (s.workoutDayId == workoutDayId && s.sessionDate == dateKey) {
        return s;
      }
    }
    return null;
  }

  List<WorkoutSet> setsForSession(String sessionId) {
    return _sets.where((s) => s.sessionId == sessionId).toList()
      ..sort((a, b) => a.setNumber.compareTo(b.setNumber));
  }

  List<WorkoutSet> setsForExerciseInSession(
    String sessionId,
    String workoutExerciseId,
  ) {
    return _sets
        .where(
          (s) =>
              s.sessionId == sessionId &&
              s.workoutExerciseId == workoutExerciseId,
        )
        .toList()
      ..sort((a, b) => a.setNumber.compareTo(b.setNumber));
  }

  /// Finds the latest completed sets for [exerciseId] from any prior session
  /// so new workouts prefill realistic starting weights without altering the program.
  List<WorkoutSet> _previousSetsForExercise(
    String exerciseId,
    String excludeSessionId,
  ) {
    final matchingSessions = _sessions
        .where((s) => s.id != excludeSessionId)
        .toList()
      ..sort((a, b) => b.sessionDate.compareTo(a.sessionDate));

    for (final s in matchingSessions) {
      final exSets = _sets
          .where(
            (st) =>
                st.sessionId == s.id &&
                st.exerciseId == exerciseId &&
                st.isCompleted,
          )
          .toList()
        ..sort((a, b) => a.setNumber.compareTo(b.setNumber));
      if (exSets.isNotEmpty) return exSets;
    }
    return const [];
  }

  /// Ensures a persistent [WorkoutSession] and its target sets exist for [day] on [dateKey].
  Future<WorkoutSession> ensureSession({
    required WorkoutDay day,
    required String dateKey,
  }) async {
    final existing = sessionForDayAndDate(day.id, dateKey);
    if (existing != null) return existing;

    final session = WorkoutSession(
      id: _uuid.v4(),
      userId: activeUserId,
      workoutDayId: day.id,
      sessionDate: dateKey,
      status: WorkoutSessionStatus.inProgress,
      startedAt: DateTime.now(),
    );

    final dayExercises = exercisesForDay(day.id);
    final newSets = <WorkoutSet>[];
    for (final we in dayExercises) {
      final prevSets = _previousSetsForExercise(we.exerciseId, session.id);
      for (int i = 1; i <= we.targetSets; i++) {
        final prev = i - 1 < prevSets.length
            ? prevSets[i - 1]
            : (prevSets.isNotEmpty ? prevSets.last : null);
        newSets.add(
          WorkoutSet(
            id: _uuid.v4(),
            sessionId: session.id,
            userId: activeUserId,
            workoutExerciseId: we.id,
            exerciseId: we.exerciseId,
            setNumber: i,
            weightKg: prev?.weightKg ?? 0,
            repsCompleted: prev?.repsCompleted ?? we.defaultRepTarget,
            isCompleted: false,
            isExtraSet: false,
          ),
        );
      }
    }

    _sessions = [session, ..._sessions];
    _sets = [..._sets, ...newSets];
    notifyListeners();

    await _saveToPrefs();
    unawaited(_sync.upsertSession(session));
    unawaited(_sync.upsertSetsBatch(newSets));
    return session;
  }

  Future<void> updateSet({
    required String setId,
    double? weightKg,
    int? repsCompleted,
    bool? isCompleted,
    int? autoStartRestSeconds,
    String? exerciseName,
  }) async {
    final idx = _sets.indexWhere((s) => s.id == setId);
    if (idx == -1) return;

    final current = _sets[idx];
    final nextCompleted = isCompleted ?? current.isCompleted;
    final updated = current.copyWith(
      weightKg: weightKg?.clamp(0, 999).toDouble(),
      repsCompleted: repsCompleted?.clamp(0, 999),
      isCompleted: nextCompleted,
      completedAt: nextCompleted
          ? (current.completedAt ?? DateTime.now())
          : null,
      clearCompletedAt: !nextCompleted,
    );

    _sets[idx] = updated;

    // If all non-skipped sets in the session are completed, keep session updated;
    // if user unchecks a set on a completed session, keep history intact or reopen gracefully.
    _recomputePersonalRecords(saveToDisk: false);
    notifyListeners();

    if (isCompleted == true &&
        !current.isCompleted &&
        autoStartRestSeconds != null &&
        autoStartRestSeconds > 0) {
      startRestTimer(autoStartRestSeconds, exerciseName: exerciseName);
    }

    await _saveToPrefs();
    unawaited(_sync.upsertSet(updated));
    final pr = _personalRecords[updated.exerciseId];
    if (pr != null) {
      unawaited(_sync.upsertPersonalRecord(pr));
    }
  }

  Future<void> addExtraSet({
    required String sessionId,
    required WorkoutExercise workoutExercise,
  }) async {
    final currentSets =
        setsForExerciseInSession(sessionId, workoutExercise.id);
    final nextNumber =
        currentSets.isEmpty ? 1 : currentSets.last.setNumber + 1;
    final template = currentSets.isNotEmpty ? currentSets.last : null;

    final newSet = WorkoutSet(
      id: _uuid.v4(),
      sessionId: sessionId,
      userId: activeUserId,
      workoutExerciseId: workoutExercise.id,
      exerciseId: workoutExercise.exerciseId,
      setNumber: nextNumber,
      weightKg: template?.weightKg ?? 0,
      repsCompleted: template?.repsCompleted ?? workoutExercise.defaultRepTarget,
      isCompleted: false,
      isExtraSet: true,
    );

    _sets = [..._sets, newSet];
    notifyListeners();

    await _saveToPrefs();
    unawaited(_sync.upsertSet(newSet));
  }

  Future<void> removeExtraSet(String setId) async {
    final idx = _sets.indexWhere((s) => s.id == setId);
    if (idx == -1) return;
    final target = _sets[idx];
    if (!target.isExtraSet) return;

    _sets.removeAt(idx);
    // Re-number sets for that workoutExercise in that session cleanly
    final remaining = setsForExerciseInSession(
      target.sessionId,
      target.workoutExerciseId,
    );
    for (int i = 0; i < remaining.length; i++) {
      final expectedNum = i + 1;
      if (remaining[i].setNumber != expectedNum) {
        final sIdx = _sets.indexWhere((s) => s.id == remaining[i].id);
        if (sIdx != -1) {
          _sets[sIdx] = _sets[sIdx].copyWith(setNumber: expectedNum);
        }
      }
    }

    _recomputePersonalRecords(saveToDisk: false);
    notifyListeners();

    await _saveToPrefs();
    unawaited(_sync.deleteSet(setId));
  }

  Future<void> toggleSkipExercise({
    required String sessionId,
    required String workoutExerciseId,
  }) async {
    final idx = _sessions.indexWhere((s) => s.id == sessionId);
    if (idx == -1) return;

    final current = _sessions[idx];
    final skipped = List<String>.from(current.skippedWorkoutExerciseIds);
    if (skipped.contains(workoutExerciseId)) {
      skipped.remove(workoutExerciseId);
    } else {
      skipped.add(workoutExerciseId);
    }

    final updated = current.copyWith(skippedWorkoutExerciseIds: skipped);
    _sessions[idx] = updated;
    notifyListeners();

    await _saveToPrefs();
    unawaited(_sync.upsertSession(updated));
  }

  Future<void> updateExerciseNote({
    required String sessionId,
    required String workoutExerciseId,
    required String note,
  }) async {
    final idx = _sessions.indexWhere((s) => s.id == sessionId);
    if (idx == -1) return;

    final current = _sessions[idx];
    final nextNotes = Map<String, String>.from(current.exerciseNotes);
    if (note.trim().isEmpty) {
      nextNotes.remove(workoutExerciseId);
    } else {
      nextNotes[workoutExerciseId] = note;
    }

    final updated = current.copyWith(exerciseNotes: nextNotes);
    _sessions[idx] = updated;

    _noteSaveDebounce?.cancel();
    _noteSaveDebounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_saveToPrefs());
      unawaited(_sync.upsertSession(updated));
    });
  }

  Future<void> completeSession(String sessionId) async {
    final idx = _sessions.indexWhere((s) => s.id == sessionId);
    if (idx == -1) return;

    final updated = _sessions[idx].copyWith(
      status: WorkoutSessionStatus.completed,
      completedAt: DateTime.now(),
    );
    _sessions[idx] = updated;
    _recomputePersonalRecords(saveToDisk: false);
    notifyListeners();

    await _saveToPrefs();
    unawaited(_sync.upsertSession(updated));
  }

  Future<void> reopenSession(String sessionId) async {
    final idx = _sessions.indexWhere((s) => s.id == sessionId);
    if (idx == -1) return;

    final updated = _sessions[idx].copyWith(
      status: WorkoutSessionStatus.inProgress,
      clearCompletedAt: true,
    );
    _sessions[idx] = updated;
    notifyListeners();

    await _saveToPrefs();
    unawaited(_sync.upsertSession(updated));
  }

  // Rest Day light activity checklist
  List<String> restChecklistForDate(String dateKey) {
    return _restChecklistByDate[dateKey] ?? const [];
  }

  Future<void> toggleRestActivity(String dateKey, String activityId) async {
    final list = List<String>.from(_restChecklistByDate[dateKey] ?? const []);
    if (list.contains(activityId)) {
      list.remove(activityId);
    } else {
      list.add(activityId);
    }
    _restChecklistByDate[dateKey] = list;
    notifyListeners();
    await _saveToPrefs();
  }

  // Rest Timer Controls
  void startRestTimer(int seconds, {String? exerciseName}) {
    final wasVisible = hasActiveRestTimer;
    _restTimer?.cancel();
    _restTotalSeconds = seconds.clamp(10, 600);
    _restRemainingSeconds = _restTotalSeconds;
    _isRestRunning = true;
    _restExerciseName = exerciseName;
    restTickNotifier.value++;
    if (!wasVisible) {
      notifyListeners();
    }

    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_isRestRunning) return;
      if (_restRemainingSeconds <= 1) {
        _restRemainingSeconds = 0;
        _isRestRunning = false;
        timer.cancel();
        restTickNotifier.value++;
        notifyListeners();
      } else {
        _restRemainingSeconds--;
        restTickNotifier.value++;
      }
    });
  }

  void togglePauseRestTimer() {
    if (_restRemainingSeconds <= 0) return;
    _isRestRunning = !_isRestRunning;
    restTickNotifier.value++;
  }

  void adjustRestTimer(int deltaSeconds) {
    final next = (_restRemainingSeconds + deltaSeconds).clamp(0, 600);
    _restRemainingSeconds = next;
    if (next > _restTotalSeconds) _restTotalSeconds = next;
    if (next == 0) {
      _isRestRunning = false;
      _restTimer?.cancel();
      restTickNotifier.value++;
      notifyListeners();
    } else {
      restTickNotifier.value++;
    }
  }

  void stopRestTimer() {
    _restTimer?.cancel();
    _restRemainingSeconds = 0;
    _isRestRunning = false;
    _restExerciseName = null;
    restTickNotifier.value++;
    notifyListeners();
  }

  // Profile & Body Weight
  Future<void> updateProfile(UserProfile updatedProfile) async {
    _profile = updatedProfile.copyWith(updatedAt: DateTime.now());
    notifyListeners();

    await _saveToPrefs();
    unawaited(_sync.upsertProfile(_profile));
  }

  Future<void> logBodyWeight({
    required double weightKg,
    required DateTime date,
    String note = '',
  }) async {
    final dateKey = formatDateKey(date);
    final existingIdx =
        _bodyWeightLogs.indexWhere((w) => w.loggedDate == dateKey);

    final entry = BodyWeightLog(
      id: existingIdx != -1 ? _bodyWeightLogs[existingIdx].id : _uuid.v4(),
      userId: activeUserId,
      loggedDate: dateKey,
      weightKg: weightKg,
      note: note.trim(),
    );

    if (existingIdx != -1) {
      _bodyWeightLogs[existingIdx] = entry;
    } else {
      _bodyWeightLogs = [entry, ..._bodyWeightLogs];
    }
    _bodyWeightLogs.sort((a, b) => b.loggedDate.compareTo(a.loggedDate));

    // Keep profile's current weight synced to most recent log
    if (_bodyWeightLogs.isNotEmpty &&
        _bodyWeightLogs.first.loggedDate == dateKey) {
      _profile = _profile.copyWith(
        currentWeightKg: weightKg,
        updatedAt: DateTime.now(),
      );
      unawaited(_sync.upsertProfile(_profile));
    }

    notifyListeners();
    await _saveToPrefs();
    unawaited(_sync.upsertBodyWeightLog(entry));
  }

  Future<void> deleteBodyWeightLog(String logId) async {
    _bodyWeightLogs.removeWhere((w) => w.id == logId);
    notifyListeners();
    await _saveToPrefs();
    unawaited(_sync.deleteBodyWeightLog(logId));
  }

  // Completion & Analytics Calculations (100% derived from actual recorded data)

  double exerciseCompletionRatio(
    WorkoutSession session,
    String workoutExerciseId,
  ) {
    if (session.skippedWorkoutExerciseIds.contains(workoutExerciseId)) {
      return 1.0;
    }
    final exSets = setsForExerciseInSession(session.id, workoutExerciseId);
    if (exSets.isEmpty) return 0;
    final done = exSets.where((s) => s.isCompleted).length;
    return done / exSets.length;
  }

  double sessionCompletionRatio(WorkoutSession? session, WorkoutDay day) {
    if (day.isRestDay) return 1.0;
    if (session == null) return 0.0;
    final dayExercises = exercisesForDay(day.id);
    if (dayExercises.isEmpty) return 0.0;

    final activeExercises = dayExercises
        .where((we) => !session.skippedWorkoutExerciseIds.contains(we.id))
        .toList();
    if (activeExercises.isEmpty) {
      return session.isCompleted ? 1.0 : 0.0;
    }

    int totalSets = 0;
    int completedSets = 0;
    for (final we in activeExercises) {
      final exSets = setsForExerciseInSession(session.id, we.id);
      if (exSets.isEmpty) {
        totalSets += we.targetSets;
      } else {
        totalSets += exSets.length;
        completedSets += exSets.where((s) => s.isCompleted).length;
      }
    }

    if (totalSets == 0) return 0.0;
    return (completedSets / totalSets).clamp(0.0, 1.0);
  }

  int scheduledSetsForDay(WorkoutDay day) {
    if (day.isRestDay) return 0;
    return exercisesForDay(day.id)
        .fold<int>(0, (sum, we) => sum + we.targetSets);
  }

  int get todayExerciseCount =>
      todayWorkoutDay.isRestDay ? 0 : exercisesForDay(todayWorkoutDay.id).length;

  int get todayScheduledSets => scheduledSetsForDay(todayWorkoutDay);

  WorkoutSession? get todaySession =>
      sessionForDayAndDate(todayWorkoutDay.id, todayDateKey);

  double get todayCompletionPercentage {
    if (todayWorkoutDay.isRestDay) return 100.0;
    return sessionCompletionRatio(todaySession, todayWorkoutDay) * 100.0;
  }

  double get weeklyCompletionPercentage {
    double sum = 0;
    int trainingDays = 0;
    for (final day in _workoutDays) {
      if (day.isRestDay) continue;
      trainingDays++;
      final dateKey = dateKeyForCurrentWeekDay(day.dayOfWeek);
      final sess = sessionForDayAndDate(day.id, dateKey);
      sum += sessionCompletionRatio(sess, day);
    }
    if (trainingDays == 0) return 0;
    return (sum / trainingDays) * 100.0;
  }

  int get completedDaysThisWeek {
    int count = 0;
    for (final day in _workoutDays) {
      if (day.isRestDay) continue;
      final dateKey = dateKeyForCurrentWeekDay(day.dayOfWeek);
      final sess = sessionForDayAndDate(day.id, dateKey);
      if (sess != null && sess.isCompleted) {
        count++;
      }
    }
    return count;
  }

  int get totalWorkoutsCompleted =>
      _sessions.where((s) => s.isCompleted).length;

  double get totalTrainingVolumeKg =>
      _sets.fold<double>(0, (sum, s) => sum + s.volumeKg);

  double sessionVolumeKg(String sessionId) {
    return _sets
        .where((s) => s.sessionId == sessionId)
        .fold<double>(0, (sum, s) => sum + s.volumeKg);
  }

  int sessionCompletedSetsCount(String sessionId) {
    return _sets
        .where((s) => s.sessionId == sessionId && s.isCompleted)
        .length;
  }

  /// Consecutive completed training days (Sunday rest day preserves streak).
  int get currentWorkoutStreak {
    final completedDates = _sessions
        .where((s) => s.isCompleted)
        .map((s) => s.sessionDate)
        .toSet();

    int streak = 0;
    DateTime cursor = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);

    // If today is a training day and not yet completed, check starting from yesterday
    // so an ongoing day does not prematurely reset an active streak.
    final todayKey = formatDateKey(cursor);
    if (cursor.weekday != DateTime.sunday &&
        !completedDates.contains(todayKey)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }

    for (int i = 0; i < 365; i++) {
      final key = formatDateKey(cursor);
      if (cursor.weekday == DateTime.sunday) {
        cursor = cursor.subtract(const Duration(days: 1));
        continue;
      }
      if (completedDates.contains(key)) {
        streak++;
        cursor = cursor.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }
    return streak;
  }

  /// Weekly frequency & volume buckets for the last [weeksCount] weeks (oldest -> newest).
  List<WeeklyProgressPoint> weeklyProgressSeries({int weeksCount = 8}) {
    final today = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    final currentMonday = today.subtract(Duration(days: today.weekday - 1));
    final points = <WeeklyProgressPoint>[];

    for (int offset = weeksCount - 1; offset >= 0; offset--) {
      final weekStart = currentMonday.subtract(Duration(days: offset * 7));
      final weekEnd = weekStart.add(const Duration(days: 6));
      final startKey = formatDateKey(weekStart);
      final endKey = formatDateKey(weekEnd);

      final weekSessions = _sessions.where(
        (s) =>
            s.sessionDate.compareTo(startKey) >= 0 &&
            s.sessionDate.compareTo(endKey) <= 0,
      );
      final completedCount = weekSessions.where((s) => s.isCompleted).length;
      final sessionIds = weekSessions.map((s) => s.id).toSet();
      final volume = _sets
          .where((st) => sessionIds.contains(st.sessionId))
          .fold<double>(0, (sum, st) => sum + st.volumeKg);

      points.add(
        WeeklyProgressPoint(
          weekStart: weekStart,
          label: DateFormat('M/d').format(weekStart),
          workoutsCompleted: completedCount,
          totalVolumeKg: volume,
        ),
      );
    }
    return points;
  }

  /// Weight progression series for a given [exerciseId] across sessions.
  List<ExerciseProgressPoint> exerciseProgression(String exerciseId) {
    final completedSets = _sets
        .where(
          (s) =>
              s.exerciseId == exerciseId &&
              s.isCompleted &&
              s.repsCompleted > 0,
        )
        .toList();

    final sessionById = {for (final s in _sessions) s.id: s};
    final byDate = <String, List<WorkoutSet>>{};

    for (final st in completedSets) {
      final sess = sessionById[st.sessionId];
      if (sess == null) continue;
      byDate.putIfAbsent(sess.sessionDate, () => []).add(st);
    }

    final sortedDates = byDate.keys.toList()..sort();
    return sortedDates.map((dateKey) {
      final daySets = byDate[dateKey]!;
      double maxWeight = 0;
      double totalVol = 0;
      int maxRepsAtMaxWeight = 0;
      for (final st in daySets) {
        totalVol += st.volumeKg;
        if (st.weightKg > maxWeight) {
          maxWeight = st.weightKg;
          maxRepsAtMaxWeight = st.repsCompleted;
        } else if (st.weightKg == maxWeight &&
            st.repsCompleted > maxRepsAtMaxWeight) {
          maxRepsAtMaxWeight = st.repsCompleted;
        }
      }
      final parts = dateKey.split('-');
      final dt = DateTime(
        int.parse(parts[0]),
        int.parse(parts[1]),
        int.parse(parts[2]),
      );
      return ExerciseProgressPoint(
        date: dt,
        dateKey: dateKey,
        maxWeightKg: maxWeight,
        bestReps: maxRepsAtMaxWeight,
        volumeKg: totalVol,
      );
    }).toList();
  }

  List<WorkoutSession> get sortedSessionHistory {
    final list = List<WorkoutSession>.from(_sessions);
    list.sort((a, b) => b.sessionDate.compareTo(a.sessionDate));
    return list;
  }

  void _recomputePersonalRecords({bool saveToDisk = true}) {
    final sessionById = {for (final s in _sessions) s.id: s};
    final nextPrs = <String, PersonalRecord>{};

    for (final st in _sets) {
      if (!st.isCompleted || st.repsCompleted <= 0) continue;
      final existing = nextPrs[st.exerciseId];
      final setVol = st.weightKg * st.repsCompleted;
      final sessDate = sessionById[st.sessionId]?.completedAt ??
          st.completedAt ??
          DateTime.now();

      if (existing == null) {
        nextPrs[st.exerciseId] = PersonalRecord(
          id: _personalRecords[st.exerciseId]?.id ?? _uuid.v4(),
          userId: activeUserId,
          exerciseId: st.exerciseId,
          maxWeightKg: st.weightKg,
          bestReps: st.repsCompleted,
          bestVolumeKg: setVol,
          achievedAt: sessDate,
          sessionId: st.sessionId,
        );
      } else {
        final beatsWeight = st.weightKg > existing.maxWeightKg ||
            (st.weightKg == existing.maxWeightKg &&
                st.repsCompleted > existing.bestReps);
        final bestVol = setVol > existing.bestVolumeKg
            ? setVol
            : existing.bestVolumeKg;

        nextPrs[st.exerciseId] = PersonalRecord(
          id: existing.id,
          userId: activeUserId,
          exerciseId: st.exerciseId,
          maxWeightKg: beatsWeight ? st.weightKg : existing.maxWeightKg,
          bestReps: beatsWeight ? st.repsCompleted : existing.bestReps,
          bestVolumeKg: bestVol,
          achievedAt: beatsWeight ? sessDate : existing.achievedAt,
          sessionId: beatsWeight ? st.sessionId : existing.sessionId,
        );
      }
    }

    _personalRecords = nextPrs;
    if (saveToDisk) {
      unawaited(_saveToPrefs());
    }
  }

  @override
  void dispose() {
    _restTimer?.cancel();
    _noteSaveDebounce?.cancel();
    restTickNotifier.dispose();
    unawaited(_sync.unsubscribeRealtime());
    super.dispose();
  }
}

class WeeklyProgressPoint {
  const WeeklyProgressPoint({
    required this.weekStart,
    required this.label,
    required this.workoutsCompleted,
    required this.totalVolumeKg,
  });

  final DateTime weekStart;
  final String label;
  final int workoutsCompleted;
  final double totalVolumeKg;
}

class ExerciseProgressPoint {
  const ExerciseProgressPoint({
    required this.date,
    required this.dateKey,
    required this.maxWeightKg,
    required this.bestReps,
    required this.volumeKg,
  });

  final DateTime date;
  final String dateKey;
  final double maxWeightKg;
  final int bestReps;
  final double volumeKg;
}
