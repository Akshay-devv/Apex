import 'training.dart';
import 'progress.dart';

DateTime monday(DateTime d) => DateTime(d.year, d.month, d.day - d.weekday + 1);

// Older sessions only have a name. Avoid guessing when two days share it.
int? slotFor(Map w, List<Routine> plan) {
  final id = w['slot'];
  if (id is int && id >= 1 && id <= 7) return id;
  final matches = plan.where((r) => !r.rest && r.title == w['title']);
  return matches.length == 1 ? matches.single.day : null;
}

Map<int,Map> completions(List history, List<Routine> plan, DateTime now) {
  final start = monday(now);
  final result = <int,Map>{};
  for (final w in history.whereType<Map>()) {
    final date = workoutDay(w);
    if (date == null || date.isAfter(now) || monday(date) != start) continue;
    final slot = slotFor(w, plan);
    if (slot != null) result[slot] = w;
  }
  return result;
}

bool updateMoves(Map w, List<ExerciseSpec> next) {
  final keys = next.map((m) => m.key).toSet();
  if (keys.isEmpty || keys.length != next.length) return false;
  final before = sessionExercises(w);
  for (final m in before) {
    if (!keys.contains(m.key) && setsFor(w['sets'], m).isNotEmpty) return false;
  }
  final index = (w['index'] as int? ?? 0).clamp(0, before.length - 1);
  final selected = next.indexWhere((m) => m.key == before[index].key);
  w['index'] = selected < 0 ? index.clamp(0, next.length - 1) : selected;
  w['exercises'] = next.map((m) => m.toJson()).toList();
  return true;
}
