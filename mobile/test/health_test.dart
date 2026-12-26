import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:apex/main.dart';
import 'package:apex/health.dart';
import 'apex_test.dart' show usePhoneViewport;

void main() {
  final day = DateTime(2026, 12, 26);
  final prev = DateTime(2026, 12, 25);
  const hour = 3600000;
  test('Sleep windows attach to wake date, including midnight and daytime sleep', () {
    final (start, end) = const SleepSchedule(23 * 60, 8 * 60).window(day);
    expect(start, DateTime(2026, 12, 25, 23));
    expect(end, DateTime(2026, 12, 26, 8));
    final (dayStart, dayEnd) = const SleepSchedule(9 * 60, 17 * 60).window(day);
    expect(dayStart, DateTime(2026, 12, 26, 9));
    expect(dayEnd, DateTime(2026, 12, 26, 17));
  });
  test('Phone estimate clips to scheduled window and subtracts active intervals', () {
    final estimate = estimateScreenInactivity(hour, 10 * hour, const [
      ScreenEvent(0, 'off'),
      ScreenEvent(4 * hour, 'on'),
      ScreenEvent(5 * hour, 'off'),
      ScreenEvent(11 * hour, 'on'),
    ]);
    expect(estimate!.minutes, 480);
    expect(estimate.windowMinutes, 540);
  });
  test('Unknown history and shutdown gaps never count as sleep', () {
    expect(estimateScreenInactivity(hour, 10 * hour, const []), isNull);
    expect(estimateScreenInactivity(hour, 10 * hour, const [
      ScreenEvent(2 * hour, 'off'),
    ]), isNull);
    expect(estimateScreenInactivity(hour, 10 * hour, const [
      ScreenEvent(0, 'off'), ScreenEvent(3 * hour, 'reset'),
      ScreenEvent(8 * hour, 'on'),
    ]), isNull);
    final active = estimateScreenInactivity(hour, 10 * hour, const [ScreenEvent(0, 'on')]);
    expect(active!.minutes, 0);
  });
  test('Only completed, opted-in windows are queried; dismissed windows stay removed', () {
    final store = HealthStore({});
    expect(store.pendingDates(DateTime(2026, 12, 26, 12)), isEmpty);
    store.setAutomatic(true, DateTime(2026, 12, 25, 14));
    expect(store.pendingDates(DateTime(2026, 12, 26, 7)), isEmpty);
    expect(store.pendingDates(DateTime(2026, 12, 26, 12)), [day]);
    store.deleteEstimate(day);
    expect(store.pendingDates(DateTime(2026, 12, 26, 12)), isEmpty);
    store.setSchedule(const SleepSchedule(22 * 60, 7 * 60), DateTime(2026, 12, 26, 12));
    expect(store.pendingDates(DateTime(2026, 12, 26, 20)), isEmpty);
  });
  test('Manual sleep overrides phone estimate and recovery persists by date', () {
    final data = <String, dynamic>{};
    final store = HealthStore(data);
    expect(store.day(day).sleepMinutes, isNull);
    expect(data, isEmpty);
    store.setEstimate(day, const PhoneEstimate(0, 9 * hour, 8 * hour));
    store.setManual(day, 420);
    store.setRecovery(day, const RecoveryCheck(4, 2, 3));
    store.setManual(prev, 450);
    final reloaded = HealthStore(jsonDecode(jsonEncode(data)) as Map<String, dynamic>);
    expect(reloaded.day(day).sleepMinutes, 420);
    expect(reloaded.day(day).recovery!.energy, 4);
    expect(reloaded.day(prev).sleepMinutes, 450);
    reloaded.setManual(day, null);
    expect(reloaded.day(day).sleepMinutes, 480);
    reloaded.deleteEstimate(day);
    expect(reloaded.day(day).sleepMinutes, null);
    expect(reloaded.day(day).recovery!.soreness, 2);
  });
  test('Native channel imports complete windows without saving raw events', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final store = HealthStore({});
    store.setAutomatic(true, DateTime(2026, 12, 25, 14));
    final (start, end) = store.schedule.window(day);
    messenger.setMockMethodCallHandler(healthChannel, (call) async {
      if (call.method == 'usageAccess') return 'granted';
      if (call.method == 'screenEvents') return [
        {'at': start.millisecondsSinceEpoch - hour, 'type': 'off'},
        {'at': end.millisecondsSinceEpoch - hour, 'type': 'on'},
      ];
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(healthChannel, null));
    final result = await importPhoneSleep(store, DateTime(2026, 12, 26, 12));
    expect(result.added, 1);
    expect(store.day(day).sleepMinutes, 480);
    expect(jsonEncode(store.data).contains('"type"'), false);
    expect((await importPhoneSleep(store, DateTime(2026, 12, 26, 12))).added, 0);
  });
  testWidgets('Manual sleep log and date navigation work without permissions', (tester) async {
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
    expect(find.text('HEALTH'), findsOneWidget);
    await tester.tap(find.text('LOG ACTUAL SLEEP'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('sleep-hours')), '7');
    await tester.enterText(find.byKey(const ValueKey('sleep-minutes')), '30');
    await tester.tap(find.text('Save sleep'));
    await tester.pumpAndSettle();
    expect(HealthStore(data).day(DateTime.now()).sleepMinutes, 450);
    expect(find.text('7H 30M'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous health day'));
    await tester.pumpAndSettle();
    expect(find.text('NOT LOGGED'), findsOneWidget);
    await tester.tap(find.byTooltip('Next health day'));
    await tester.pumpAndSettle();
    expect(find.text('7H 30M'), findsOneWidget);
  });
}
