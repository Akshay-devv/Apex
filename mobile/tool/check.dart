import '../lib/training.dart';
import 'dart:convert';

void main() {
  void check(bool ok) {
    if (!ok) throw StateError('Check failed');
  }

  check(plan.length == 6);
  check(
    plan.values.every(
      (moves) => moves.isNotEmpty && moves.toSet().length == moves.length,
    ),
  );
  check(units('Plank') == 'Seconds');
  check(units('Assisted pull-up') == 'Assistance (kg)');
  check(units('Incline dumbbell press') == 'kg per hand');
  check(validNumber('12.5'));
  check(validNumber('0', zero: true));
  check(['NaN', 'Infinity', '-2', '0', ''].every((s) => !validNumber(s)));
  final history = jsonDecode(
    '[{"sets":[{"name":"A","kg":"10"}]},{"sets":[{"name":"A","kg":"12.5"},{"name":"B","kg":"8"}]},{"sets":[]}]',
  );
  check(previous(history, 'A').single['kg'] == '12.5');
  check(previous(history, 'B').length == 1);
  check(previous(history, 'C').isEmpty);
  print('11 workout checks passed.');
}
