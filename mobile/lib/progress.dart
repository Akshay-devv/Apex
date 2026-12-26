import 'package:apex/activity.dart';
import 'package:apex/fuel.dart';
import 'package:apex/health.dart' show HealthStore;
import 'package:apex/training.dart';

class ProgressStore {
  final Map<String, dynamic> data;
  const ProgressStore(this.data);
  Map? get _read => data['progress'] as Map?;
  Map get _write => (data['progress'] ??= <String, dynamic>{}) as Map;
  double? weight(DateTime date) => ((_read?['weights'] as Map?)?[dayKey(date)] as num?)?.toDouble();
  void setWeight(DateTime date, double? kg) {
    final weights = (_write['weights'] ??= <String, dynamic>{}) as Map;
    if (kg == null) weights.remove(dayKey(date)); else weights[dayKey(date)] = kg;
  }
  double? latestWeight(DateTime now) {
    final weights = _read?['weights'] as Map?;
    if (weights == null) return null;
    final keys = weights.keys.whereType<String>().where((k) => k.compareTo(dayKey(now)) <= 0).toList()..sort();
    return keys.isEmpty ? null : (weights[keys.last] as num).toDouble();
  }
}

/// Prefer the saved local completion date to avoid shifting old workouts when
/// the phone's timezone changes. Fall back to the UTC timestamp if necessary.
DateTime? workoutDay(Map workout) {
  final parts = workout['date']?.toString().split('/');
  if (parts != null && parts.length == 3) {
    final d = int.tryParse(parts[0]), m = int.tryParse(parts[1]), y = int.tryParse(parts[2]);
    if (d != null && m != null && y != null && y >= 1900 && y <= 9999) {
      final date = DateTime(y, m, d);
      if (date.year == y && date.month == m && date.day == d) return date;
    }
  }
  final timestamp = DateTime.tryParse(workout['completedAt']?.toString() ?? '');
  return timestamp == null ? null : dayOnly(timestamp.toLocal());
}

enum ProgressMetric {
  weight('Body weight', 'kg'),
  workouts('Workouts', 'sessions'),
  sets('Logged sets', 'sets'),
  volume('Logged load volume', 'kg·reps'),
  energy('Energy logged', 'kcal'),
  protein('Protein logged', 'g'),
  carbs('Carbohydrates logged', 'g'),
  fat('Fat logged', 'g'),
  water('Water logged', 'mL'),
  sleep('Sleep duration', 'h'),
  recovery('Energy check-in', '/5'),
  soreness('Muscle soreness', '/5'),
  rested('Feeling rested', '/5'),
  steps('Steps', 'steps'),
  activity('Activity logged', 'min');
  final String label, unit;
  const ProgressMetric(this.label, this.unit);
  bool get training => this == workouts || this == sets || this == volume;
}

class ProgressPoint {
  final DateTime date;
  final double? value;
  final String? source;
  const ProgressPoint(this.date, this.value, {this.source});
}

class ProgressSeries {
  final ProgressMetric metric;
  final List<ProgressPoint> points;
  const ProgressSeries(this.metric, this.points);
  List<ProgressPoint> get recorded => points.where((p) => p.value != null).toList();
  int get count => recorded.length;
  double? get total {
    final values = recorded;
    return values.isEmpty ? null : values.fold<double>(0.0, (n, p) => n + p.value!);
  }
  double? get average => count == 0 ? null : total! / count;
  double? get change => count < 2 ? null : recorded.last.value! - recorded.first.value!;
}

class ProgressReport {
  final Map<String, dynamic> data;
  final List<DateTime> dates;
  final Map<String, List<Map>> _byDay = {};
  ProgressReport(this.data, DateTime end, int range)
      : dates = [for (var i = range - 1; i >= 0; i--)
          DateTime(end.year, end.month, end.day - i)] {
    for (final workout in (data['history'] as List? ?? [])) {
      if (workout is! Map || workout['sets'] is! List) continue;
      final date = workoutDay(workout);
      if (date != null) (_byDay[dayKey(date)] ??= []).add(workout);
    }
  }
  ProgressSeries series(ProgressMetric metric) => ProgressSeries(metric, [
    for (final date in dates) _point(metric, date),
  ]);
  ProgressPoint _point(ProgressMetric metric, DateTime date) {
    final fuel = FuelStore(data).day(date);
    final health = HealthStore(data).day(date);
    final activity = ActivityStore(data).day(date);
    final workouts = _byDay[dayKey(date)] ?? [];
    double? value;
    String? source;
    switch (metric) {
      case ProgressMetric.weight:
        value = ProgressStore(data).weight(date);
      case ProgressMetric.workouts:
        value = workouts.length.toDouble();
      case ProgressMetric.sets:
        value = workouts.fold<double>(0.0, (n, w) => n + (w['sets'] as List).length);
      case ProgressMetric.volume:
        value = workouts.fold<double>(0.0, (n, w) => n + loggedVolume(w['sets'] as List));
      case ProgressMetric.energy:
        value = fuel.entries.isEmpty ? null : fuel.total.energy;
      case ProgressMetric.protein:
        value = fuel.entries.isEmpty ? null : fuel.total.protein;
      case ProgressMetric.carbs:
        value = fuel.entries.isEmpty ? null : fuel.total.carbs;
      case ProgressMetric.fat:
        value = fuel.entries.isEmpty ? null : fuel.total.fat;
      case ProgressMetric.water:
        value = fuel.water.isEmpty ? null : fuel.waterTotal;
      case ProgressMetric.sleep:
        value = health.sleepMinutes == null ? null : health.sleepMinutes! / 60;
        if (value != null) source = health.isManual ? 'Manual' : 'Phone estimate';
      case ProgressMetric.recovery:
        value = health.recovery?.energy.toDouble();
      case ProgressMetric.soreness:
        value = health.recovery?.soreness.toDouble();
      case ProgressMetric.rested:
        value = health.recovery?.rested.toDouble();
      case ProgressMetric.steps:
        value = activity.steps?.toDouble();
        if (value != null) source = activity.isManual ? 'Manual' : 'Health Connect';
      case ProgressMetric.activity:
        value = activity.entries.isEmpty ? null : activity.loggedMinutes.toDouble();
    }
    return ProgressPoint(date, value, source: source);
  }
}
