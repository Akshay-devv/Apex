import 'dart:convert';
import 'package:apex/activity.dart';
import 'package:apex/fuel.dart';
import 'package:apex/health.dart';
import 'package:apex/main.dart';
import 'package:apex/cloud_sync.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'apex_test.dart' show usePhoneViewport;
import 'cloud_sync_test.dart' show Cache, Server;

Map<String, dynamic> sample() => {
  'name': 'Test User',
  'height': '183',
  'weight': '75',
  'dob': '2000-01-01',
  'sex': 'Male',
  'goal': 'Strength',
  'theme': 1,
};

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  Map<String, dynamic>? saved;
  setUp(() {
    saved = null;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'save') saved = jsonDecode(call.arguments as String) as Map<String, dynamic>;
      return null;
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
    .setMockMethodCallHandler(channel, null));

  testWidgets('Settings keeps personal fields behind edit and persists theme independently', (tester) async {
    usePhoneViewport(tester);
    final data = sample();
    await tester.pumpWidget(Apex(data));
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('SETTINGS'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Test User'), findsOneWidget);

    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Dark'));
    expect(data['theme'], 2);
    expect(saved?['theme'], 2);
    await tapVisible(tester, find.text('Edit personal details'));
    await tester.enterText(find.byType(TextFormField).first, 'Updated User');
    await tapVisible(tester, find.text('SAVE PROFILE'));
    expect(find.text('SETTINGS'), findsOneWidget);
    expect(data['name'], 'Updated User');
    expect(data['theme'], 2);
    expect(saved?['name'], 'Updated User');

    await tapVisible(tester, find.text('Backup & restore'));
    expect(find.textContaining('BACKUP'), findsWidgets);
  });

  testWidgets('Settings connection controls are discoverable and open device permission actions', (tester) async {
    usePhoneViewport(tester);
    final data = sample();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(healthChannel, (call) async { calls.add(call.method); return null; });
    messenger.setMockMethodCallHandler(activityChannel, (call) async { calls.add(call.method); return null; });
    addTearDown(() {
      messenger.setMockMethodCallHandler(healthChannel, null);
      messenger.setMockMethodCallHandler(activityChannel, null);
    });
    await tester.pumpWidget(Apex(data));
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Sleep tracking'));
    await tapVisible(tester, find.text('Open Usage access settings'));
    expect(calls, contains('openUsageSettings'));
    await tapVisible(tester, find.text('Sleep tracking'));
    await tapVisible(tester, find.text('Health Connect'));
    await tapVisible(tester, find.text('Manage Health Connect permissions'));
    expect(calls, contains('manageSteps'));
    expect(HealthStore(data).automatic, false);
    expect(ActivityStore(data).enabled, false);
  });

  testWidgets('Signed-in settings includes the correct account, sync and guarded sign-out', (tester) async {
    usePhoneViewport(tester);
    final sync = JournalSync(Server(), Cache());
    await sync.open();
    var signedOut = false;
    await tester.pumpWidget(Apex(sample(), sync: sync,
      email: 'tester@example.invalid', signOut: () async { signedOut = true; }));
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('tester@example.invalid'), findsOneWidget);
    expect(find.byTooltip('Sync now'), findsOneWidget);
    await tapVisible(tester, find.text('Sign out'));
    expect(find.text('Sign out?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pumpAndSettle();
    expect(signedOut, true);
    await tester.pumpWidget(const SizedBox.shrink());
    sync.dispose();
  });

  testWidgets('Fuel collapses meal details but keeps edits and deletion reachable', (tester) async {
    usePhoneViewport(tester);
    final data = sample();
    final store = FuelStore(data);
    final now = DateTime.now();
    store.addEntry(now, FoodEntry(starterFoods.first, 50, 'Breakfast'));
    store.setTargets({'energy': 2000, 'water': 1800});
    await tester.pumpWidget(Apex(data));
    await tester.tap(find.text('Fuel'));
    await tester.pumpAndSettle();
    expect(find.text('78 KCAL'), findsOneWidget);
    expect(find.text(starterFoods.first.name), findsNothing);
    await tapVisible(tester, find.text('Breakfast'));
    await tapVisible(tester, find.text(starterFoods.first.name));
    await tester.enterText(find.byKey(const ValueKey('portion-amount')), '100');
    await tapVisible(tester, find.text('SAVE ENTRY'));
    expect(store.day(now).total.energy, 156);
    await tapVisible(tester, find.byTooltip('Delete ${starterFoods.first.name}'));
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(store.day(now).entries, isEmpty);
  });

  testWidgets('Health separates daily sleep, recovery, activity and optional history', (tester) async {
    usePhoneViewport(tester);
    final data = sample();
    HealthStore(data).setManual(DateTime.now(), 450);
    HealthStore(data).setRecovery(DateTime.now(), const RecoveryCheck(4, 2, 3));
    ActivityStore(data).setManual(DateTime.now(), 1234);
    await tester.pumpWidget(Apex(data));
    await tester.tap(find.text('Health'));
    await tester.pumpAndSettle();
    expect(find.text('7H 30M'), findsOneWidget);
    expect(find.text('1234'), findsNothing);
    expect(find.text('4 / 5'), findsNothing);
    await tapVisible(tester, find.text('Sleep history'));
    expect(find.text('7h 30m'), findsOneWidget);
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Recovery'));
    expect(find.text('4 / 5'), findsOneWidget);
    expect(find.text('7H 30M'), findsNothing);
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Activity'));
    expect(find.text('1234'), findsOneWidget);
    expect(find.text('4 / 5'), findsNothing);
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Sleep'));
    expect(find.text('7H 30M'), findsOneWidget);
  });

  testWidgets('Redesigned tabs fit a narrow portrait screen in dark mode', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 780);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final data = sample()..['theme'] = 2;
    FuelStore(data).setTargets({'energy': 1800, 'protein': 120, 'carbs': 180, 'fat': 60, 'water': 1500});
    await tester.pumpWidget(Apex(data));
    await tester.tap(find.text('Fuel'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Health'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Activity'));
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Profile').hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('SETTINGS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Creator credit is readable at the bottom of Settings in both themes', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 780);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final theme in [1, 2]) {
      await tester.pumpWidget(Apex(sample()..['theme'] = theme, key: ValueKey(theme)));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();
      final credit = find.byKey(const ValueKey('creator-credit'));
      await tester.ensureVisible(credit);
      await tester.pumpAndSettle();
      expect(tester.getRect(credit).top, greaterThanOrEqualTo(tester.getRect(find.byType(AppBar)).bottom));
      expect(tester.getRect(credit).bottom, lessThanOrEqualTo(tester.getRect(find.byType(NavigationBar)).top));
      expect(find.descendant(of: credit, matching: find.text('Akshay Balaji')), findsOneWidget);
      expect(find.descendant(of: credit, matching: find.byIcon(Icons.favorite)), findsOneWidget);
      expect(tester.widget<Semantics>(credit).properties.label, 'Made with love by Akshay Balaji');
      expect(tester.takeException(), isNull);
    }
  });
}
