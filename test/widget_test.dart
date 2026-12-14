import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitcheck/data/seed_data.dart';
import 'package:fitcheck/main.dart';
import 'package:fitcheck/state/fitcheck_store.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Seed schedule & exercise library integrity', () {
    test('contains 7 weekdays with Sunday as complete rest', () {
      expect(seedWorkoutDays.length, 7);
      expect(
        seedWorkoutDays.map((d) => d.dayOfWeek).toList(),
        [1, 2, 3, 4, 5, 6, 7],
      );
      expect(seedWorkoutDays.last.dayName, 'Sunday');
      expect(seedWorkoutDays.last.workoutName, 'Complete Rest');
      expect(seedWorkoutDays.last.isRestDay, isTrue);
    });

    test('matches exact exercise counts per day and no duplicate library names',
        () {
      final names = seedExercises.map((e) => e.name).toList();
      expect(names.toSet().length, names.length);
      expect(seedExercises.length, 29);

      final presentCategories = seedExercises.map((e) => e.category).toSet();
      for (final cat in exerciseCategories) {
        expect(presentCategories.contains(cat), isTrue, reason: 'Missing $cat');
      }

      int countForDay(int weekday) {
        final day = seedWorkoutDays.firstWhere((d) => d.dayOfWeek == weekday);
        return seedWorkoutExercises
            .where((we) => we.workoutDayId == day.id)
            .length;
      }

      expect(countForDay(1), 6); // Monday - Upper A
      expect(countForDay(2), 5); // Tuesday - Lower A
      expect(countForDay(3), 6); // Wednesday - Arms + Shoulders
      expect(countForDay(4), 6); // Thursday - Upper B
      expect(countForDay(5), 5); // Friday - Lower B
      expect(countForDay(6), 7); // Saturday - Arms + Forearms
      expect(countForDay(7), 0); // Sunday - Complete Rest
    });

    test('all mapped exercise video assets exist on disk', () {
      expect(exerciseVideoAssets.length, 27);
      for (final entry in exerciseVideoAssets.entries) {
        expect(
          seedExercises.any((e) => e.name == entry.key),
          isTrue,
          reason: 'Unknown exercise ${entry.key}',
        );
        expect(
          File(entry.value).existsSync(),
          isTrue,
          reason: 'Missing video file ${entry.value}',
        );
      }
    });
  });

  group('FitcheckStore tracking, completion & PRs', () {
    test('persists sets, calculates completion %, PRs, and body weight logs',
        () async {
      final store = FitcheckStore();
      await store.initialize();

      final monday = store.workoutDayByWeekday(1);
      final mondayKey = store.dateKeyForCurrentWeekDay(1);
      final session =
          await store.ensureSession(day: monday, dateKey: mondayKey);

      final dayExercises = store.exercisesForDay(monday.id);
      expect(dayExercises.length, 6);

      // Flat Dumbbell Press has 3 target sets
      final firstWe = dayExercises.first;
      final sets = store.setsForExerciseInSession(session.id, firstWe.id);
      expect(sets.length, 3);

      // Complete Set 1 with 10 kg x 12 reps
      await store.updateSet(
        setId: sets[0].id,
        weightKg: 10,
        repsCompleted: 12,
        isCompleted: true,
      );

      expect(
        store.exerciseCompletionRatio(session, firstWe.id),
        closeTo(1 / 3, 0.001),
      );
      final pr = store.personalRecords[firstWe.exerciseId];
      expect(pr, isNotNull);
      expect(pr!.maxWeightKg, 10);
      expect(pr.bestReps, 12);
      expect(pr.bestVolumeKg, 120);

      // Add extra set and verify set numbering
      await store.addExtraSet(sessionId: session.id, workoutExercise: firstWe);
      final updatedSets =
          store.setsForExerciseInSession(session.id, firstWe.id);
      expect(updatedSets.length, 4);
      expect(updatedSets.last.isExtraSet, isTrue);

      // Complete workout
      await store.completeSession(session.id);
      expect(store.totalWorkoutsCompleted, 1);

      // Log body weight
      await store.logBodyWeight(weightKg: 75.5, date: DateTime(2026, 12, 9));
      expect(store.bodyWeightLogs.length, 1);
      expect(store.profile.currentWeightKg, 75.5);

      store.dispose();
    });
  });

  group('FitcheckApp widget navigation', () {
    testWidgets('renders mobile bottom nav and navigates across all 5 tabs',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = FitcheckStore();
      await store.initialize();

      await tester.pumpWidget(FitcheckApp(store: store));
      await tester.pumpAndSettle();

      expect(find.text('Welcome back, Athlete'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Weekly Training Split'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Weekly Training Split'), findsOneWidget);

      // Navigate to Exercises tab
      await tester.tap(find.text('Exercises'));
      await tester.pumpAndSettle();
      expect(find.text('Exercise Library'), findsOneWidget);
      expect(find.text('Flat Dumbbell Press'), findsOneWidget);

      // Navigate to Progress tab
      await tester.tap(find.text('Progress'));
      await tester.pumpAndSettle();
      expect(find.text('Progress & Analytics'), findsOneWidget);

      // Navigate to Profile tab
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Athlete Details'), findsOneWidget);

      // Navigate to Workout tab and open Monday Upper A
      await tester.tap(find.text('Workout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('MON'));
      await tester.pumpAndSettle();
      expect(find.text('Upper A'), findsOneWidget);
      expect(find.text('Flat Dumbbell Press'), findsOneWidget);

      store.dispose();
    });

    testWidgets('renders desktop sidebar navigation cleanly at >= 840px',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = FitcheckStore();
      await store.initialize();

      await tester.pumpWidget(FitcheckApp(store: store));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('FITCHECK'), findsOneWidget);
      expect(find.text('Weekly Training Split'), findsOneWidget);

      store.dispose();
    });

    testWidgets('handles compact 340px mobile viewport without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(340, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = FitcheckStore();
      await store.initialize();

      await tester.pumpWidget(FitcheckApp(store: store));
      await tester.pumpAndSettle();

      for (final tab in ['Workout', 'Exercises', 'Progress', 'Profile', 'Home']) {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);

      store.dispose();
    });

    testWidgets('Log Body Weight dialog validates, saves, and renders 1-point chart',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = FitcheckStore();
      await store.initialize();

      await tester.pumpWidget(FitcheckApp(store: store));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Progress'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Log Weight'));
      await tester.pumpAndSettle();

      // Empty save shows inline validation instead of getting stuck
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid weight in KG (e.g. 74.5)'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '74.5');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(store.bodyWeightLogs.length, 1);
      expect(find.text('74.5 kg'), findsOneWidget);
      expect(tester.takeException(), isNull);

      store.dispose();
    });

    testWidgets('manual set weight dialog updates set cleanly without sticking',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = FitcheckStore();
      await store.initialize();

      await tester.pumpWidget(FitcheckApp(store: store));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Workout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('MON'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('0 kg').first);
      await tester.pumpAndSettle();
      expect(find.text('Weight (KG)'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, '22.5');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('22.5 kg'), findsOneWidget);
      expect(tester.takeException(), isNull);

      store.dispose();
    });
  });
}
