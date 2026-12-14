import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:fitcheck/core/theme/app_theme.dart';
import 'package:fitcheck/data/seed_data.dart';
import 'package:fitcheck/models/fitcheck_models.dart';
import 'package:fitcheck/state/fitcheck_store.dart';
import 'package:fitcheck/widgets/exercise_video_player.dart';
import 'package:fitcheck/widgets/fit_widgets.dart';

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key, required this.store});

  final FitcheckStore store;

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  bool _autoRestOnCheck = true;
  String? _activeVideoWorkoutExerciseId;

  @override
  void initState() {
    super.initState();
    _ensureSelectedDaySession();
  }

  @override
  void didUpdateWidget(covariant WorkoutScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ensureSelectedDaySession();
  }

  void _ensureSelectedDaySession() {
    final day = widget.store.selectedWorkoutDay;
    if (day.isRestDay) return;
    final dateKey = widget.store.dateKeyForCurrentWeekDay(day.dayOfWeek);
    if (widget.store.sessionForDayAndDate(day.id, dateKey) == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.store.ensureSession(day: day, dateKey: dateKey);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final selectedDay = store.selectedWorkoutDay;
    final date = store.dateForCurrentWeekDay(selectedDay.dayOfWeek);
    final dateKey = FitcheckStore.formatDateKey(date);

    return Column(
      children: [
        // Monday–Sunday Strip Selector
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: const BoxDecoration(
            color: FitColors.bg,
            border: Border(bottom: BorderSide(color: FitColors.border)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: store.workoutDays.map((day) {
                final isSelected = day.dayOfWeek == selectedDay.dayOfWeek;
                final isToday = day.dayOfWeek == store.todayWeekday;
                final dKey = store.dateKeyForCurrentWeekDay(day.dayOfWeek);
                final sess = store.sessionForDayAndDate(day.id, dKey);
                final isDone = sess?.isCompleted ?? false;

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () {
                      setState(() => _activeVideoWorkoutExerciseId = null);
                      store.openWorkoutDay(day.dayOfWeek);
                      if (!day.isRestDay) {
                        store.ensureSession(day: day, dateKey: dKey);
                      }
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? FitColors.lime
                            : FitColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? FitColors.lime
                              : (isToday
                                  ? FitColors.lime.withValues(alpha: 0.6)
                                  : FitColors.border),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            day.shortDay,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: isSelected
                                  ? const Color(0xFF0A0D02)
                                  : FitColors.textPrimary,
                            ),
                          ),
                          if (isToday && !isSelected) ...[
                            const SizedBox(width: 5),
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: FitColors.lime,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                          if (isDone) ...[
                            const SizedBox(width: 5),
                            Icon(
                              Icons.check_circle,
                              size: 14,
                              color: isSelected
                                  ? const Color(0xFF0A0D02)
                                  : FitColors.lime,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),

        // Main Content
        Expanded(
          child: selectedDay.isRestDay
              ? _SundayRestView(
                  store: store,
                  day: selectedDay,
                  dateKey: dateKey,
                  date: date,
                )
              : _ActiveWorkoutView(
                  store: store,
                  day: selectedDay,
                  dateKey: dateKey,
                  date: date,
                  autoRestOnCheck: _autoRestOnCheck,
                  onToggleAutoRest: (val) =>
                      setState(() => _autoRestOnCheck = val),
                  activeVideoWorkoutExerciseId: _activeVideoWorkoutExerciseId,
                  onToggleVideo: (weId) {
                    setState(() {
                      _activeVideoWorkoutExerciseId =
                          _activeVideoWorkoutExerciseId == weId ? null : weId;
                    });
                  },
                ),
        ),
      ],
    );
  }
}

class _ActiveWorkoutView extends StatelessWidget {
  const _ActiveWorkoutView({
    required this.store,
    required this.day,
    required this.dateKey,
    required this.date,
    required this.autoRestOnCheck,
    required this.onToggleAutoRest,
    required this.activeVideoWorkoutExerciseId,
    required this.onToggleVideo,
  });

  final FitcheckStore store;
  final WorkoutDay day;
  final String dateKey;
  final DateTime date;
  final bool autoRestOnCheck;
  final ValueChanged<bool> onToggleAutoRest;
  final String? activeVideoWorkoutExerciseId;
  final ValueChanged<String> onToggleVideo;

  @override
  Widget build(BuildContext context) {
    final session = store.sessionForDayAndDate(day.id, dateKey);
    final dayExercises = store.exercisesForDay(day.id);

    if (session == null) {
      return Center(
        child: FilledButton.icon(
          onPressed: () => store.ensureSession(day: day, dateKey: dateKey),
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text('Start ${day.workoutName}'),
        ),
      );
    }

    final completionPct = store.sessionCompletionRatio(session, day) * 100.0;
    final completedSetsCount = store.sessionCompletedSetsCount(session.id);
    final totalSessionSets = store.setsForSession(session.id).length;
    final volumeKg = store.sessionVolumeKg(session.id);

    final horizontalPad = MediaQuery.of(context).size.width >= 600 ? 20.0 : 14.0;

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(horizontalPad, 16, horizontalPad, 40),
      itemCount: dayExercises.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            children: [
              // Workout Summary Header Card
              FitCard(
                highlighted: session.isCompleted,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${day.dayName} • ${DateFormat('MMM d, yyyy').format(date)}',
                                style: const TextStyle(
                                  color: FitColors.lime,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                day.workoutName,
                                style:
                                    Theme.of(context).textTheme.headlineMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                day.description,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        CircularPercentRing(
                          percent: completionPct,
                          size: 66,
                          strokeWidth: 6,
                          accent: session.isCompleted
                              ? FitColors.emerald
                              : FitColors.lime,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _MiniStat(
                          label: 'Sets',
                          value: '$completedSetsCount / $totalSessionSets',
                        ),
                        _MiniStat(
                          label: 'Volume',
                          value: '${volumeKg.round()} kg',
                        ),
                        FilterChip(
                          selected: autoRestOnCheck,
                          onSelected: onToggleAutoRest,
                          selectedColor: FitColors.limeTint,
                          checkmarkColor: FitColors.lime,
                          side: BorderSide(
                            color: autoRestOnCheck
                                ? FitColors.lime
                                : FitColors.border,
                          ),
                          label: const Text(
                            'Auto Rest Timer',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final stackButtons = constraints.maxWidth < 330;
                        final restButton = OutlinedButton.icon(
                          onPressed: () => _showQuickTimerSheet(context, store),
                          icon: const Icon(Icons.timer_outlined, size: 17),
                          label: const Text(
                            'Rest Timer',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                        final finishButton = session.isCompleted
                            ? OutlinedButton.icon(
                                onPressed: () =>
                                    store.reopenSession(session.id),
                                icon: const Icon(Icons.edit_outlined, size: 17),
                                label: const Text(
                                  'Completed ✓ (Edit)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              )
                            : FilledButton.icon(
                                onPressed: () async {
                                  await store.completeSession(session.id);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          '${day.workoutName} saved! Volume: ${volumeKg.round()} kg',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(
                                  Icons.check_circle_outline,
                                  size: 18,
                                ),
                                label: const Text(
                                  'Finish Workout',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );

                        if (stackButtons) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              finishButton,
                              const SizedBox(height: 8),
                              restButton,
                            ],
                          );
                        }

                        return Row(
                          children: [
                            Expanded(flex: 4, child: restButton),
                            const SizedBox(width: 10),
                            Expanded(flex: 5, child: finishButton),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          );
        }

        final we = dayExercises[index - 1];
        final exercise = store.exerciseById(we.exerciseId);
        if (exercise == null) return const SizedBox.shrink();
        final sets = store.setsForExerciseInSession(session.id, we.id);
        final isSkipped = session.skippedWorkoutExerciseIds.contains(we.id);
        final note = session.exerciseNotes[we.id] ?? '';
        final exPct = store.exerciseCompletionRatio(session, we.id) * 100.0;
        final pr = store.personalRecords[exercise.id];

        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _ExerciseTrackingCard(
            key: ValueKey(we.id),
            store: store,
            session: session,
            workoutExercise: we,
            exercise: exercise,
            sets: sets,
            isSkipped: isSkipped,
            note: note,
            completionPercent: exPct,
            personalRecord: pr,
            autoRestOnCheck: autoRestOnCheck,
            showVideo: activeVideoWorkoutExerciseId == we.id,
            onToggleVideo: () => onToggleVideo(we.id),
          ),
        );
      },
    );
  }

  void _showQuickTimerSheet(BuildContext context, FitcheckStore store) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: FitColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Start Rest Timer',
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              'Choose a rest duration between sets',
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [45, 60, 90, 120, 150, 180].map((sec) {
                return FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    backgroundColor: FitColors.surfaceElevated,
                    foregroundColor: FitColors.lime,
                    side: const BorderSide(color: FitColors.border),
                  ),
                  onPressed: () {
                    store.startRestTimer(sec, exerciseName: day.workoutName);
                    Navigator.pop(ctx);
                  },
                  child: Text(
                    sec >= 60 && sec % 60 == 0
                        ? '${sec ~/ 60} min'
                        : '${sec}s',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: FitColors.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: FitColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(fontSize: 12, color: FitColors.textSecondary),
          ),
          Text(
            value,
            style: tabularStyle(
              const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: FitColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseTrackingCard extends StatefulWidget {
  const _ExerciseTrackingCard({
    super.key,
    required this.store,
    required this.session,
    required this.workoutExercise,
    required this.exercise,
    required this.sets,
    required this.isSkipped,
    required this.note,
    required this.completionPercent,
    required this.personalRecord,
    required this.autoRestOnCheck,
    required this.showVideo,
    required this.onToggleVideo,
  });

  final FitcheckStore store;
  final WorkoutSession session;
  final WorkoutExercise workoutExercise;
  final Exercise exercise;
  final List<WorkoutSet> sets;
  final bool isSkipped;
  final String note;
  final double completionPercent;
  final PersonalRecord? personalRecord;
  final bool autoRestOnCheck;
  final bool showVideo;
  final VoidCallback onToggleVideo;

  @override
  State<_ExerciseTrackingCard> createState() => _ExerciseTrackingCardState();
}

class _ExerciseTrackingCardState extends State<_ExerciseTrackingCard> {
  bool _showNotes = false;
  late TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(text: widget.note);
    _showNotes = widget.note.isNotEmpty;
  }

  @override
  void didUpdateWidget(covariant _ExerciseTrackingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.note != widget.note &&
        _noteController.text != widget.note) {
      _noteController.text = widget.note;
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final we = widget.workoutExercise;
    final ex = widget.exercise;
    final videoAsset = videoAssetForExercise(ex);

    return FitCard(
      highlighted: !widget.isSkipped && widget.completionPercent >= 100,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        CategoryPill(category: ex.category),
                        if (widget.personalRecord != null &&
                            widget.personalRecord!.maxWeightKg > 0)
                          Text(
                            'PR ${widget.personalRecord!.maxWeightKg.toStringAsFixed(widget.personalRecord!.maxWeightKg % 1 == 0 ? 0 : 1)} kg × ${widget.personalRecord!.bestReps}',
                            style: tabularStyle(
                              const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: FitColors.amber,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      ex.name,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            decoration: widget.isSkipped
                                ? TextDecoration.lineThrough
                                : null,
                            color: widget.isSkipped
                                ? FitColors.textMuted
                                : FitColors.textPrimary,
                          ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Target: ${we.targetSets} sets × ${we.targetReps} reps',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 12.5,
                          ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    widget.isSkipped
                        ? 'Skipped'
                        : '${widget.completionPercent.round()}%',
                    style: tabularStyle(
                      TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: widget.isSkipped
                            ? FitColors.textMuted
                            : (widget.completionPercent >= 100
                                ? FitColors.lime
                                : FitColors.textPrimary),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (videoAsset != null)
                        IconButton(
                          tooltip: widget.showVideo
                              ? 'Hide Form Video'
                              : 'Watch Form Video',
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          onPressed: widget.onToggleVideo,
                          icon: Icon(
                            widget.showVideo
                                ? Icons.play_circle_filled_rounded
                                : Icons.play_circle_outline_rounded,
                            size: 20,
                            color: widget.showVideo
                                ? FitColors.lime
                                : FitColors.textSecondary,
                          ),
                        ),
                      IconButton(
                        tooltip: 'Rest Timer (${we.defaultRestSeconds}s)',
                        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => widget.store.startRestTimer(
                          we.defaultRestSeconds,
                          exerciseName: ex.name,
                        ),
                        icon: const Icon(
                          Icons.timer_outlined,
                          size: 19,
                          color: FitColors.lime,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Notes',
                        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        onPressed: () =>
                            setState(() => _showNotes = !_showNotes),
                        icon: Icon(
                          Icons.sticky_note_2_outlined,
                          size: 19,
                          color: widget.note.isNotEmpty
                              ? FitColors.amber
                              : FitColors.textSecondary,
                        ),
                      ),
                      IconButton(
                        tooltip: widget.isSkipped
                            ? 'Unskip Exercise'
                            : 'Skip Exercise',
                        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => widget.store.toggleSkipExercise(
                          sessionId: widget.session.id,
                          workoutExerciseId: we.id,
                        ),
                        icon: Icon(
                          widget.isSkipped
                              ? Icons.undo_rounded
                              : Icons.skip_next_rounded,
                          size: 20,
                          color: widget.isSkipped
                              ? FitColors.lime
                              : FitColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),

          if (!widget.isSkipped) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: (widget.completionPercent / 100).clamp(0.0, 1.0),
                minHeight: 4,
                backgroundColor: FitColors.surfaceHighlight,
                valueColor: AlwaysStoppedAnimation<Color>(
                  widget.completionPercent >= 100
                      ? FitColors.lime
                      : FitColors.emerald,
                ),
              ),
            ),
          ],

          if (widget.showVideo && videoAsset != null) ...[
            const SizedBox(height: 12),
            ExerciseVideoPlayer(
              assetPath: videoAsset,
              title: ex.name,
              maxHeight: 220,
            ),
          ],

          if (_showNotes) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              maxLines: 2,
              onChanged: (val) => widget.store.updateExerciseNote(
                sessionId: widget.session.id,
                workoutExerciseId: we.id,
                note: val,
              ),
              decoration: const InputDecoration(
                hintText: 'Add form cues, seat settings, or RPE notes...',
                labelText: 'Exercise Notes',
              ),
            ),
          ],

          if (!widget.isSkipped) ...[
            const SizedBox(height: 14),
            // Column Headers
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 34,
                    child: Text(
                      'SET',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: FitColors.textMuted,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Center(
                      child: Text(
                        'WEIGHT (KG)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: FitColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    flex: 3,
                    child: Center(
                      child: Text(
                        'REPS',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: FitColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 38,
                    child: Center(
                      child: Text(
                        'DONE',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: FitColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            ...widget.sets.map(
              (set) => _SetRow(
                key: ValueKey(set.id),
                set: set,
                store: widget.store,
                restSeconds: we.defaultRestSeconds,
                exerciseName: ex.name,
                autoRestOnCheck: widget.autoRestOnCheck,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => widget.store.addExtraSet(
                  sessionId: widget.session.id,
                  workoutExercise: we,
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Set'),
                style: TextButton.styleFrom(
                  foregroundColor: FitColors.lime,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SetRow extends StatelessWidget {
  const _SetRow({
    super.key,
    required this.set,
    required this.store,
    required this.restSeconds,
    required this.exerciseName,
    required this.autoRestOnCheck,
  });

  final WorkoutSet set;
  final FitcheckStore store;
  final int restSeconds;
  final String exerciseName;
  final bool autoRestOnCheck;

  @override
  Widget build(BuildContext context) {
    final weightDisplay = set.weightKg % 1 == 0
        ? set.weightKg.toInt().toString()
        : set.weightKg.toStringAsFixed(1);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: set.isCompleted
            ? FitColors.lime.withValues(alpha: 0.10)
            : FitColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: set.isCompleted
              ? FitColors.lime.withValues(alpha: 0.45)
              : FitColors.border,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    '${set.setNumber}',
                    style: tabularStyle(
                      TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: set.isCompleted
                            ? FitColors.lime
                            : FitColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                if (set.isExtraSet)
                  InkWell(
                    onTap: () => store.removeExtraSet(set.id),
                    child: const Padding(
                      padding: EdgeInsets.only(left: 2),
                      child: Icon(
                        Icons.remove_circle_outline,
                        size: 13,
                        color: FitColors.coral,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: _NumericStepperBox(
              valueLabel: '$weightDisplay kg',
              onDecrement: () => store.updateSet(
                setId: set.id,
                weightKg: (set.weightKg - 2.5).clamp(0, 999),
              ),
              onIncrement: () => store.updateSet(
                setId: set.id,
                weightKg: set.weightKg + 2.5,
              ),
              onTapValue: () => _editNumberDialog(
                context: context,
                title: 'Weight (KG)',
                initialValue: weightDisplay,
                allowDecimal: true,
                onSubmit: (val) {
                  final parsed = double.tryParse(val.replaceAll(',', '.'));
                  if (parsed != null) {
                    store.updateSet(setId: set.id, weightKg: parsed);
                  }
                },
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 3,
            child: _NumericStepperBox(
              valueLabel: '${set.repsCompleted}',
              onDecrement: () => store.updateSet(
                setId: set.id,
                repsCompleted: (set.repsCompleted - 1).clamp(0, 999),
              ),
              onIncrement: () => store.updateSet(
                setId: set.id,
                repsCompleted: set.repsCompleted + 1,
              ),
              onTapValue: () => _editNumberDialog(
                context: context,
                title: 'Completed Reps',
                initialValue: '${set.repsCompleted}',
                allowDecimal: false,
                onSubmit: (val) {
                  final parsed = int.tryParse(val);
                  if (parsed != null) {
                    store.updateSet(setId: set.id, repsCompleted: parsed);
                  }
                },
              ),
            ),
          ),
          SizedBox(
            width: 38,
            child: Center(
              child: Checkbox(
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                value: set.isCompleted,
                onChanged: (checked) {
                  store.updateSet(
                    setId: set.id,
                    isCompleted: checked ?? false,
                    autoStartRestSeconds:
                        autoRestOnCheck ? restSeconds : null,
                    exerciseName: exerciseName,
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editNumberDialog({
    required BuildContext context,
    required String title,
    required String initialValue,
    required bool allowDecimal,
    required ValueChanged<String> onSubmit,
  }) async {
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => _NumberInputDialog(
        title: title,
        initialValue: initialValue,
        allowDecimal: allowDecimal,
      ),
    );
    if (result != null) onSubmit(result);
  }
}

class _NumberInputDialog extends StatefulWidget {
  const _NumberInputDialog({
    required this.title,
    required this.initialValue,
    required this.allowDecimal,
  });

  final String title;
  final String initialValue;
  final bool allowDecimal;

  @override
  State<_NumberInputDialog> createState() => _NumberInputDialogState();
}

class _NumberInputDialogState extends State<_NumberInputDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue)
      ..selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.initialValue.length,
      );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final normalized = _controller.text.trim().replaceAll(',', '.');
    final valid = widget.allowDecimal
        ? double.tryParse(normalized) != null
        : int.tryParse(normalized) != null;
    if (!valid) {
      setState(() {
        _errorText = widget.allowDecimal
            ? 'Enter a valid number (e.g. 12.5)'
            : 'Enter a whole number';
      });
      return;
    }
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(normalized);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: FitColors.surface,
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType:
            TextInputType.numberWithOptions(decimal: widget.allowDecimal),
        textInputAction: TextInputAction.done,
        onChanged: (_) {
          if (_errorText != null) {
            setState(() => _errorText = null);
          }
        },
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(errorText: _errorText),
      ),
      actions: [
        TextButton(
          onPressed: () {
            FocusScope.of(context).unfocus();
            Navigator.of(context).pop();
          },
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _NumericStepperBox extends StatelessWidget {
  const _NumericStepperBox({
    required this.valueLabel,
    required this.onDecrement,
    required this.onIncrement,
    required this.onTapValue,
  });

  final String valueLabel;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final VoidCallback onTapValue;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: FitColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: FitColors.border),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: onDecrement,
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(10),
            ),
            child: const SizedBox(
              width: 24,
              height: 36,
              child: Icon(Icons.remove, size: 14, color: FitColors.textSecondary),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: onTapValue,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      valueLabel,
                      maxLines: 1,
                      style: tabularStyle(
                        const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: FitColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          InkWell(
            onTap: onIncrement,
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(10),
            ),
            child: const SizedBox(
              width: 24,
              height: 36,
              child: Icon(Icons.add, size: 14, color: FitColors.lime),
            ),
          ),
        ],
      ),
    );
  }
}

class _SundayRestView extends StatelessWidget {
  const _SundayRestView({
    required this.store,
    required this.day,
    required this.dateKey,
    required this.date,
  });

  final FitcheckStore store;
  final WorkoutDay day;
  final String dateKey;
  final DateTime date;

  static const _activities = [
    (
      id: 'walk',
      title: '20–30 min Low-Intensity Walk',
      subtitle: 'Boost blood flow and aid muscle recovery',
      icon: Icons.directions_walk_rounded,
    ),
    (
      id: 'mobility',
      title: '10–15 min Mobility & Stretching',
      subtitle: 'Hips, thoracic spine, and shoulder capsule work',
      icon: Icons.self_improvement_rounded,
    ),
    (
      id: 'hydration',
      title: '3L Hydration & Protein Target',
      subtitle: 'Support tissue repair and glycogen replenishment',
      icon: Icons.water_drop_outlined,
    ),
    (
      id: 'sleep',
      title: '7.5–9 Hours Quality Sleep',
      subtitle: 'Maximize recovery before Monday Upper A',
      icon: Icons.bedtime_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final completedIds = store.restChecklistForDate(dateKey);
    final horizontalPad = MediaQuery.of(context).size.width >= 600 ? 20.0 : 14.0;

    return ListView(
      padding: EdgeInsets.fromLTRB(horizontalPad, 16, horizontalPad, 36),
      children: [
        FitCard(
          highlighted: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: FitColors.emerald.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.spa_rounded,
                      color: FitColors.emerald,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${day.dayName} • ${DateFormat('MMM d, yyyy').format(date)}',
                          style: const TextStyle(
                            color: FitColors.emerald,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          day.workoutName,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Muscle growth and nervous system adaptation happen during recovery. Use today to recharge for Monday’s Upper A session.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  _MiniStat(
                    label: 'Weekly Completion',
                    value: '${store.weeklyCompletionPercentage.round()}%',
                  ),
                  _MiniStat(
                    label: 'Days Done',
                    value: '${store.completedDaysThisWeek} / 6',
                  ),
                  _MiniStat(
                    label: 'Streak',
                    value: '${store.currentWorkoutStreak} days',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Optional Light Activity Checklist',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          'Check off recovery habits as you go',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        ..._activities.map((item) {
          final checked = completedIds.contains(item.id);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: FitCard(
              highlighted: checked,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              onTap: () => store.toggleRestActivity(dateKey, item.id),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: checked
                          ? FitColors.limeTint
                          : FitColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      item.icon,
                      color: checked ? FitColors.lime : FitColors.textSecondary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.subtitle,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  Checkbox(
                    value: checked,
                    onChanged: (_) =>
                        store.toggleRestActivity(dateKey, item.id),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
