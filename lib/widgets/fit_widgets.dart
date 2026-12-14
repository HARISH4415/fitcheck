import 'package:flutter/material.dart';
import 'package:fitcheck/core/theme/app_theme.dart';
import 'package:fitcheck/state/fitcheck_store.dart';

class FitCard extends StatelessWidget {
  const FitCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.highlighted = false,
    this.onTap,
    this.backgroundColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool highlighted;
  final VoidCallback? onTap;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final borderColor = highlighted
        ? FitColors.lime.withValues(alpha: 0.65)
        : FitColors.border;

    final box = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: backgroundColor ?? FitColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: borderColor,
          width: highlighted ? 1.5 : 1,
        ),
        boxShadow: highlighted
            ? [
                BoxShadow(
                  color: FitColors.lime.withValues(alpha: 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Padding(padding: padding, child: child),
    );

    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: box,
      ),
    );
  }
}

class CategoryPill extends StatelessWidget {
  const CategoryPill({super.key, required this.category});

  final String category;

  Color _colorForCategory(String cat) {
    switch (cat) {
      case 'Chest':
        return FitColors.lime;
      case 'Back':
        return FitColors.sky;
      case 'Shoulders':
        return FitColors.amber;
      case 'Biceps':
      case 'Triceps':
      case 'Forearms':
        return FitColors.emerald;
      case 'Quadriceps':
      case 'Hamstrings':
      case 'Glutes':
      case 'Calves':
        return const Color(0xFFB388FF);
      case 'Core / Abs':
        return FitColors.coral;
      default:
        return FitColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _colorForCategory(category);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Text(
        category,
        style: TextStyle(
          color: c,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.subtitle,
    this.accent = FitColors.lime,
  });

  final String label;
  final String value;
  final IconData icon;
  final String? subtitle;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return FitCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: tabularStyle(
                Theme.of(context).textTheme.headlineMedium!.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: FitColors.textMuted,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Intrinsic-height responsive grid for KPI tiles (never overflows on small screens or large fonts).
class ResponsiveStatGrid extends StatelessWidget {
  const ResponsiveStatGrid({
    super.key,
    required this.tiles,
    this.spacing = 12,
  });

  final List<Widget> tiles;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final int columns;
        if (constraints.maxWidth >= 860) {
          columns = 4;
        } else if (constraints.maxWidth >= 300) {
          columns = 2;
        } else {
          columns = 1;
        }

        final rows = <Widget>[];
        for (int i = 0; i < tiles.length; i += columns) {
          final end = (i + columns).clamp(0, tiles.length);
          final slice = tiles.sublist(i, end);

          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int j = 0; j < columns; j++) ...[
                    if (j > 0) SizedBox(width: spacing),
                    Expanded(
                      child: j < slice.length
                          ? slice[j]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
          if (end < tiles.length) {
            rows.add(SizedBox(height: spacing));
          }
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: rows,
        );
      },
    );
  }
}

class CircularPercentRing extends StatelessWidget {
  const CircularPercentRing({
    super.key,
    required this.percent,
    this.size = 68,
    this.strokeWidth = 6,
    this.accent = FitColors.lime,
  });

  final double percent; // 0..100
  final double size;
  final double strokeWidth;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final normalized = (percent / 100).clamp(0.0, 1.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: normalized),
            duration: const Duration(milliseconds: 350),
            builder: (context, value, _) {
              return SizedBox(
                width: size,
                height: size,
                child: CircularProgressIndicator(
                  value: value,
                  strokeWidth: strokeWidth,
                  backgroundColor: FitColors.surfaceHighlight,
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                  strokeCap: StrokeCap.round,
                ),
              );
            },
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Text(
                '${percent.round()}%',
                style: tabularStyle(
                  TextStyle(
                    fontSize: size * 0.22,
                    fontWeight: FontWeight.w800,
                    color: FitColors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Persistent rest timer banner displayed whenever a rest countdown is active.
class RestTimerBanner extends StatelessWidget {
  const RestTimerBanner({super.key, required this.store});

  final FitcheckStore store;

  String _formatSeconds(int total) {
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store.restTickNotifier,
      builder: (context, _) {
        if (!store.hasActiveRestTimer) return const SizedBox.shrink();

        final progress = store.restTotalSeconds > 0
            ? (store.restRemainingSeconds / store.restTotalSeconds)
                .clamp(0.0, 1.0)
            : 0.0;

        return Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: FitColors.surfaceElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: FitColors.lime.withValues(alpha: 0.55)),
            boxShadow: [
              BoxShadow(
                color: FitColors.lime.withValues(alpha: 0.12),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    color: FitColors.lime,
                    size: 19,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          store.restExerciseName ?? 'Rest Timer',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: FitColors.textPrimary,
                          ),
                        ),
                        Text(
                          store.isRestRunning
                              ? 'Resting between sets'
                              : 'Paused',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: FitColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatSeconds(store.restRemainingSeconds),
                    style: tabularStyle(
                      const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: FitColors.lime,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 4,
                        backgroundColor: FitColors.surfaceHighlight,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          FitColors.lime,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _TimerPillButton(
                    label: '-15s',
                    color: FitColors.textSecondary,
                    onTap: () => store.adjustRestTimer(-15),
                  ),
                  const SizedBox(width: 4),
                  _TimerPillButton(
                    label: '+15s',
                    color: FitColors.lime,
                    onTap: () => store.adjustRestTimer(15),
                  ),
                  const SizedBox(width: 4),
                  InkWell(
                    onTap: store.togglePauseRestTimer,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        store.isRestRunning
                            ? Icons.pause_circle_filled
                            : Icons.play_circle_filled,
                        size: 22,
                        color: FitColors.textPrimary,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: store.stopRestTimer,
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(
                        Icons.close,
                        size: 18,
                        color: FitColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TimerPillButton extends StatelessWidget {
  const _TimerPillButton({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: FitColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: FitColors.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ),
    );
  }
}
