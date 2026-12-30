const plan = {
  'Push A': [
    'Incline dumbbell press',
    'Flat bench press',
    'Cable fly',
    'Lateral raise',
    'Triceps pushdown',
    'Overhead extension',
  ],
  'Pull A': [
    'Assisted pull-up',
    'Lat pulldown',
    'Cable lat pulldown',
    'Reverse pec deck',
    'Incline curl',
    'Hammer curl',
  ],
  'Legs A': [
    'Goblet squat',
    'Leg press',
    'Leg extension',
    'Leg curl',
    'Calf raise',
    'Cable crunch',
    'Hanging knee raise',
  ],
  'Push B': [
    'Shoulder press',
    'Incline machine press',
    'Pec deck',
    'Cable lateral raise',
    'Lateral raise',
    'Overhead extension',
    'Triceps pushdown',
  ],
  'Pull B': [
    'Assisted pull-up',
    'Chest-supported row',
    'Seated cable row',
    'Face pull',
    'Shrug',
    'Preacher curl',
    'Reverse curl',
  ],
  'Legs B': [
    'Dumbbell Romanian deadlift',
    'Bulgarian split squat',
    'Leg curl',
    'Hip thrust',
    'Calf raise',
    'Reverse crunch',
    'Plank',
  ],
};
String units(String move) {
  if (['Plank', 'Side plank', 'Dead hang'].contains(move)) return 'Seconds';
  if ([
    'Hanging knee raise', 'Reverse crunch', 'Pull-up', 'Chin-up',
    'Push-up', 'Dip', 'Bodyweight squat', 'Leg raise',
  ].contains(move))
    return 'Reps only';
  if (move == 'Assisted pull-up') return 'Assistance (kg)';
  if ([
    'Incline dumbbell press',
    'Dumbbell bench press',
    'Dumbbell Romanian deadlift',
    'Incline curl',
    'Hammer curl',
    'Lateral raise',
    'Bulgarian split squat',
    'Shoulder press',
    'Shrug',
  ].contains(move))
    return 'kg per hand';
  return 'kg';
}

bool validNumber(String s, {bool zero = false}) {
  final v = double.tryParse(s.trim());
  return v != null && v.isFinite && (zero ? v >= 0 : v > 0);
}

List<Map<String, dynamic>> previous(List history, String move) {
  for (final workout in history.reversed) {
    final matches = (workout['sets'] as List)
        .where((entry) => entry['name'] == move)
        .cast<Map<String, dynamic>>()
        .toList();
    if (matches.isNotEmpty) return matches;
  }
  return [];
}

// Persist exercise units with each routine and each recorded set. Older records
// retain the same units through the original name-based defaults above.
const exerciseUnits = [
  'kg',
  'kg per hand',
  'Reps only',
  'Assistance (kg)',
  'Seconds',
];

class ExerciseSpec {
  final String name, unit;
  const ExerciseSpec(this.name, this.unit);

  String get key => '${name.trim().toLowerCase()}|$unit';
  bool get weighted => unit.contains('kg');

  Map<String, dynamic> toJson() => {'name': name, 'unit': unit};

  static ExerciseSpec? read(Object? value) {
    if (value is String && value.trim().isNotEmpty) {
      return ExerciseSpec(value.trim(), units(value.trim()));
    }
    if (value is Map) {
      final name = value['name'];
      final unit = value['unit'];
      if (name is String && name.trim().isNotEmpty) {
        return ExerciseSpec(
          name.trim(),
          unit is String && exerciseUnits.contains(unit)
              ? unit
              : units(name.trim()),
        );
      }
    }
    return null;
  }
}

class Routine {
  final int day;
  final String title;
  final List<ExerciseSpec> exercises;
  const Routine(this.day, this.title, this.exercises);

  bool get rest => exercises.isEmpty;

  Map<String, dynamic> toJson() => {
    'day': day,
    'title': title,
    'exercises': exercises.map((e) => e.toJson()).toList(),
  };
}

List<Routine> defaultProgramme() => [
  for (final (i, entry) in plan.entries.indexed)
    Routine(
      i + 1,
      entry.key,
      entry.value.map((name) => ExerciseSpec(name, units(name))).toList(),
    ),
  const Routine(7, 'Rest', []),
];

List<ExerciseSpec> readExercises(Object? value) {
  final seen = <String>{};
  final result = <ExerciseSpec>[];
  if (value is List) {
    for (final item in value) {
      final exercise = ExerciseSpec.read(item);
      if (exercise != null && seen.add(exercise.key)) result.add(exercise);
    }
  }
  return result;
}

// Seven local weekly slots. Missing/older slots retain the PPL default.
List<Routine> weeklyProgramme(Object? value) {
  final result = defaultProgramme();
  if (value is List) {
    for (final entry in value) {
      if (entry is! Map) continue;
      final day = entry['day'];
      final title = entry['title'];
      if (day is! int || day < 1 || day > 7 || title is! String) continue;
      final exercises = readExercises(entry['exercises']);
      result[day - 1] = Routine(
        day,
        exercises.isEmpty ? 'Rest' : title.trim().isEmpty ? 'Workout' : title.trim(),
        exercises,
      );
    }
  }
  return result;
}

