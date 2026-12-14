import 'package:flutter/material.dart';
import 'package:fitcheck/core/theme/app_theme.dart';
import 'package:fitcheck/screens/dashboard_screen.dart';
import 'package:fitcheck/screens/exercise_library_screen.dart';
import 'package:fitcheck/screens/profile_screen.dart';
import 'package:fitcheck/screens/progress_screen.dart';
import 'package:fitcheck/screens/workout_screen.dart';
import 'package:fitcheck/state/fitcheck_store.dart';
import 'package:fitcheck/widgets/fit_widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FitcheckApp());
}

class FitcheckApp extends StatefulWidget {
  const FitcheckApp({super.key, this.store});

  final FitcheckStore? store;

  @override
  State<FitcheckApp> createState() => _FitcheckAppState();
}

class _FitcheckAppState extends State<FitcheckApp> {
  late final FitcheckStore _store;
  late final bool _ownsStore;

  @override
  void initState() {
    super.initState();
    _ownsStore = widget.store == null;
    _store = widget.store ?? FitcheckStore();
    if (_ownsStore) {
      _store.initialize();
    }
  }

  @override
  void dispose() {
    if (_ownsStore) {
      _store.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FITCHECK',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          if (_store.isLoading) {
            return const _SplashLoadingView();
          }
          return _ResponsiveShell(store: _store);
        },
      ),
    );
  }
}

class _SplashLoadingView extends StatelessWidget {
  const _SplashLoadingView();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bolt_rounded, color: FitColors.lime, size: 46),
            SizedBox(height: 12),
            Text(
              'FITCHECK',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 2.2,
                color: FitColors.textPrimary,
              ),
            ),
            SizedBox(height: 16),
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: FitColors.lime,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavDestination {
  const _NavDestination({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

const _destinations = [
  _NavDestination(
    label: 'Home',
    icon: Icons.home_outlined,
    activeIcon: Icons.home_rounded,
  ),
  _NavDestination(
    label: 'Workout',
    icon: Icons.fitness_center_outlined,
    activeIcon: Icons.fitness_center_rounded,
  ),
  _NavDestination(
    label: 'Exercises',
    icon: Icons.menu_book_outlined,
    activeIcon: Icons.menu_book_rounded,
  ),
  _NavDestination(
    label: 'Progress',
    icon: Icons.insights_outlined,
    activeIcon: Icons.insights_rounded,
  ),
  _NavDestination(
    label: 'Profile',
    icon: Icons.person_outline_rounded,
    activeIcon: Icons.person_rounded,
  ),
];

class _ResponsiveShell extends StatelessWidget {
  const _ResponsiveShell({required this.store});

  final FitcheckStore store;

  Widget _buildActiveScreen() {
    switch (store.navIndex) {
      case 0:
        return DashboardScreen(store: store);
      case 1:
        return WorkoutScreen(store: store);
      case 2:
        return ExerciseLibraryScreen(store: store);
      case 3:
        return ProgressScreen(store: store);
      case 4:
        return ProfileScreen(store: store);
      default:
        return DashboardScreen(store: store);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 840;

    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            _DesktopSidebar(store: store),
            Expanded(
              child: Column(
                children: [
                  RestTimerBanner(store: store),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1120),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: KeyedSubtree(
                            key: ValueKey(store.navIndex),
                            child: _buildActiveScreen(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bolt_rounded, color: FitColors.lime, size: 24),
            SizedBox(width: 6),
            Text(
              'FITCHECK',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.4,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: InkWell(
              onTap: () => store.setNavIndex(4),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: FitColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: FitColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: store.isAuthenticated
                            ? FitColors.lime
                            : FitColors.emerald,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      store.isAuthenticated ? 'Cloud' : 'Local',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: FitColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          RestTimerBanner(store: store),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: KeyedSubtree(
                key: ValueKey(store.navIndex),
                child: _buildActiveScreen(),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: FitColors.surface,
          border: Border(top: BorderSide(color: FitColors.border)),
        ),
        child: NavigationBarTheme(
          data: const NavigationBarThemeData(
            labelTextStyle: WidgetStatePropertyAll(
              TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
          ),
          child: NavigationBar(
            selectedIndex: store.navIndex,
            onDestinationSelected: store.setNavIndex,
            backgroundColor: FitColors.surface,
            indicatorColor: FitColors.limeTint,
            height: 70,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: _destinations.map((d) {
              return NavigationDestination(
                icon: Icon(d.icon, color: FitColors.textSecondary),
                selectedIcon: Icon(d.activeIcon, color: FitColors.lime),
                label: d.label,
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({required this.store});

  final FitcheckStore store;

  @override
  Widget build(BuildContext context) {
    final todayDay = store.todayWorkoutDay;

    return Container(
      width: 248,
      decoration: const BoxDecoration(
        color: FitColors.surface,
        border: Border(right: BorderSide(color: FitColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(22, 24, 20, 18),
            child: Row(
              children: [
                Icon(Icons.bolt_rounded, color: FitColors.lime, size: 28),
                SizedBox(width: 8),
                Text(
                  'FITCHECK',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.8,
                    color: FitColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: FitColors.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: FitColors.border),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: FitColors.lime,
                    child: Text(
                      store.profile.initials,
                      style: const TextStyle(
                        color: Color(0xFF0A0D02),
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          store.profile.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        Text(
                          store.isAuthenticated ? 'Cloud Synced' : 'Local Mode',
                          style: TextStyle(
                            fontSize: 11,
                            color: store.isAuthenticated
                                ? FitColors.lime
                                : FitColors.emerald,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: _destinations.length,
              itemBuilder: (context, i) {
                final d = _destinations[i];
                final active = store.navIndex == i;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Material(
                    color: active ? FitColors.limeTint : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: () => store.setNavIndex(i),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              active ? d.activeIcon : d.icon,
                              color: active
                                  ? FitColors.lime
                                  : FitColors.textSecondary,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              d.label,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: active
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: active
                                    ? FitColors.lime
                                    : FitColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: FitCard(
              backgroundColor: FitColors.surfaceElevated,
              padding: const EdgeInsets.all(12),
              onTap: () => store.openWorkoutDay(todayDay.dayOfWeek),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TODAY',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: FitColors.lime,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${todayDay.dayName} – ${todayDay.workoutName}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${store.todayCompletionPercentage.round()}% complete',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: FitColors.textSecondary,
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
