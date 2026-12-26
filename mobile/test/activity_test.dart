import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:apex/main.dart';
import 'package:apex/activity.dart';
import 'apex_test.dart' show usePhoneViewport;

void main() {
  final now = DateTime(2026, 12, 26, 12);
  final prev = DateTime(2026, 12, 25);
  test('Day boundaries use local dates and today ends at query time', () {
    final dates = recentActivityDates(now);
    expect(dates.length, 7);
    expect(dates.first, DateTime(2026, 12, 20));
    expect(activityWindow(now, now), (DateTime(2026, 12, 26), now));
    expect(activityWindow(prev, now), (prev, DateTime(2026, 12, 26)));
  });
  test('Manual steps override imported totals, including intentional zero', () {
    final data = <String, dynamic>{};
    final store = ActivityStore(data);
    expect(store.day(now).steps, isNull);
    expect(data, isEmpty);
    store.setImported(now, 1500, now);
    store.setImported(now, 2000, now);
    expect(store.day(now).steps, 2000);
    store.setManual(now, 0);
    expect(store.day(now).steps, 0);
    store.setImported(now, 2500, now);
    expect(store.day(now).steps, 0);
    store.setManual(now, null);
    expect(store.day(now).steps, 2500);
    store.setImported(now, null, now);
    expect(store.day(now).steps, isNull);
  });
  test('Distance uses the measured length, and session entries are separate', () {
    final store = ActivityStore({});
    store.setManual(now, 1000);
    expect(store.day(now).distance(null), isNull);
    store.setPreferences(3000, 75);
    expect(store.day(now).distance(store.stepLengthCm), .75);
    store.addEntry(now, const ActivityEntry('Walk', 30, 2.1));
    expect(store.day(now).loggedMinutes, 30);
    expect(store.day(now).steps, 1000);
    expect(store.day(prev).entries, isEmpty);
    store.editEntry(now, 0, const ActivityEntry('Run', 20, 2.5));
    expect(store.day(now).entries.single.type, 'Run');
    store.removeEntry(now, 0);
    expect(store.day(now).loggedMinutes, 0);
  });
  test('Activity snapshots survive JSON and disconnect preserves manual data', () {
    final store = ActivityStore({});
    store.setEnabled(true);
    store.setImported(now, 3000, now);
    store.setManual(now, 2900);
    store.setImported(prev, 1000, now);
    store.addEntry(prev, const ActivityEntry('Cycle', 25, 5));
    store.setPreferences(5000, 70);
    final loaded = ActivityStore(jsonDecode(jsonEncode(store.data)) as Map<String, dynamic>);
    expect(loaded.day(now).steps, 2900);
    expect(loaded.day(prev).steps, 1000);
    expect(loaded.goal, 5000);
    loaded.disconnectAndClear();
    expect(loaded.enabled, false);
    expect(loaded.day(now).importedSteps, null);
    expect(loaded.day(now).manualSteps, 2900);
    expect(loaded.day(prev).steps, null);
    expect(loaded.day(prev).entries.single.minutes, 25);
    expect(loaded.stepLengthCm, 70);
  });
  test('Health Connect sync imports daily aggregates, not raw steps or duplicates', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final store = ActivityStore({});
    store.setEnabled(true);
    var count = 1200;
    var calls = 0;
    messenger.setMockMethodCallHandler(activityChannel, (call) async {
      if (call.method == 'stepsStatus') return {'available': true, 'granted': true, 'phoneSteps': true};
      if (call.method == 'readSteps') {
        calls++;
        final start = DateTime.fromMillisecondsSinceEpoch(call.arguments['start'] as int);
        return start.day == now.day ? count : null;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(activityChannel, null));
    expect((await importActivity(store, now)).changed, true);
    expect(calls, 7);
    expect(store.day(now).steps, 1200);
    expect(store.day(prev).steps, null);
    count = 1800;
    await importActivity(store, now);
    expect(store.day(now).steps, 1800);
    store.setManual(now, 1600);
    count = 2000;
    await importActivity(store, now);
    expect(store.day(now).steps, 1600);
    expect(store.day(now).importedSteps, 2000);
  });
  test('Permission denial preserves cached totals and does not query steps', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final store = ActivityStore({});
    store.setEnabled(true);
    store.setImported(now, 1000, now);
    messenger.setMockMethodCallHandler(activityChannel, (call) async {
      expect(call.method, 'stepsStatus');
      return {'available': true, 'granted': false, 'phoneSteps': true};
    });
    addTearDown(() => messenger.setMockMethodCallHandler(activityChannel, null));
    expect((await importActivity(store, now)).changed, false);
    expect(store.day(now).steps, 1000);
  });
  testWidgets('Manual steps and activity logging do not require permission', (tester) async {
    usePhoneViewport(tester);
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final data = <String, dynamic>{
      'name': 'Test', 'height': '183', 'weight': '75', 'goal': 'Strength',
    };
    await tester.pumpWidget(Apex(data));
    await tester.tap(find.text('Health'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Activity'));
    await tester.pumpAndSettle();
    final log = find.text('LOG DAILY STEPS');
    await tester.ensureVisible(log);
    await tester.pumpAndSettle();
    expect(log.hitTestable(), findsOneWidget);
    await tester.tap(log);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('manual-steps')), '1234');
    await tester.tap(find.text('Save steps'));
    await tester.pumpAndSettle();
    expect(ActivityStore(data).day(DateTime.now()).steps, 1234);
    final add = find.text('Log activity');
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    expect(add.hitTestable(), findsOneWidget);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('activity-minutes')), '25');
    await tester.enterText(find.byKey(const ValueKey('activity-distance')), '1.5');
    await tester.tap(find.text('SAVE ACTIVITY'));
    await tester.pumpAndSettle();
    expect(ActivityStore(data).day(DateTime.now()).entries.single.minutes, 25);
    expect(ActivityStore(data).day(DateTime.now()).steps, 1234);
  });
}