List<ExerciseSpec> exerciseLibrary() {
  final byKey = <String, ExerciseSpec>{};
  for (final name in plan.values.expand((e) => e)) {
    final exercise = ExerciseSpec(name, units(name));
    byKey[exercise.key] = exercise;
  }
  for (final exercise in const [
    ExerciseSpec('Pull-up', 'Reps only'),
    ExerciseSpec('Chin-up', 'Reps only'),
    ExerciseSpec('Push-up', 'Reps only'),
    ExerciseSpec('Dip', 'Reps only'),
    ExerciseSpec('Bodyweight squat', 'Reps only'),
    ExerciseSpec('Dead hang', 'Seconds'),
    ExerciseSpec('Barbell squat', 'kg'),
    ExerciseSpec('Deadlift', 'kg'),
    ExerciseSpec('Barbell row', 'kg'),
    ExerciseSpec('Dumbbell bench press', 'kg per hand'),
    ExerciseSpec('Leg raise', 'Reps only'),
    ExerciseSpec('Side plank', 'Seconds'),
  ]) {
    byKey[exercise.key] = exercise;
  }
  return byKey.values.toList()..sort((a, b) => a.name.compareTo(b.name));
}

Map<String, dynamic> newWorkout(Routine routine, DateTime now) => {
  'title': routine.title,
  'slot': routine.day,
  'exercises': routine.exercises.map((e) => e.toJson()).toList(),
  'index': 0,
  'sets': <Map<String, dynamic>>[],
  'startedAt': now.toUtc().toIso8601String(),
  'restSeconds': 90,
};

List<ExerciseSpec> sessionExercises(Map workout) {
  if (workout.containsKey('exercises')) {
    return readExercises(workout['exercises']);
  }
  // Recover active sessions started on the first preview.
  return readExercises(plan[workout['title']] ?? []);
}

String setUnit(Map set) {
  final unit = set['unit'];
  return unit is String && exerciseUnits.contains(unit)
      ? unit
      : units(set['name'].toString());
}

bool matchesExercise(Map set, ExerciseSpec exercise) =>
    set['name'].toString().trim().toLowerCase() ==
        exercise.name.trim().toLowerCase() &&
    setUnit(set) == exercise.unit;

List<Map<String, dynamic>> setsFor(List sets, ExerciseSpec exercise) => [
  for (final entry in sets)
    if (entry is Map && matchesExercise(entry, exercise))
      Map<String, dynamic>.from(entry),
];

List<Map<String, dynamic>> previousFor(List history, ExerciseSpec exercise) {
  for (final workout in history.reversed) {
    if (workout is! Map || workout['sets'] is! List) continue;
    final matches = setsFor(workout['sets'], exercise);
    if (matches.isNotEmpty) return matches;
  }
  return [];
}

Map<String, dynamic> makeSet(
  ExerciseSpec exercise,
  double? load,
  int count,
) {
  final kg = load == null ? '' : numberLabel(load);
  return {
    'name': exercise.name,
    'unit': exercise.unit,
    'summary': exercise.weighted
        ? '$kg ${exercise.unit} × $count'
        : '$count ${exercise.unit == 'Seconds' ? 'sec' : 'reps'}',
    'kg': kg,
    'count': count.toString(),
  };
}

String numberLabel(num value) =>
    value == value.roundToDouble() ? value.toInt().toString() : value.toString();

double? recordedLoad(Map set) {
  final value = double.tryParse(set['kg'].toString());
  return value != null && value.isFinite && value >= 0 ? value : null;
}

int? recordedCount(Map set) {
  final value = int.tryParse(set['count'].toString());
  return value != null && value > 0 ? value : null;
}

// Compare like-for-like units: heavier load, fewer assistance kg, or more
// reps/seconds. Ties on load/assistance are broken by the higher count.
int compareSets(Map a, Map b, ExerciseSpec exercise) {
  final aCount = recordedCount(a) ?? 0;
  final bCount = recordedCount(b) ?? 0;
  if (!exercise.weighted) return aCount.compareTo(bCount);
  final aLoad = recordedLoad(a);
  final bLoad = recordedLoad(b);
  if (aLoad == null || bLoad == null) {
    return (aLoad != null ? 1 : 0).compareTo(bLoad != null ? 1 : 0);
  }
  final comparison = exercise.unit == 'Assistance (kg)'
      ? bLoad.compareTo(aLoad)
      : aLoad.compareTo(bLoad);
  return comparison == 0 ? aCount.compareTo(bCount) : comparison;
}

Map<String, dynamic>? bestSet(List history, ExerciseSpec exercise) {
  Map<String, dynamic>? best;
  for (final workout in history) {
    if (workout is! Map || workout['sets'] is! List) continue;
    for (final entry in setsFor(workout['sets'], exercise)) {
      if (recordedCount(entry) == null ||
          (exercise.weighted && recordedLoad(entry) == null)) continue;
      if (best == null || compareSets(entry, best, exercise) > 0) best = entry;
    }
  }
  return best;
}

// Volume is the logged load times reps. Per-hand loads stay per hand;
// bodyweight, timed and assisted movements are deliberately excluded.
double loggedVolume(List sets) {
  var total = 0.0;
  for (final entry in sets) {
    if (entry is! Map) continue;
    final unit = setUnit(entry);
    if (unit != 'kg' && unit != 'kg per hand') continue;
    final volume = (recordedLoad(entry) ?? 0) * (recordedCount(entry) ?? 0);
    if ((total + volume).isFinite) total += volume;
  }
  return total;
}

int? elapsedSeconds(Map workout, DateTime now) {
  final start = DateTime.tryParse(workout['startedAt'].toString());
  if (start == null) return null;
  final elapsed = now.difference(start).inSeconds;
  return elapsed < 0 ? 0 : elapsed;
}

int restRemaining(Map workout, DateTime now) {
  final until = DateTime.tryParse(workout['restUntil'].toString());
  if (until == null) return 0;
  final remaining = until.difference(now).inMilliseconds;
  return remaining <= 0 ? 0 : (remaining / 1000).ceil();
}

String clockLabel(int seconds) {
  final minutes = seconds ~/ 60;
  return '${minutes.toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
}

String exerciseSummary(Map set) =>
    set['summary']?.toString() ?? '${set['kg']} × ${set['count']}';
