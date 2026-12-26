import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:apex/main.dart';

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
}
