import 'progress.dart';
import 'training.dart';

const primaryGroups = {
  'Chest': ['Incline dumbbell press','Flat bench press','Cable fly','Incline machine press','Pec deck','Dumbbell bench press','Push-up','Dip'],
  'Back': ['Assisted pull-up','Lat pulldown','Cable lat pulldown','Chest-supported row','Seated cable row','Cable row','Shrug','Pull-up','Chin-up','Barbell row'],
  'Shoulders': ['Shoulder press','Cable lateral raise','Lateral raise','Reverse pec deck','Face pull'],
  'Biceps': ['Hammer curl','Incline curl','Preacher curl','Reverse curl'],
  'Triceps': ['Triceps pushdown','Overhead extension'],
  'Quads': ['Goblet squat','Leg press','Leg extension','Bulgarian split squat','Bodyweight squat','Barbell squat'],
  'Hamstrings': ['Dumbbell Romanian deadlift','Leg curl'],
  'Glutes': ['Hip thrust','Deadlift'],
  'Calves': ['Calf raise'],
  'Core': ['Cable crunch','Hanging knee raise','Reverse crunch','Plank','Side plank','Leg raise'],
  'Grip': ['Dead hang'],
};
final _groups = {for (final entry in primaryGroups.entries)
  for (final name in entry.value) name.toLowerCase(): entry.key};

class StrengthLog {
  final exercises = <String,ExerciseSpec>{};
  final counts = <String,int>{};
  final sessions = <Map>[];
  StrengthLog(List history, DateTime first, DateTime last) {
    for (final w in history.whereType<Map>()) {
      final day = workoutDay(w);
      if (day == null || day.isBefore(first) || day.isAfter(last) || w['sets'] is! List) continue;
      sessions.add(w);
      for (final e in (w['sets'] as List).whereType<Map>()) {
        final move = ExerciseSpec(e['name'].toString(),setUnit(e));
        exercises[move.key] = move;
        final group = _groups[move.name.trim().toLowerCase()] ?? 'Other';
        counts[group] = (counts[group] ?? 0) + 1;
      }
    }
    sessions.sort((a,b) => workoutDay(a)!.compareTo(workoutDay(b)!));
  }
  List<(DateTime,Map)> records(ExerciseSpec move) => [
    for (final w in sessions)
      if (bestSet([w],move) case final best?) (workoutDay(w)!,best),
  ];
}
