import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:fitcheck/core/theme/app_theme.dart';
import 'package:fitcheck/data/seed_data.dart';
import 'package:fitcheck/models/fitcheck_models.dart';
import 'package:fitcheck/state/fitcheck_store.dart';
import 'package:fitcheck/widgets/exercise_video_player.dart';
import 'package:fitcheck/widgets/fit_widgets.dart';

class ExerciseLibraryScreen extends StatefulWidget {
  const ExerciseLibraryScreen({super.key, required this.store});

  final FitcheckStore store;

  @override
  State<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends State<ExerciseLibraryScreen> {
  String _searchQuery = '';
  String _selectedCategory = 'All';

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final query = _searchQuery.trim().toLowerCase();

    final filtered = store.exercises.where((ex) {
      final matchesCat =
          _selectedCategory == 'All' || ex.category == _selectedCategory;
      final matchesSearch = query.isEmpty ||
          ex.name.toLowerCase().contains(query) ||
          ex.category.toLowerCase().contains(query) ||
          ex.equipment.toLowerCase().contains(query);
      return matchesCat && matchesSearch;
    }).toList();

    // Group by category in canonical order
    final grouped = <String, List<Exercise>>{};
    for (final cat in exerciseCategories) {
      final items = filtered.where((e) => e.category == cat).toList();
      if (items.isNotEmpty) {
        grouped[cat] = items;
      }
    }

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            MediaQuery.of(context).size.width >= 600 ? 20 : 16,
            16,
            MediaQuery.of(context).size.width >= 600 ? 20 : 16,
            8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Exercise Library',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: FitColors.limeTint,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${filtered.length} exercises',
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
              TextField(
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: 'Search exercises, muscle groups, or equipment...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          onPressed: () => setState(() => _searchQuery = ''),
                          icon: const Icon(Icons.close, size: 18),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: ['All', ...exerciseCategories].map((cat) {
                    final selected = _selectedCategory == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(cat),
                        selected: selected,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = cat),
                        selectedColor: FitColors.lime,
                        backgroundColor: FitColors.surfaceElevated,
                        side: BorderSide(
                          color: selected ? FitColors.lime : FitColors.border,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? const Color(0xFF0A0D02)
                              : FitColors.textPrimary,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: grouped.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.search_off_rounded,
                        size: 42,
                        color: FitColors.textMuted,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No exercises match "$_searchQuery"',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
                  children: grouped.entries.map((entry) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              CategoryPill(category: entry.key),
                              const SizedBox(width: 8),
                              Text(
                                '${entry.value.length}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: FitColors.textMuted,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ...entry.value.map((ex) {
                          final assignedDays = store.workoutDaysForExercise(ex.id);
                          final pr = store.personalRecords[ex.id];
                          final hasVideo = videoAssetForExercise(ex) != null;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: FitCard(
                              padding: const EdgeInsets.all(14),
                              onTap: () =>
                                  _showExerciseDetail(context, store, ex),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                ex.name,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleMedium,
                                              ),
                                            ),
                                            if (hasVideo) ...[
                                              const SizedBox(width: 6),
                                              const Icon(
                                                Icons.play_circle_outline_rounded,
                                                size: 16,
                                                color: FitColors.lime,
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          ex.equipment,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(fontSize: 12.5),
                                        ),
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: assignedDays.map((d) {
                                            return Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: FitColors.surfaceElevated,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: FitColors.border,
                                                ),
                                              ),
                                              child: Text(
                                                '${d.shortDay} • ${d.workoutName}',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: FitColors.textSecondary,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      if (pr != null && pr.maxWeightKg > 0)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: FitColors.amber
                                                .withValues(alpha: 0.14),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            'PR ${pr.maxWeightKg.toStringAsFixed(pr.maxWeightKg % 1 == 0 ? 0 : 1)} kg',
                                            style: tabularStyle(
                                              const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                                color: FitColors.amber,
                                              ),
                                            ),
                                          ),
                                        ),
                                      const SizedBox(height: 6),
                                      const Icon(
                                        Icons.chevron_right,
                                        color: FitColors.textMuted,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }

  void _showExerciseDetail(
    BuildContext context,
    FitcheckStore store,
    Exercise ex,
  ) {
    final assignedDays = store.workoutDaysForExercise(ex.id);
    final pr = store.personalRecords[ex.id];
    final history = store.exerciseProgression(ex.id);
    final videoAsset = videoAssetForExercise(ex);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: FitColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CategoryPill(category: ex.category),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                ex.name,
                style: Theme.of(ctx).textTheme.headlineMedium,
              ),
              const SizedBox(height: 4),
              Text(
                ex.equipment,
                style: const TextStyle(
                  color: FitColors.lime,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (videoAsset != null) ...[
                const SizedBox(height: 14),
                ExerciseVideoPlayer(
                  assetPath: videoAsset,
                  title: ex.name,
                  maxHeight: 240,
                ),
              ],
              const SizedBox(height: 14),
              Text(
                'Execution Cues',
                style: Theme.of(ctx).textTheme.labelLarge,
              ),
              const SizedBox(height: 4),
              Text(
                ex.instructions,
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              Text(
                'Scheduled Days',
                style: Theme.of(ctx).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: assignedDays.map((d) {
                  return ActionChip(
                    backgroundColor: FitColors.surfaceElevated,
                    side: const BorderSide(color: FitColors.border),
                    label: Text('${d.dayName} – ${d.workoutName}'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      store.openWorkoutDay(d.dayOfWeek);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Text(
                'Personal Record & History',
                style: Theme.of(ctx).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              if (pr == null)
                Text(
                  'No completed sets recorded yet for this exercise.',
                  style: Theme.of(ctx).textTheme.bodyMedium,
                )
              else ...[
                FitCard(
                  backgroundColor: FitColors.surfaceElevated,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: _PrStat(
                          label: 'Max Weight',
                          value:
                              '${pr.maxWeightKg.toStringAsFixed(pr.maxWeightKg % 1 == 0 ? 0 : 1)} kg',
                        ),
                      ),
                      Expanded(
                        child: _PrStat(
                          label: 'Reps at Max',
                          value: '${pr.bestReps}',
                        ),
                      ),
                      Expanded(
                        child: _PrStat(
                          label: 'Best Set Vol',
                          value: '${pr.bestVolumeKg.round()} kg',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                ...history.reversed.take(5).map((pt) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Text(
                          DateFormat('MMM d, yyyy').format(pt.date),
                          style: Theme.of(ctx).textTheme.bodyMedium,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${pt.maxWeightKg.toStringAsFixed(pt.maxWeightKg % 1 == 0 ? 0 : 1)} kg × ${pt.bestReps} reps (${pt.volumeKg.round()} kg vol)',
                            textAlign: TextAlign.end,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tabularStyle(
                              const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: FitColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PrStat extends StatelessWidget {
  const _PrStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: tabularStyle(
            const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: FitColors.lime,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: FitColors.textSecondary),
        ),
      ],
    );
  }
}
