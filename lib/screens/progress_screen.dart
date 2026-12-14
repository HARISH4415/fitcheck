import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:fitcheck/core/theme/app_theme.dart';
import 'package:fitcheck/models/fitcheck_models.dart';
import 'package:fitcheck/state/fitcheck_store.dart';
import 'package:fitcheck/widgets/fit_widgets.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key, required this.store});

  final FitcheckStore store;

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  late String _selectedExerciseId;
  late DateTime _calendarMonth;

  @override
  void initState() {
    super.initState();
    _selectedExerciseId = widget.store.exercises.first.id;
    final now = DateTime.now();
    _calendarMonth = DateTime(now.year, now.month, 1);
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final isWide = MediaQuery.of(context).size.width >= 900;
    final weeklySeries = store.weeklyProgressSeries(weeksCount: 8);
    final exProgression = store.exerciseProgression(_selectedExerciseId);
    final weightLogs = List<BodyWeightLog>.from(store.bodyWeightLogs)
      ..sort((a, b) => a.loggedDate.compareTo(b.loggedDate));

    final avgConsistency = weeklySeries.isEmpty
        ? 0.0
        : (weeklySeries.fold<double>(
                  0,
                  (sum, p) => sum + (p.workoutsCompleted / 6.0),
                ) /
                weeklySeries.length) *
            100.0;

    final horizontalPad = MediaQuery.of(context).size.width >= 600 ? 20.0 : 16.0;

    return ListView(
      padding: EdgeInsets.fromLTRB(horizontalPad, 16, horizontalPad, 40),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Progress & Analytics',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Driven by your recorded sets, sessions & weigh-ins',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: () => _showLogWeightDialog(context, store),
              icon: const Icon(Icons.monitor_weight_outlined, size: 18),
              label: const Text('Log Weight'),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // KPI Summary Grid (intrinsic-height, never overflows)
        ResponsiveStatGrid(
          tiles: [
            StatTile(
              label: 'Workouts Done',
              value: '${store.totalWorkoutsCompleted}',
              subtitle: '${store.currentWorkoutStreak} day streak',
              icon: Icons.check_circle_outline_rounded,
              accent: FitColors.lime,
            ),
            StatTile(
              label: 'Total Volume',
              value: '${store.totalTrainingVolumeKg.round()} kg',
              subtitle: 'Across all completed sets',
              icon: Icons.fitness_center_rounded,
              accent: FitColors.emerald,
            ),
            StatTile(
              label: 'Weekly Consistency',
              value: '${avgConsistency.round()}%',
              subtitle: '8-week training average',
              icon: Icons.show_chart_rounded,
              accent: FitColors.sky,
            ),
            StatTile(
              label: 'Personal Records',
              value: '${store.personalRecords.length}',
              subtitle: 'Exercises with logged PRs',
              icon: Icons.military_tech_rounded,
              accent: FitColors.amber,
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Charts Row 1: Frequency & Volume
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _WorkoutFrequencyCard(series: weeklySeries)),
              const SizedBox(width: 14),
              Expanded(child: _WeeklyVolumeCard(series: weeklySeries)),
            ],
          )
        else ...[
          _WorkoutFrequencyCard(series: weeklySeries),
          const SizedBox(height: 14),
          _WeeklyVolumeCard(series: weeklySeries),
        ],
        const SizedBox(height: 14),

        // Strength Progression Card
        _StrengthProgressionCard(
          store: store,
          selectedExerciseId: _selectedExerciseId,
          points: exProgression,
          onSelectExercise: (id) => setState(() => _selectedExerciseId = id),
        ),
        const SizedBox(height: 14),

        // Body Weight Progression Card
        _BodyWeightCard(
          store: store,
          logs: weightLogs,
          onLogPressed: () => _showLogWeightDialog(context, store),
        ),
        const SizedBox(height: 14),

        // Monthly Activity Calendar
        _MonthlyActivityCalendar(
          store: store,
          month: _calendarMonth,
          onChangeMonth: (next) => setState(() => _calendarMonth = next),
        ),
        const SizedBox(height: 14),

        // Personal Records Table
        _PersonalRecordsCard(store: store),
        const SizedBox(height: 14),

        // Workout Completion History
        _WorkoutHistoryCard(store: store),
      ],
    );
  }

  Future<void> _showLogWeightDialog(
    BuildContext context,
    FitcheckStore store,
  ) async {
    final result = await showDialog<({double weight, DateTime date, String note})>(
      context: context,
      builder: (ctx) => _LogBodyWeightDialog(
        initialWeight: store.profile.currentWeightKg,
      ),
    );

    if (result != null) {
      await store.logBodyWeight(
        weightKg: result.weight,
        date: result.date,
        note: result.note,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Logged ${result.weight.toStringAsFixed(1)} kg for ${DateFormat('MMM d, yyyy').format(result.date)}',
            ),
          ),
        );
      }
    }
  }
}

