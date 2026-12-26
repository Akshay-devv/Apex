import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:apex/main.dart';
import 'package:apex/activity.dart';
import 'package:apex/fuel.dart';
import 'package:apex/health.dart';
import 'package:apex/progress.dart';
import 'package:apex/backup.dart';
import 'package:apex/training.dart';
import 'apex_test.dart' show usePhoneViewport;

Map<String, dynamic> fixture() => {
  'name': 'Example User', 'height': '183', 'weight': '75',
  'dob': '2000-01-01', 'sex': 'Male', 'goal': 'Strength', 'theme': 1,
};
void main() {
  final date = DateTime(2026, 12, 26);
  final previous = DateTime(2026, 12, 25);
  test('Progress ranges preserve missing dates and manual zero values', () {
    final data = fixture();
    FuelStore(data).addEntry(date, FoodEntry(starterFoods.first, 50, 'Breakfast'));
    HealthStore(data).setManual(previous, 0);
    HealthStore(data).setEstimate(date, const PhoneEstimate(0, 9 * 3600000, 8 * 3600000));
    ActivityStore(data).setImported(date, 2000, date);
    ActivityStore(data).setManual(date, 1500);
    ActivityStore(data).setManual(previous, 0);
    ProgressStore(data).setWeight(previous, 75);
    ProgressStore(data).setWeight(date, 75.5);
    final report = ProgressReport(data, date, 7);
    expect(report.dates.first, DateTime(2026, 12, 20));
    expect(report.series(ProgressMetric.protein).count, 1);
    expect(report.series(ProgressMetric.protein).average, starterFoods.first.nutrients.protein);
    expect(report.series(ProgressMetric.sleep).count, 2);
    expect(report.series(ProgressMetric.sleep).average, 4);
    expect(report.series(ProgressMetric.sleep).recorded.last.source, 'Phone estimate');
    expect(report.series(ProgressMetric.steps).average, 750);
    expect(report.series(ProgressMetric.steps).recorded.last.source, 'Manual');
    expect(report.series(ProgressMetric.weight).change, .5);
    expect(report.series(ProgressMetric.water).average, isNull);
  });
  test('Workout report uses completion date and excludes inappropriate volume units', () {
    final data = fixture();
    data['history'] = [
      {'title': 'Day', 'date': '25/12/2026', 'sets': [
        makeSet(const ExerciseSpec('Press', 'kg per hand'), 10, 12),
        makeSet(const ExerciseSpec('Pull-up', 'Reps only'), null, 3),
        makeSet(const ExerciseSpec('Assisted pull-up', 'Assistance (kg)'), 20, 5),
      ]},
      {'title': 'Old', 'date': '5/12/2026', 'sets': [
        makeSet(const ExerciseSpec('Press', 'kg per hand'), 10, 10),
      ]},
      {'title': 'Bad date', 'date': '31/2/2026', 'sets': []},
    ];
    final report = ProgressReport(data, date, 7);
    expect(report.series(ProgressMetric.workouts).total, 1);
    expect(report.series(ProgressMetric.sets).total, 3);
    expect(report.series(ProgressMetric.volume).total, 120);
    expect(workoutDay({'date': '31/2/2026'}), isNull);
  });
  test('Backup preserves all logs and disables opt-in imports on restored install', () {
    final data = fixture();
    data['programme'] = defaultProgramme().map((p) => p.toJson()).toList();
    data['active'] = newWorkout(defaultProgramme().first, date);
    data['history'] = [{'title': 'Old', 'date': '25/12/2026', 'sets': [
      makeSet(const ExerciseSpec('Pull-up', 'Reps only'), null, 3),
    ]}];
    final fuel = FuelStore(data);
    fuel.addEntry(date, FoodEntry(starterFoods.first, 50, 'Breakfast'));
    fuel.saveMeal(SavedMeal('Breakfast', fuel.day(date).entries));
    fuel.addWater(date, 250);
    final health = HealthStore(data);
    health.setAutomatic(true, date);
    health.setManual(date, 450);
    health.setRecovery(date, const RecoveryCheck(3, 2, 4));
    final activity = ActivityStore(data);
    activity.setEnabled(true);
    activity.setImported(date, 1100, date);
    activity.setManual(date, 1200);
    activity.addEntry(date, const ActivityEntry('Walk', 20, 1));
    ProgressStore(data).setWeight(date, 75.5);
    final decoded = decodeBackup(encodeBackup(data, date));
    expect(jsonEncode(decoded), jsonEncode(data));
    final restored = prepareRestore(decoded);
    expect(HealthStore(restored).automatic, false);
    expect(ActivityStore(restored).enabled, false);
    expect(HealthStore(restored).day(date).sleepMinutes, 450);
    expect(ActivityStore(restored).day(date).steps, 1200);
    expect(FuelStore(restored).savedMeals.single.name, 'Breakfast');
    expect(FuelStore(restored).day(date).waterTotal, 250);
    expect(ProgressStore(restored).latestWeight(date), 75.5);
    expect((restored['history'] as List).length, 1);
    expect(restored['active'], isNotNull);
    expect(HealthStore(data).automatic, true);
  });
  test('Malformed or unsupported backups are rejected before replacement', () {
    expect(() => decodeBackup('not json'), throwsFormatException);
    expect(() => decodeBackup(jsonEncode({'format': 'apex-state', 'schema': 99, 'data': fixture()})), throwsFormatException);
    final bad = fixture()..['fuel'] = {'days': {'2026-12-26': {'water': [-250]}}};
    expect(() => decodeBackup(jsonEncode({'format': 'apex-state', 'schema': 1, 'data': bad})), throwsFormatException);
    final badTheme = fixture()..['theme'] = 100;
    expect(() => validateState(badTheme), throwsFormatException);
  });
  testWidgets('Progress tab logs a weight and updates the chart', (tester) async {
    usePhoneViewport(tester);
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final data = fixture();
    await tester.pumpWidget(Apex(data));
    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    expect(find.text('PROGRESS'), findsOneWidget);
    final log = find.text('LOG WEIGHT');
    await tester.ensureVisible(log);
    await tester.pumpAndSettle();
    await tester.tap(log);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('weight-reading')), '75.5');
    await tester.tap(find.text('Save weight'));
    await tester.pumpAndSettle();
    expect(ProgressStore(data).latestWeight(DateTime.now()), 75.5);
    final range = find.text('30 days');
    await tester.ensureVisible(range);
    await tester.pumpAndSettle();
    await tester.tap(range);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('Restore can replace setup only after confirmation and storage save', (tester) async {
    usePhoneViewport(tester);
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    Map<String, dynamic>? saved;
    final data = fixture();
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'save') saved = jsonDecode(call.arguments as String) as Map<String, dynamic>;
      return null;
    });
    messenger.setMockMethodCallHandler(backupChannel, (call) async => encodeBackup(data, date));
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      messenger.setMockMethodCallHandler(backupChannel, null);
    });
    await tester.pumpWidget(Apex({}));
    await tester.tap(find.text('Restore existing backup'));
    await tester.pumpAndSettle();
    final restore = find.text('Restore from file');
    await tester.ensureVisible(restore);
    await tester.pumpAndSettle();
    await tester.tap(restore);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'test-only-password');
    await tester.tap(find.text('Continue'));
    // The backup page retains an indeterminate progress indicator until the
    // user confirms or cancels, so do not wait for all animations to settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Replace your APEX data?'), findsOneWidget);
    expect(saved, isNull);
    await tester.tap(find.text('Restore and replace'));
    await tester.pumpAndSettle();
    expect(saved?['name'], 'Example User');
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('YOUR PROFILE'), findsNothing);
  });
}
