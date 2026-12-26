import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:apex/main.dart';
import 'package:apex/training.dart';

// Use a portrait phone viewport and wait for scroll layout before tapping.
void usePhoneViewport(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(440, 1000);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> tapSaveProfile(WidgetTester tester) async {
  final save = find.widgetWithText(FilledButton, 'SAVE PROFILE');
  await tester.ensureVisible(save);
  await tester.pumpAndSettle();
  expect(save.hitTestable(), findsOneWidget);
  await tester.tap(save);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Profile is required on first launch', (tester) async {
    await tester.pumpWidget(Apex({}));
    expect(find.text('YOUR PROFILE'), findsOneWidget);
  });
  testWidgets('Incomplete profiles show an actionable validation message', (
    tester,
  ) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(Apex({}));
    await tapSaveProfile(tester);
    expect(
      find.text('Complete all required fields above before saving.'),
      findsOneWidget,
    );
    expect(find.text('YOUR PROFILE'), findsOneWidget);
  });

  testWidgets('Saving a valid first profile opens Home and persists it', (
    tester,
  ) async {
    usePhoneViewport(tester);
    Map<String, dynamic>? saved;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'save') {
        saved = jsonDecode(call.arguments as String) as Map<String, dynamic>;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final data = <String, dynamic>{
      'height': '183',
      'weight': '75',
      'dob': '2000-01-01',
      'sex': 'Male',
      'goal': 'Strength',
    };
    await tester.pumpWidget(Apex(data));
    await tester.enterText(find.byType(TextFormField).first, 'Test User');
    await tapSaveProfile(tester);

    expect(find.text('YOUR PROFILE'), findsNothing);
    expect(find.text('Home'), findsOneWidget);
    expect(data['name'], 'Test User');
    expect(saved?['name'], 'Test User');
    expect(saved?['sex'], 'Male');
  });

  testWidgets('Programmes open from Train', (tester) async {
    await tester.pumpWidget(
      Apex({
        'name': 'Test',
        'theme': 2,
        'height': '180',
        'weight': '70',
        'goal': 'Strength',
      }),
    );
    await tester.tap(find.text('Train'));
    await tester.pumpAndSettle();
    expect(find.text('MY PROGRAMME'), findsOneWidget);
    expect(find.text('PUSH A'), findsOneWidget);
  });

  testWidgets('Rename a weekly workout, add a custom exercise and persist it', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final data = <String, dynamic>{
      'name': 'Test', 'height': '183', 'weight': '75', 'goal': 'Strength',
    };
    await tester.pumpWidget(Apex(data));
    await tester.tap(find.text('Train'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit Mon programme'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Upper A');
    final add = find.widgetWithText(OutlinedButton, 'Add exercise');
    await tester.scrollUntilVisible(
      add, 200, scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    expect(add.hitTestable(), findsOneWidget);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Custom row');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add custom exercise'));
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'SAVE PROGRAMME');
    await tester.scrollUntilVisible(
      save, 200, scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    expect(save.hitTestable(), findsOneWidget);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('UPPER A'), findsOneWidget);
    expect(weeklyProgramme(data['programme']).first.title, 'Upper A');
    expect(weeklyProgramme(data['programme']).first.exercises.last.name, 'Custom row');
  });

  testWidgets('Log a bodyweight set, resume the workout and finish it', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final data = <String, dynamic>{
      'name': 'Test', 'height': '183', 'weight': '75', 'goal': 'Strength',
      'programme': [
        Routine(1, 'Test split', [
          const ExerciseSpec('Pull-up', 'Reps only'),
        ]).toJson(),
      ],
    };
    await tester.pumpWidget(Apex(data));
    await tester.tap(find.text('Train'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TEST SPLIT'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).single, '3');
    final log = find.widgetWithText(FilledButton, 'COMPLETE SET');
    await tester.ensureVisible(log);
    await tester.pumpAndSettle();
    expect(log.hitTestable(), findsOneWidget);
    await tester.tap(log);
    await tester.pumpAndSettle();
    expect((data['active']['sets'] as List).single['count'], '3');
    expect(data['active']['restUntil'], isNotNull);
    await tester.tap(find.byTooltip('Edit set'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).single, '4');
    final edit = find.widgetWithText(FilledButton, 'SAVE SET');
    await tester.ensureVisible(edit);
    await tester.pumpAndSettle();
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect((data['active']['sets'] as List).single['count'], '4');

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('RESUME WORKOUT'), findsOneWidget);
    await tester.tap(find.text('RESUME WORKOUT'));
    await tester.pumpAndSettle();
    expect(find.text('SET 1   4 reps'), findsOneWidget);

    final finish = find.widgetWithText(OutlinedButton, 'Finish workout');
    await tester.ensureVisible(finish);
    await tester.pumpAndSettle();
    expect(finish.hitTestable(), findsOneWidget);
    await tester.tap(finish);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(data['active'], isNull);
    expect((data['history'] as List).single['durationSeconds'], isA<int>());
    expect(find.text('HISTORY'), findsOneWidget);
    expect(find.text('EXERCISE PROGRESS'), findsOneWidget);
  });
}