class _WorkoutFrequencyCard extends StatelessWidget {
  const _WorkoutFrequencyCard({required this.series});

  final List<WeeklyProgressPoint> series;

  @override
  Widget build(BuildContext context) {
    final hasAny = series.any((p) => p.workoutsCompleted > 0);
    return FitCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Workout Frequency',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 2),
          Text(
            'Completed workouts per week (target: 6)',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 200,
            child: !hasAny
                ? const _ChartEmptyState(
                    message:
                        'Complete a workout session to see weekly frequency.',
                  )
                : BarChart(
                    BarChartData(
                      maxY: 6,
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: 2,
                        getDrawingHorizontalLine: (_) => const FlLine(
                          color: FitColors.border,
                          strokeWidth: 1,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: 2,
                            reservedSize: 28,
                            getTitlesWidget: (v, _) => Text(
                              '${v.toInt()}',
                              style: const TextStyle(
                                color: FitColors.textMuted,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (v, _) {
                              final idx = v.toInt();
                              if (idx < 0 || idx >= series.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  series[idx].label,
                                  style: const TextStyle(
                                    color: FitColors.textMuted,
                                    fontSize: 10.5,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: List.generate(series.length, (i) {
                        return BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: series[i].workoutsCompleted.toDouble(),
                              width: 18,
                              color: FitColors.lime,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6),
                              ),
                              backDrawRodData: BackgroundBarChartRodData(
                                show: true,
                                toY: 6,
                                color: FitColors.surfaceElevated,
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyVolumeCard extends StatelessWidget {
  const _WeeklyVolumeCard({required this.series});

  final List<WeeklyProgressPoint> series;

  @override
  Widget build(BuildContext context) {
    final maxVol = series.fold<double>(
      0,
      (m, p) => math.max(m, p.totalVolumeKg),
    );
    final hasAny = maxVol > 0;

    return FitCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Weekly Training Volume',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 2),
          Text(
            'Total kilograms lifted (weight × reps)',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 200,
            child: !hasAny
                ? const _ChartEmptyState(
                    message:
                        'Log sets with weight and reps to track weekly volume.',
                  )
                : BarChart(
                    BarChartData(
                      maxY: (maxVol * 1.2).clamp(100, double.infinity),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => const FlLine(
                          color: FitColors.border,
                          strokeWidth: 1,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 44,
                            getTitlesWidget: (v, _) => Text(
                              v >= 1000
                                  ? '${(v / 1000).toStringAsFixed(1)}k'
                                  : '${v.toInt()}',
                              style: const TextStyle(
                                color: FitColors.textMuted,
                                fontSize: 10.5,
                              ),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (v, _) {
                              final idx = v.toInt();
                              if (idx < 0 || idx >= series.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  series[idx].label,
                                  style: const TextStyle(
                                    color: FitColors.textMuted,
                                    fontSize: 10.5,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: List.generate(series.length, (i) {
                        return BarChartRodDataGroupHelper.singleBar(
                          x: i,
                          y: series[i].totalVolumeKg,
                          color: FitColors.emerald,
                        );
                      }),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class BarChartRodDataGroupHelper {
  static BarChartGroupData singleBar({
    required int x,
    required double y,
    required Color color,
  }) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          width: 18,
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
        ),
      ],
    );
  }
}

class _StrengthProgressionCard extends StatelessWidget {
  const _StrengthProgressionCard({
    required this.store,
    required this.selectedExerciseId,
    required this.points,
    required this.onSelectExercise,
  });

  final FitcheckStore store;
  final String selectedExerciseId;
  final List<ExerciseProgressPoint> points;
  final ValueChanged<String> onSelectExercise;

  @override
  Widget build(BuildContext context) {
    final maxW = points.fold<double>(0, (m, p) => math.max(m, p.maxWeightKg));
    final minW = points.isEmpty
        ? 0.0
        : points.fold<double>(
            points.first.maxWeightKg,
            (m, p) => math.min(m, p.maxWeightKg),
          );

    return FitCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Strength Progression',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Top weight (KG) per session for selected exercise',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: selectedExerciseId,
            dropdownColor: FitColors.surfaceElevated,
            isExpanded: true,
            items: store.exercises.map((ex) {
              return DropdownMenuItem<String>(
                value: ex.id,
                child: Text('${ex.name} (${ex.category})'),
              );
            }).toList(),
            onChanged: (v) {
              if (v != null) onSelectExercise(v);
            },
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 210,
            child: points.isEmpty
                ? const _ChartEmptyState(
                    message:
                        'No completed sets recorded for this exercise yet.',
                  )
                : LineChart(
                    LineChartData(
                      minX: points.length == 1 ? -0.5 : 0,
                      maxX: points.length == 1
                          ? 0.5
                          : (points.length - 1).toDouble(),
                      minY: math.max(0, minW - 5),
                      maxY: math.max(10, maxW + 5),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => const FlLine(
                          color: FitColors.border,
                          strokeWidth: 1,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 40,
                            getTitlesWidget: (v, _) => Text(
                              '${v.toInt()}',
                              style: const TextStyle(
                                color: FitColors.textMuted,
                                fontSize: 10.5,
                              ),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: 1,
                            getTitlesWidget: (v, _) {
                              if (v != v.roundToDouble()) {
                                return const SizedBox.shrink();
                              }
                              final idx = v.toInt();
                              if (idx < 0 || idx >= points.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  DateFormat('M/d').format(points[idx].date),
                                  style: const TextStyle(
                                    color: FitColors.textMuted,
                                    fontSize: 10.5,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: List.generate(
                            points.length,
                            (i) => FlSpot(i.toDouble(), points[i].maxWeightKg),
                          ),
                          isCurved: points.length > 2,
                          color: FitColors.lime,
                          barWidth: 3,
                          dotData: const FlDotData(show: true),
                          belowBarData: BarAreaData(
                            show: true,
                            color: FitColors.lime.withValues(alpha: 0.14),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _BodyWeightCard extends StatelessWidget {
  const _BodyWeightCard({
    required this.store,
    required this.logs,
    required this.onLogPressed,
  });

  final FitcheckStore store;
  final List<BodyWeightLog> logs;
  final VoidCallback onLogPressed;

  @override
  Widget build(BuildContext context) {
    final target = store.profile.targetWeightKg;
    double minW = logs.isEmpty
        ? 50
        : logs.fold<double>(logs.first.weightKg, (m, l) => math.min(m, l.weightKg));
    double maxW = logs.isEmpty
        ? 100
        : logs.fold<double>(logs.first.weightKg, (m, l) => math.max(m, l.weightKg));
    if (target != null && logs.isNotEmpty) {
      minW = math.min(minW, target);
      maxW = math.max(maxW, target);
    }

    return FitCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Body Weight Progression',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      target != null
                          ? 'Target weight: ${target.toStringAsFixed(1)} kg'
                          : 'Track your body weight trend over time',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: onLogPressed,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: logs.isEmpty
                ? const _ChartEmptyState(
                    message: 'Tap "+ Log Weight" to start tracking body weight.',
                  )
                : LineChart(
                    LineChartData(
                      minX: logs.length == 1 ? -0.5 : 0,
                      maxX: logs.length == 1
                          ? 0.5
                          : (logs.length - 1).toDouble(),
                      minY: math.max(20, minW - 3),
                      maxY: maxW + 3,
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => const FlLine(
                          color: FitColors.border,
                          strokeWidth: 1,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      extraLinesData: target != null
                          ? ExtraLinesData(
                              horizontalLines: [
                                HorizontalLine(
                                  y: target,
                                  color: FitColors.amber,
                                  strokeWidth: 1.5,
                                  dashArray: [6, 4],
                                ),
                              ],
                            )
                          : null,
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 40,
                            getTitlesWidget: (v, _) => Text(
                              v.toStringAsFixed(0),
                              style: const TextStyle(
                                color: FitColors.textMuted,
                                fontSize: 10.5,
                              ),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: 1,
                            getTitlesWidget: (v, _) {
                              if (v != v.roundToDouble()) {
                                return const SizedBox.shrink();
                              }
                              final idx = v.toInt();
                              if (idx < 0 || idx >= logs.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  DateFormat('M/d').format(logs[idx].parsedDate),
                                  style: const TextStyle(
                                    color: FitColors.textMuted,
                                    fontSize: 10.5,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: List.generate(
                            logs.length,
                            (i) => FlSpot(i.toDouble(), logs[i].weightKg),
                          ),
                          isCurved: logs.length > 2,
                          color: FitColors.sky,
                          barWidth: 3,
                          dotData: const FlDotData(show: true),
                          belowBarData: BarAreaData(
                            show: true,
                            color: FitColors.sky.withValues(alpha: 0.14),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          if (logs.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 8),
            ...logs.reversed.take(5).map((entry) {
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${entry.weightKg.toStringAsFixed(1)} kg',
                  style: tabularStyle(
                    const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                subtitle: Text(
                  entry.note.isEmpty
                      ? DateFormat('MMM d, yyyy').format(entry.parsedDate)
                      : '${DateFormat('MMM d, yyyy').format(entry.parsedDate)} • ${entry.note}',
                ),
                trailing: IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: FitColors.textMuted,
                  ),
                  onPressed: () => store.deleteBodyWeightLog(entry.id),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _MonthlyActivityCalendar extends StatelessWidget {
  const _MonthlyActivityCalendar({
    required this.store,
    required this.month,
    required this.onChangeMonth,
  });

  final FitcheckStore store;
  final DateTime month;
  final ValueChanged<DateTime> onChangeMonth;

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final leadingEmpty = month.weekday - 1; // Monday=1 -> 0 leading
    final sessionByDate = {
      for (final s in store.sessions) s.sessionDate: s,
    };

    return FitCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Monthly Activity Calendar',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      DateFormat('MMMM yyyy').format(month),
                      style: const TextStyle(
                        color: FitColors.lime,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => onChangeMonth(
                  DateTime(month.year, month.month - 1, 1),
                ),
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                onPressed: () => onChangeMonth(
                  DateTime(month.year, month.month + 1, 1),
                ),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Row(
            children: [
              _CalHeader('M'),
              _CalHeader('T'),
              _CalHeader('W'),
              _CalHeader('T'),
              _CalHeader('F'),
              _CalHeader('S'),
              _CalHeader('S'),
            ],
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: leadingEmpty + daysInMonth,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 1.15,
            ),
            itemBuilder: (context, index) {
              if (index < leadingEmpty) return const SizedBox.shrink();
              final dayNum = index - leadingEmpty + 1;
              final date = DateTime(month.year, month.month, dayNum);
              final key = FitcheckStore.formatDateKey(date);
              final sess = sessionByDate[key];
              final isToday = key == store.todayDateKey;
              final isDone = sess?.isCompleted ?? false;
              final isInProgress = sess != null && !isDone;
              final isSunday = date.weekday == DateTime.sunday;

              Color bg = FitColors.surfaceElevated;
              Color fg = FitColors.textSecondary;
              if (isDone) {
                bg = FitColors.lime;
                fg = const Color(0xFF0A0D02);
              } else if (isInProgress) {
                bg = FitColors.amber.withValues(alpha: 0.25);
                fg = FitColors.amber;
              } else if (isSunday) {
                bg = FitColors.emerald.withValues(alpha: 0.10);
                fg = FitColors.emerald;
              }

              return InkWell(
                onTap: sess == null
                    ? null
                    : () => _showSessionDetailModal(context, store, sess),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isToday ? FitColors.lime : FitColors.border,
                      width: isToday ? 1.5 : 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$dayNum',
                    style: tabularStyle(
                      TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          const Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _LegendDot(color: FitColors.lime, label: 'Completed'),
              _LegendDot(color: FitColors.amber, label: 'In Progress'),
              _LegendDot(color: FitColors.emerald, label: 'Rest Day'),
            ],
          ),
        ],
      ),
    );
  }
}

class _CalHeader extends StatelessWidget {
  const _CalHeader(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: FitColors.textMuted,
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: FitColors.textSecondary),
        ),
      ],
    );
  }
}

class _PersonalRecordsCard extends StatelessWidget {
  const _PersonalRecordsCard({required this.store});

  final FitcheckStore store;

  @override
  Widget build(BuildContext context) {
    final records = store.personalRecords.values.toList()
      ..sort((a, b) => b.maxWeightKg.compareTo(a.maxWeightKg));

    return FitCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Personal Records (PR)',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'Automatically updated when you complete sets',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          if (records.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Complete sets with weights in the Workout tab to unlock PRs.',
                style: TextStyle(color: FitColors.textMuted),
              ),
            )
          else
            ...records.map((pr) {
              final ex = store.exerciseById(pr.exerciseId);
              if (ex == null) return const SizedBox.shrink();
              final wLabel = pr.maxWeightKg % 1 == 0
                  ? pr.maxWeightKg.toInt().toString()
                  : pr.maxWeightKg.toStringAsFixed(1);
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: FitColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: FitColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ex.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${ex.category} • ${DateFormat('MMM d').format(pr.achievedAt)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: FitColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$wLabel kg × ${pr.bestReps}',
                          style: tabularStyle(
                            const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: FitColors.lime,
                            ),
                          ),
                        ),
                        Text(
                          'Best vol ${pr.bestVolumeKg.round()} kg',
                          style: const TextStyle(
                            fontSize: 11,
                            color: FitColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _WorkoutHistoryCard extends StatelessWidget {
  const _WorkoutHistoryCard({required this.store});

  final FitcheckStore store;

  @override
  Widget build(BuildContext context) {
    final history = store.sortedSessionHistory;

    return FitCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Workout Completion History',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (history.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Your saved and completed sessions will appear here.',
                style: TextStyle(color: FitColors.textMuted),
              ),
            )
          else
            ...history.map((sess) {
              final day = store.workoutDayById(sess.workoutDayId);
              final setsDone = store.sessionCompletedSetsCount(sess.id);
              final vol = store.sessionVolumeKg(sess.id);

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: () => _showSessionDetailModal(context, store, sess),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: FitColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: FitColors.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          sess.isCompleted
                              ? Icons.check_circle
                              : Icons.timelapse_rounded,
                          color: sess.isCompleted
                              ? FitColors.lime
                              : FitColors.amber,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                day != null
                                    ? '${day.dayName} – ${day.workoutName}'
                                    : 'Workout Session',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${DateFormat('MMM d, yyyy').format(sess.parsedLocalDate)} • $setsDone sets • ${vol.round()} kg',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: FitColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: FitColors.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _ChartEmptyState extends StatelessWidget {
  const _ChartEmptyState({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: FitColors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: FitColors.border),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: FitColors.textMuted, fontSize: 13),
      ),
    );
  }
}

void _showSessionDetailModal(
  BuildContext context,
  FitcheckStore store,
  WorkoutSession session,
) {
  final day = store.workoutDayById(session.workoutDayId);
  final sets = store.setsForSession(session.id);
  final vol = store.sessionVolumeKg(session.id);

  showModalBottomSheet<void>(
    context: context,
    backgroundColor: FitColors.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (ctx, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            day != null ? '${day.dayName} – ${day.workoutName}' : 'Session',
            style: Theme.of(ctx).textTheme.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            '${DateFormat('EEEE, MMM d, yyyy').format(session.parsedLocalDate)} • Volume: ${vol.round()} kg',
            style: Theme.of(ctx).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          if (day != null)
            ...store.exercisesForDay(day.id).map((we) {
              final ex = store.exerciseById(we.exerciseId);
              final exSets = sets
                  .where((s) => s.workoutExerciseId == we.id)
                  .toList();
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FitCard(
                  backgroundColor: FitColors.surfaceElevated,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ex?.name ?? 'Exercise',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      ...exSets.map((s) {
                        final w = s.weightKg % 1 == 0
                            ? s.weightKg.toInt().toString()
                            : s.weightKg.toStringAsFixed(1);
                        return Text(
                          'Set ${s.setNumber} – $w kg × ${s.repsCompleted} reps ${s.isCompleted ? '✓' : '(pending)'}',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: s.isCompleted
                                ? FitColors.textPrimary
                                : FitColors.textMuted,
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    ),
  );
}

class _LogBodyWeightDialog extends StatefulWidget {
  const _LogBodyWeightDialog({this.initialWeight});

  final double? initialWeight;

  @override
  State<_LogBodyWeightDialog> createState() => _LogBodyWeightDialogState();
}

class _LogBodyWeightDialogState extends State<_LogBodyWeightDialog> {
  late final TextEditingController _weightCtrl;
  late final TextEditingController _noteCtrl;
  DateTime _pickedDate = DateTime.now();
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _weightCtrl = TextEditingController(
      text: widget.initialWeight != null
          ? widget.initialWeight!.toStringAsFixed(
              widget.initialWeight! % 1 == 0 ? 0 : 1,
            )
          : '',
    );
    _noteCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final normalized = _weightCtrl.text.trim().replaceAll(',', '.');
    final val = double.tryParse(normalized);
    if (val == null || val <= 0 || val > 500) {
      setState(() {
        _errorText = 'Enter a valid weight in KG (e.g. 74.5)';
      });
      return;
    }
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop((
      weight: val,
      date: _pickedDate,
      note: _noteCtrl.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: FitColors.surface,
      title: const Text('Log Body Weight'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _weightCtrl,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              onChanged: (_) {
                if (_errorText != null) {
                  setState(() => _errorText = null);
                }
              },
              decoration: InputDecoration(
                labelText: 'Weight (KG)',
                hintText: 'e.g. 74.5',
                errorText: _errorText,
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: () async {
                FocusScope.of(context).unfocus();
                final d = await showDatePicker(
                  context: context,
                  initialDate: _pickedDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now().add(const Duration(days: 1)),
                );
                if (d != null && mounted) {
                  setState(() => _pickedDate = d);
                }
              },
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'Date'),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(DateFormat('MMM d, yyyy').format(_pickedDate)),
                    const Icon(Icons.calendar_today, size: 16),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                hintText: 'Morning fasted weigh-in',
              ),
            ),
          ],
        ),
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
