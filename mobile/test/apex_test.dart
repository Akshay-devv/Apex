import 'package:flutter_test/flutter_test.dart';
import 'package:apex/main.dart';

void main() {
  testWidgets('Profile is required on first launch', (tester) async {
    await tester.pumpWidget(Apex({}));
    expect(find.text('YOUR PROFILE'), findsOneWidget);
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
