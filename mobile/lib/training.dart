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
  if (move == 'Plank') return 'Seconds';
  if (['Hanging knee raise', 'Reverse crunch'].contains(move))
    return 'Reps only';
  if (move == 'Assisted pull-up') return 'Assistance (kg)';
  if ([
    'Incline dumbbell press',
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
