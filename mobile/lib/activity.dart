import 'package:flutter/services.dart';
import 'fuel.dart' show dayKey, dayOnly;

const activityChannel = MethodChannel('dev.akshay.apex/activity');
const activityTypes = ['Walk', 'Run', 'Cycle', 'Sport', 'Swim', 'Yoga', 'Other'];

class ActivityEntry {
  final String type;
  final int minutes;
  final double? km;
  const ActivityEntry(this.type, this.minutes, this.km);
  factory ActivityEntry.fromJson(Map m) =>
      ActivityEntry(m['type'] as String, m['minutes'] as int, (m['km'] as num?)?.toDouble());
  Map<String, dynamic> toJson() => {
    'type': type, 'minutes': minutes, if (km != null) 'km': km,
  };
}

class ActivityDay {
  final int? manualSteps, importedSteps, importedAt;
  final List<ActivityEntry> entries;
  const ActivityDay(this.manualSteps, this.importedSteps, this.importedAt, this.entries);
  factory ActivityDay.fromJson(Map? m) => ActivityDay(
    m?['manualSteps'] as int?, m?['importedSteps'] as int?, m?['importedAt'] as int?,
    [for (final e in (m?['entries'] as List? ?? [])) ActivityEntry.fromJson(e as Map)],
  );
  int? get steps => manualSteps ?? importedSteps;
  bool get isManual => manualSteps != null;
  int get loggedMinutes => entries.fold(0, (n, e) => n + e.minutes);
  double? distance(double? stepLengthCm) =>
      steps == null || stepLengthCm == null ? null : steps! * stepLengthCm / 100000;
  Map<String, dynamic> toJson() => {
    if (manualSteps != null) 'manualSteps': manualSteps,
    if (importedSteps != null) 'importedSteps': importedSteps,
    if (importedAt != null) 'importedAt': importedAt,
    if (entries.isNotEmpty) 'entries': entries.map((e) => e.toJson()).toList(),
  };
}

class ActivityStore {
  final Map<String, dynamic> data;
  const ActivityStore(this.data);
  Map? get _read => data['activity'] as Map?;
  Map get _write => (data['activity'] ??= <String, dynamic>{}) as Map;
  bool get enabled => _read?['enabled'] == true;
  int get revision => _read?['revision'] as int? ?? 0;
  int? get goal => _read?['goal'] as int?;
  double? get stepLengthCm => (_read?['stepLengthCm'] as num?)?.toDouble();
  void setEnabled(bool enabled) {
    final next = revision + 1;
    _write['enabled'] = enabled;
    _write['revision'] = next;
  }
  void setPreferences(int? goal, double? length) {
    if (goal == null) _write.remove('goal'); else _write['goal'] = goal;
    if (length == null) _write.remove('stepLengthCm'); else _write['stepLengthCm'] = length;
  }
  ActivityDay day(DateTime date) =>
      ActivityDay.fromJson((_read?['days'] as Map?)?[dayKey(date)] as Map?);
  void _put(DateTime date, ActivityDay value) {
    final days = (_write['days'] ??= <String, dynamic>{}) as Map;
    final json = value.toJson();
    if (json.isEmpty) days.remove(dayKey(date)); else days[dayKey(date)] = json;
  }
  void setManual(DateTime date, int? steps) {
    final current = day(date);
    _put(date, ActivityDay(steps, current.importedSteps, current.importedAt, current.entries));
  }
  bool setImported(DateTime date, int? steps, DateTime now) {
    final current = day(date);
    if (steps == null && current.importedSteps == null) return false;
    _put(date, ActivityDay(current.manualSteps, steps,
      steps == null ? null : now.millisecondsSinceEpoch, current.entries));
    return true;
  }
  void addEntry(DateTime date, ActivityEntry entry) {
    final current = day(date);
    current.entries.add(entry);
    _put(date, current);
  }
  void editEntry(DateTime date, int index, ActivityEntry entry) {
    final current = day(date);
    current.entries[index] = entry;
    _put(date, current);
  }
  void removeEntry(DateTime date, int index) {
    final current = day(date);
    current.entries.removeAt(index);
    _put(date, current);
  }
  /// Stop local imports and erase just imported daily step snapshots.
  /// Manual steps, preferences and manually logged sessions are preserved.
  void disconnectAndClear() {
    setEnabled(false);
    final days = _read?['days'] as Map?;
    if (days == null) return;
    for (final key in days.keys.toList()) {
      final date = DateTime.tryParse(key.toString());
      if (date == null) continue;
      final current = day(date);
      _put(date, ActivityDay(current.manualSteps, null, null, current.entries));
    }
  }
}

List<DateTime> recentActivityDates(DateTime now) {
  final today = dayOnly(now);
  return [for (var n = 6; n >= 0; n--) DateTime(today.year, today.month, today.day - n)];
}
(DateTime, DateTime) activityWindow(DateTime date, DateTime now) {
  final start = dayOnly(date);
  final midnight = DateTime(date.year, date.month, date.day + 1);
  return (start, now.isBefore(midnight) ? now : midnight);
}

class ActivityImport {
  final bool changed;
  final String status;
  const ActivityImport(this.changed, this.status);
}

/// Re-read deduplicated daily aggregates instead of summing sync results.
/// No records are treated as missing, never as zero steps. A user's manual
/// total takes precedence without modifying the underlying Health Connect data.
Future<ActivityImport> importActivity(ActivityStore store, DateTime now) async {
  if (!store.enabled) return const ActivityImport(false, 'Automatic sync is off.');
  final revision = store.revision;
  var changed = false;
  var found = false;
  var failed = false;
  try {
    final info = await activityChannel.invokeMapMethod<String, dynamic>('stepsStatus');
    if (info?['available'] != true) {
      return const ActivityImport(false, 'Health Connect is unavailable. Manual logging still works.');
    }
    if (info?['granted'] != true) {
      return const ActivityImport(false, 'Grant Steps access in Health Connect to sync.');
    }
    for (final date in recentActivityDates(now)) {
      if (!store.enabled || store.revision != revision) break;
      final (start, end) = activityWindow(date, now);
      if (!start.isBefore(end)) continue;
      try {
        final count = await activityChannel.invokeMethod<int>('readSteps', {
          'start': start.millisecondsSinceEpoch, 'end': end.millisecondsSinceEpoch,
        });
        if (!store.enabled || store.revision != revision) break;
        if (count != null && count < 0) { failed = true; continue; }
        if (count != null) found = true;
        if (store.setImported(date, count, now)) changed = true;
      } catch (_) {
        failed = true;
      }
    }
    final builtIn = info?['phoneSteps'] == true;
    return ActivityImport(changed, failed
      ? 'Some totals could not sync. Previously saved values are retained.'
      : found ? 'Health Connect totals updated.'
      : builtIn ? 'No step records yet. Walk with your phone, then refresh later.'
      : 'No step records. Built-in phone counting may require a system update or another step source.');
  } catch (_) {
    return ActivityImport(changed, 'Health Connect could not be read. Manual logging still works.');
  }
}
