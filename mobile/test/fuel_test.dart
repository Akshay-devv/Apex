import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:apex/main.dart';
import 'package:apex/fuel.dart';
import 'apex_test.dart' show usePhoneViewport;

const egg = Food('Test egg', 50, 'g', Nutrition(78, 6, 1, 5), 'Test');

void main() {
  final day = DateTime(2026, 12, 26);
  final yesterday = DateTime(2026, 12, 25);

  test('Portions scale all nutrients with unrounded totals', () {
    final n = egg.forAmount(75);
    expect(n.energy, 117);
    expect(n.protein, 9);
    expect(n.carbs, 1.5);
    expect(n.fat, 7.5);
    expect(readAmount('0'), isNull);
    expect(readAmount('0', zero: true), 0);
    expect(readAmount('NaN'), isNull);
    expect(readAmount('Infinity'), isNull);
    expect(readAmount('1e-300'), isNull);
  });

  test('Diary reads without mutation, edits and deletes only selected date', () {
    final data = <String, dynamic>{};
    final store = FuelStore(data);
    expect(store.day(day).total.energy, 0);
    expect(data, isEmpty);
    store.addEntry(day, const FoodEntry(egg, 50, 'Breakfast'));
    store.addEntry(day, const FoodEntry(egg, 100, 'Lunch'));
    store.addEntry(yesterday, const FoodEntry(egg, 25, 'Snack'));
    expect(store.day(day).total.energy, 234);
    store.editEntry(day, 1, const FoodEntry(egg, 25, 'Dinner'));
    expect(store.day(day).total.protein, 9);
    expect(store.day(day).entries.last.meal, 'Dinner');
    store.removeEntry(day, 0);
    expect(store.day(day).total.energy, 39);
    expect(store.day(yesterday).total.energy, 39);
  });

  test('Water amounts and undo are isolated by date', () {
    final store = FuelStore({});
    store.addWater(day, 250);
    store.addWater(day, 375);
    store.addWater(yesterday, 500);
    expect(store.day(day).waterTotal, 625);
    store.undoWater(day);
    expect(store.day(day).waterTotal, 250);
    expect(store.day(yesterday).waterTotal, 500);
    store.undoWater(day);
    store.undoWater(day);
    expect(store.day(day).waterTotal, 0);
  });

  test('Custom food, reused meal, targets and history survive JSON roundtrip', () {
    final data = <String, dynamic>{};
    final store = FuelStore(data);
    const custom = Food('Recipe', 1, 'serving', Nutrition(200, 10, 30, 5), 'Custom');
    store.saveFood(custom);
    store.addEntry(day, const FoodEntry(custom, 1.5, 'Lunch'));
    store.saveMeal(SavedMeal('Usual lunch', store.day(day).entries));
    store.saveFood(const Food('Recipe', 1, 'serving', Nutrition(100, 5, 15, 2), 'Custom'));
    store.setTargets({'water': 1800});
    store.addWater(day, 250);
    final reloaded = FuelStore(jsonDecode(jsonEncode(data)) as Map<String, dynamic>);
    expect(reloaded.customFoods.single.nutrients.energy, 100);
    expect(reloaded.day(day).total.energy, 300);
    expect(reloaded.savedMeals.single.name, 'Usual lunch');
    reloaded.logMeal(yesterday, reloaded.savedMeals.single, 'Dinner');
    expect(reloaded.day(yesterday).entries.single.meal, 'Dinner');
    expect(reloaded.day(yesterday).total.energy, 300);
    expect(reloaded.day(day).waterTotal, 250);
    expect(reloaded.targets['water'], 1800);
    reloaded.removeFood(reloaded.customFoods.single);
    reloaded.removeMeal(0);
    expect(reloaded.day(day).total.energy, 300);
  });

  testWidgets('Fuel logs a portion, water and displays date-specific totals', (tester) async {
    usePhoneViewport(tester);
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    Map<String, dynamic>? saved;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'save') saved = jsonDecode(call.arguments as String) as Map<String, dynamic>;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final data = <String, dynamic>{
      'name': 'Test', 'height': '183', 'weight': '75', 'goal': 'Strength',
    };
    await tester.pumpWidget(Apex(data));
    await tester.tap(find.text('Fuel'));
    await tester.pumpAndSettle();
    expect(find.text('FUEL'), findsOneWidget);
    await tester.tap(find.text('LOG FOOD'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('food-search')), 'egg, whole');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Egg, whole, boiled'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('portion-amount')), '100');
    await tester.pumpAndSettle();
    final add = find.text('ADD TO DIARY');
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(FuelStore(data).day(DateTime.now()).total.energy, 156);
    expect(find.text('156 KCAL'), findsOneWidget);
    final water = find.text('+250 mL');
    await tester.ensureVisible(water);
    await tester.pumpAndSettle();
    await tester.tap(water);
    await tester.pumpAndSettle();
    expect(FuelStore(saved!).day(DateTime.now()).waterTotal, 250);
    final prev = find.byTooltip('Previous day');
    await tester.ensureVisible(prev);
    await tester.pumpAndSettle();
    await tester.tap(prev);
    await tester.pumpAndSettle();
    expect(find.text('0 KCAL'), findsOneWidget);
    await tester.tap(find.byTooltip('Next day'));
    await tester.pumpAndSettle();
    expect(find.text('156 KCAL'), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('156 KCAL'), findsOneWidget);
  });
}
