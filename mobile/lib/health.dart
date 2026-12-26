import 'package:flutter/services.dart';
import 'fuel.dart' show dayKey, dayOnly;

const healthChannel = MethodChannel('dev.akshay.apex/health');

String sleepDuration(int minutes) => '${minutes ~/ 60}h ${(minutes % 60).toString().padLeft(2, '0')}m';
String clockLabel(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

class SleepSchedule {
  final int bed, wake;
  const SleepSchedule(this.bed, this.wake);
  Map<String, dynamic> toJson() => {'bed': bed, 'wake': wake};
  factory SleepSchedule.fromJson(Map? m) =>
      SleepSchedule(m?['bed'] as int? ?? 23 * 60, m?['wake'] as int? ?? 8 * 60);
  /// Diary date is the local calendar day on which the sleep window ends.
  (DateTime, DateTime) window(DateTime date) {
    final end = DateTime(date.year, date.month, date.day, wake ~/ 60, wake % 60);
    final start = DateTime(date.year, date.month, date.day - (bed >= wake ? 1 : 0),
      bed ~/ 60, bed % 60);
    return (start, end);
  }
}

class ScreenEvent {
  final int at;
  final String type;
  const ScreenEvent(this.at, this.type);
  factory ScreenEvent.fromJson(Map m) => ScreenEvent((m['at'] as num).toInt(), m['type'] as String);
}

class PhoneEstimate {
  final int start, end, inactiveMs;
  const PhoneEstimate(this.start, this.end, this.inactiveMs);
  int get minutes => inactiveMs ~/ Duration.millisecondsPerMinute;
  int get windowMinutes => (end - start) ~/ Duration.millisecondsPerMinute;
  factory PhoneEstimate.fromJson(Map m) => PhoneEstimate(
    (m['start'] as num).toInt(), (m['end'] as num).toInt(), (m['inactiveMs'] as num).toInt());
  Map<String, dynamic> toJson() => {'start': start, 'end': end, 'inactiveMs': inactiveMs};
}

/// Sum known non-interactive intervals, clipped to the sleep window.
/// Missing initial state, startup or shutdown gaps are not treated as sleep.
/// Incomplete coverage returns null rather than a misleading exact estimate.
PhoneEstimate? estimateScreenInactivity(
    int start, int end, Iterable<ScreenEvent> events) {
  if (end <= start) return null;
  final sorted = events.toList()..sort((a, b) => a.at.compareTo(b.at));
  String? state;
  var cursor = start;
  var covered = 0;
  var inactive = 0;
  void account(int until) {
    final delta = until - cursor;
    if (state != null) {
      covered += delta;
      if (state == 'off') inactive += delta;
    }
    cursor = until;
  }
  for (final event in sorted) {
    if (event.at >= end) break;
    if (event.type != 'on' && event.type != 'off' && event.type != 'reset') continue;
    if (event.at >= start) account(event.at);
    state = event.type == 'reset' ? null : event.type;
  }
  account(end);
  return covered == end - start ? PhoneEstimate(start, end, inactive) : null;
}

class RecoveryCheck {
  final int energy, soreness, rested;
  const RecoveryCheck(this.energy, this.soreness, this.rested);
  factory RecoveryCheck.fromJson(Map m) => RecoveryCheck(
    m['energy'] as int, m['soreness'] as int, m['rested'] as int);
  Map<String, dynamic> toJson() => {'energy': energy, 'soreness': soreness, 'rested': rested};
}

class HealthDay {
  final int? manualMinutes;
  final PhoneEstimate? estimate;
  final RecoveryCheck? recovery;
  const HealthDay(this.manualMinutes, this.estimate, this.recovery);
  int? get sleepMinutes => manualMinutes ?? estimate?.minutes;
  bool get isManual => manualMinutes != null;
  factory HealthDay.fromJson(Map? m) => HealthDay(
    m?['manualMinutes'] as int?,
    m?['estimate'] is Map ? PhoneEstimate.fromJson(m!['estimate'] as Map) : null,
    m?['recovery'] is Map ? RecoveryCheck.fromJson(m!['recovery'] as Map) : null,
  );
  Map<String, dynamic> toJson() => {
    if (manualMinutes != null) 'manualMinutes': manualMinutes,
    if (estimate != null) 'estimate': estimate!.toJson(),
    if (recovery != null) 'recovery': recovery!.toJson(),
  };
}

class HealthStore {
  final Map<String, dynamic> data;
  const HealthStore(this.data);
  Map? get _read => data['health'] as Map?;
  Map get _write => (data['health'] ??= <String, dynamic>{}) as Map;
  SleepSchedule get schedule => SleepSchedule.fromJson(_read?['schedule'] as Map?);
  bool get automatic => _read?['automatic'] == true;
  int? get enabledSince => _read?['enabledSince'] as int?;
  void setSchedule(SleepSchedule schedule, DateTime now) {
    _write['schedule'] = schedule.toJson();
    if (automatic) _write['enabledSince'] = now.millisecondsSinceEpoch;
  }
  void setAutomatic(bool enabled, DateTime now) {
    _write['automatic'] = enabled;
    if (enabled) _write['enabledSince'] = now.millisecondsSinceEpoch;
    else _write.remove('enabledSince');
  }
  HealthDay day(DateTime date) => HealthDay.fromJson(
    (_read?['days'] as Map?)?[dayKey(date)] as Map?);
  bool estimateDismissed(DateTime date) =>
      (_read?['dismissed'] as List?)?.contains(dayKey(date)) ?? false;
  void _put(DateTime date, HealthDay value) {
    final days = (_write['days'] ??= <String, dynamic>{}) as Map;
    final json = value.toJson();
    if (json.isEmpty) days.remove(dayKey(date));
    else days[dayKey(date)] = json;
  }
  void setManual(DateTime date, int? minutes) {
    final current = day(date);
    _put(date, HealthDay(minutes, current.estimate, current.recovery));
  }
  void setEstimate(DateTime date, PhoneEstimate estimate) {
    final current = day(date);
    _put(date, HealthDay(current.manualMinutes, estimate, current.recovery));
  }
  void deleteEstimate(DateTime date) {
    final current = day(date);
    _put(date, HealthDay(current.manualMinutes, null, current.recovery));
    final dismissed = (_write['dismissed'] ??= <String>[]) as List;
    if (!dismissed.contains(dayKey(date))) dismissed.add(dayKey(date));
  }
  void setRecovery(DateTime date, RecoveryCheck? recovery) {
    final current = day(date);
    _put(date, HealthDay(current.manualMinutes, current.estimate, recovery));
  }

  /// Only completed windows after explicit opt-in/current schedule change.
  /// Android retains screen history for only a few days.
  List<DateTime> pendingDates(DateTime now) {
    if (!automatic || enabledSince == null) return [];
    final today = dayOnly(now);
    final dates = <DateTime>[];
    for (var i = 2; i >= 0; i--) {
      final date = DateTime(today.year, today.month, today.day - i);
      final (start, end) = schedule.window(date);
      if (start.isBefore(end) && end.isBefore(now.add(const Duration(milliseconds: 1))) &&
          start.millisecondsSinceEpoch >= enabledSince! &&
          day(date).estimate == null && !estimateDismissed(date)) dates.add(date);
    }
    return dates;
  }
}

class HealthImport {
  final int added;
  final String status;
  const HealthImport(this.added, this.status);
}

/// Pull Android events on launch/resume or explicit refresh. No background
/// service, no package names, and only the aggregate estimate is persisted.
Future<HealthImport> importPhoneSleep(HealthStore store, DateTime now) async {
  if (!store.automatic) return const HealthImport(0, 'Automatic estimates are off.');
  final since = store.enabledSince;
  var added = 0;
  try {
    final access = await healthChannel.invokeMethod<String>('usageAccess');
    if (access == 'unsupported') return const HealthImport(0, 'Automatic estimates require Android 9 or later.');
    if (access != 'granted') return const HealthImport(0, 'Allow Usage access in Android settings to estimate sleep.');
    final dates = store.pendingDates(now);
    if (dates.isEmpty) return const HealthImport(0, 'No new completed sleep windows yet.');
    var missing = false;
    for (final date in dates) {
      if (!store.automatic || store.enabledSince != since) break;
      final (start, end) = store.schedule.window(date);
      final raw = await healthChannel.invokeListMethod<dynamic>('screenEvents', {
        'start': start.subtract(const Duration(hours: 24)).millisecondsSinceEpoch,
        'end': end.millisecondsSinceEpoch,
      });
      if (!store.automatic || store.enabledSince != since) break;
      if (store.estimateDismissed(date) || store.day(date).estimate != null) continue;
      final estimate = estimateScreenInactivity(
        start.millisecondsSinceEpoch, end.millisecondsSinceEpoch,
        (raw ?? []).map((e) => ScreenEvent.fromJson(e as Map)),
      );
      if (estimate == null) { missing = true; continue; }
      store.setEstimate(date, estimate);
      added++;
    }
    return HealthImport(added, missing
      ? 'Some nights have incomplete phone history. Log them manually.'
      : added > 0 ? 'Phone sleep estimates updated.' : 'No new estimates.');
  } catch (_) {
    return HealthImport(added, 'Phone history is unavailable. Manual logging still works.');
  }
}
