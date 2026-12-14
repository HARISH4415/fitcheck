import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:fitcheck/core/theme/app_theme.dart';
import 'package:fitcheck/models/fitcheck_models.dart';
import 'package:fitcheck/state/fitcheck_store.dart';
import 'package:fitcheck/widgets/fit_widgets.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.store});

  final FitcheckStore store;

  @override
  Widget build(BuildContext context) {
    final now = store.nowLocal;
    final todayDay = store.todayWorkoutDay;
    final todaySession = store.todaySession;
    final todayPct = store.todayCompletionPercentage;
    final weeklyPct = store.weeklyCompletionPercentage;
    final streak = store.currentWorkoutStreak;
    final totalCompleted = store.totalWorkoutsCompleted;

    final dateLabel = DateFormat('EEEE, MMM d, yyyy').format(now);
    final horizontalPad = MediaQuery.of(context).size.width >= 600 ? 20.0 : 16.0;

    return ListView(
      padding: EdgeInsets.fromLTRB(horizontalPad, 16, horizontalPad, 32),
      children: [
        // Welcome Header & Profile Pill
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dateLabel.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: FitColors.lime,
                          letterSpacing: 1.1,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Welcome back, ${store.profile.displayName}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${store.profile.fitnessGoal} • ${store.profile.experienceLevel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            InkWell(
              onTap: () => store.setNavIndex(4),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: FitColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: FitColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: FitColors.lime,
                      child: Text(
                        store.profile.initials,
                        style: const TextStyle(
                          color: Color(0xFF0A0D02),
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: FitColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Today's Workout Hero Card
        _TodayHeroCard(
          todayDay: todayDay,
          todaySession: todaySession,
          exerciseCount: store.todayExerciseCount,
          scheduledSets: store.todayScheduledSets,
          completionPercent: todayPct,
          onQuickStart: () => store.openWorkoutDay(todayDay.dayOfWeek),
        ),
        const SizedBox(height: 16),

        // KPI Grid (intrinsic-height, never overflows)
        ResponsiveStatGrid(
          tiles: [
            StatTile(
              label: 'Daily Progress',
              value: '${todayPct.round()}%',
              subtitle: todayDay.isRestDay
                  ? 'Recovery Day'
                  : '${store.todayExerciseCount} exercises • ${store.todayScheduledSets} sets',
              icon: Icons.bolt_rounded,
              accent: FitColors.lime,
            ),
            StatTile(
              label: 'Weekly Completion',
              value: '${weeklyPct.round()}%',
              subtitle: '${store.completedDaysThisWeek} of 6 days done',
              icon: Icons.calendar_view_week_rounded,
              accent: FitColors.emerald,
            ),
            StatTile(
              label: 'Workout Streak',
              value: '$streak ${streak == 1 ? 'day' : 'days'}',
              subtitle: 'Rest day preserves streak',
              icon: Icons.local_fire_department_rounded,
              accent: FitColors.amber,
            ),
            StatTile(
              label: 'Total Workouts',
              value: '$totalCompleted',
              subtitle:
                  '${store.totalTrainingVolumeKg.round()} kg total volume',
              icon: Icons.emoji_events_rounded,
              accent: FitColors.sky,
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Weekly Schedule Header
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Weekly Training Split',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Monday to Sunday • Tap any day to track sets',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: FitColors.limeTint,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${store.completedDaysThisWeek}/6 Done',
                style: const TextStyle(
                  color: FitColors.lime,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Monday - Sunday Schedule List
        ...store.workoutDays.map((day) {
          final isToday = day.dayOfWeek == store.todayWeekday;
          final dateKey = store.dateKeyForCurrentWeekDay(day.dayOfWeek);
          final session = store.sessionForDayAndDate(day.id, dateKey);
          final pct = day.isRestDay
              ? 100.0
              : store.sessionCompletionRatio(session, day) * 100.0;
          final exCount =
              day.isRestDay ? 0 : store.exercisesForDay(day.id).length;
          final setCount = store.scheduledSetsForDay(day);

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _WeeklyDayTile(
              day: day,
              dateLabel: DateFormat('MMM d')
                  .format(store.dateForCurrentWeekDay(day.dayOfWeek)),
              isToday: isToday,
              session: session,
              completionPercent: pct,
              exerciseCount: exCount,
              setCount: setCount,
              onTap: () => store.openWorkoutDay(day.dayOfWeek),
            ),
          );
        }),
      ],
    );
  }
}

class _TodayHeroCard extends StatelessWidget {
  const _TodayHeroCard({
    required this.todayDay,
    required this.todaySession,
    required this.exerciseCount,
    required this.scheduledSets,
    required this.completionPercent,
    required this.onQuickStart,
  });

  final WorkoutDay todayDay;
  final WorkoutSession? todaySession;
  final int exerciseCount;
  final int scheduledSets;
  final double completionPercent;
  final VoidCallback onQuickStart;

  @override
  Widget build(BuildContext context) {
    final String ctaLabel;
    if (todayDay.isRestDay) {
      ctaLabel = 'Open Recovery Guide';
    } else if (todaySession != null && todaySession!.isCompleted) {
      ctaLabel = 'Review Completed Workout';
    } else if (todaySession != null && completionPercent > 0) {
      ctaLabel = 'Resume Workout';
    } else {
      ctaLabel = 'Quick Start Workout';
    }

    final isNarrow = MediaQuery.of(context).size.width < 360;

    return Container(
      padding: EdgeInsets.all(isNarrow ? 16 : 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            FitColors.surfaceElevated,
            FitColors.surface,
            FitColors.lime.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: FitColors.lime.withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: FitColors.lime,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        "TODAY • ${todayDay.dayName.toUpperCase()}",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF0A0D02),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      todayDay.workoutName,
                      style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                            fontSize: isNarrow ? 23 : 27,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      todayDay.description,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              CircularPercentRing(
                percent: completionPercent,
                size: isNarrow ? 64 : 76,
                strokeWidth: isNarrow ? 6 : 7,
                accent: todayDay.isRestDay ? FitColors.emerald : FitColors.lime,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              if (!todayDay.isRestDay) ...[
                _InfoBadge(
                  icon: Icons.fitness_center,
                  text: '$exerciseCount Exercises',
                ),
                _InfoBadge(
                  icon: Icons.layers_outlined,
                  text: '$scheduledSets Target Sets',
                ),
              ] else
                const _InfoBadge(
                  icon: Icons.spa_outlined,
                  text: 'Active Recovery & Mobility',
                ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onQuickStart,
              icon: Icon(
                todayDay.isRestDay
                    ? Icons.self_improvement_rounded
                    : Icons.play_arrow_rounded,
              ),
              label: Text(ctaLabel),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: FitColors.surfaceHighlight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: FitColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: FitColors.lime),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: FitColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyDayTile extends StatelessWidget {
  const _WeeklyDayTile({
    required this.day,
    required this.dateLabel,
    required this.isToday,
    required this.session,
    required this.completionPercent,
    required this.exerciseCount,
    required this.setCount,
    required this.onTap,
  });

  final WorkoutDay day;
  final String dateLabel;
  final bool isToday;
  final WorkoutSession? session;
  final double completionPercent;
  final int exerciseCount;
  final int setCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDone = session?.isCompleted ?? false;
    final Color statusColor;
    final String statusText;

    if (day.isRestDay) {
      statusColor = FitColors.emerald;
      statusText = 'Rest Day';
    } else if (isDone) {
      statusColor = FitColors.lime;
      statusText = 'Completed ✓';
    } else if (session != null && completionPercent > 0) {
      statusColor = FitColors.amber;
      statusText = '${completionPercent.round()}%';
    } else {
      statusColor = FitColors.textMuted;
      statusText = 'Scheduled';
    }

    return FitCard(
      highlighted: isToday,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: isToday
                  ? FitColors.lime
                  : (isDone
                      ? FitColors.lime.withValues(alpha: 0.16)
                      : FitColors.surfaceElevated),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: isToday ? FitColors.lime : FitColors.border,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  day.shortDay,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: isToday
                        ? const Color(0xFF0A0D02)
                        : FitColors.textPrimary,
                  ),
                ),
                Text(
                  dateLabel,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: isToday
                        ? const Color(0xFF1A2204)
                        : FitColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${day.dayName} – ${day.workoutName}',
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontSize: 15,
                            ),
                      ),
                    ),
                    if (isToday) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: FitColors.limeTint,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'TODAY',
                          style: TextStyle(
                            color: FitColors.lime,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  day.isRestDay
                      ? 'Recovery, mobility & light walking'
                      : '$exerciseCount exercises • $setCount target sets',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 12,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 12,
                color: FitColors.textMuted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
