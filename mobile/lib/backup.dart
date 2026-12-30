import 'dart:convert';
import 'package:flutter/services.dart';
import 'fuel.dart' show dayKey, mealNames, nutrientKeys;
import 'training.dart' show exerciseUnits;
import 'activity.dart' show activityTypes;

const backupChannel = MethodChannel('dev.akshay.apex/backup');
const backupSchema = 1;
const maxBackupBytes = 16 * 1024 * 1024;

String encodeBackup(Map<String, dynamic> data, DateTime now) {
  validateState(data);
  final payload = jsonEncode({
    'format': 'apex-state', 'schema': backupSchema,
    'createdAt': now.toUtc().toIso8601String(), 'data': data,
  });
  if (utf8.encode(payload).length > maxBackupBytes) throw const FormatException('Backup exceeds the supported size.');
  return payload;
}

Map<String, dynamic> decodeBackup(String payload) {
  if (utf8.encode(payload).length > maxBackupBytes) throw const FormatException('Backup is too large.');
  final root = _map(jsonDecode(payload));
  if (root['format'] != 'apex-state' || root['schema'] != backupSchema) {
    throw const FormatException('This backup format is not supported.');
  }
  final data = _map(root['data']);
  validateState(data);
  return data;
}

Map<String, dynamic> _map(Object? value) {
  if (value is! Map<String, dynamic>) throw const FormatException('Invalid backup structure.');
  return value;
}
List _list(Object? value) {
  if (value is! List) throw const FormatException('Invalid backup list.');
  return value;
}
void _require(bool condition) {
  if (!condition) throw const FormatException('Invalid fitness data in backup.');
}
bool _number(Object? value, {bool positive = false}) =>
    value is num && value.isFinite && (positive ? value > 0 : value >= 0);
bool _int(Object? value, int lower, int upper) => value is int && value >= lower && value <= upper;
bool _text(Object? value) => value is String && value.trim().isNotEmpty;
bool _optionalBool(Map m, String key) => !m.containsKey(key) || m[key] is bool;
bool _date(Object? key) {
  if (key is! String) return false;
  final parsed = DateTime.tryParse(key);
  return parsed != null && parsed.year >= 1900 && dayKey(parsed) == key;
}
void _days(Map section, void Function(Map<String, dynamic>) check) {
  if (!section.containsKey('days')) return;
  for (final e in _map(section['days']).entries) {
    _require(_date(e.key));
    check(_map(e.value));
  }
}
void _food(Object? value) {
  final f = _map(value);
  _require(_text(f['name']) && ['g', 'mL', 'serving'].contains(f['unit']) &&
    _number(f['basis'], positive: true) && _text(f['source']));
  final n = _map(f['nutrients']);
  for (final key in nutrientKeys.take(4)) { _require(_number(n[key])); }
}
void _entry(Object? value) {
  final e = _map(value);
  _food(e['food']);
  _require(_number(e['amount'], positive: true) && mealNames.contains(e['meal']));
}
void _workout(Object? value, {bool active = false}) {
  final w = _map(value);
  _require(_text(w['title']));
  if (w['slot'] != null) _require(_int(w['slot'],1,7));
  final sets = _list(w['sets']);
  for (final entry in sets) {
    final e = _map(entry);
    _require(_text(e['name']) && (e['unit'] == null || exerciseUnits.contains(e['unit'])));
    final count = int.tryParse(e['count']?.toString() ?? '');
    _require(count != null && count > 0);
    if (e['kg'] != null && e['kg'] != '') {
      _require(_number(double.tryParse(e['kg'].toString())));
    }
    if (e['summary'] != null) _require(e['summary'] is String);
  }
  if (w['exercises'] != null) {
    for (final item in _list(w['exercises'])) { _exercise(item); }
  }
  if (active) {
    if (w['index'] != null) _require(_int(w['index'], 0, 1000000));
    if (w['restSeconds'] != null) _require([60, 90, 120, 180].contains(w['restSeconds']));
  }
  if (w['durationSeconds'] != null) _require(_int(w['durationSeconds'], 0, 100000000000));
}
void _exercise(Object? item) {
  if (item is String) { _require(_text(item)); return; }
  final e = _map(item);
  _require(_text(e['name']) && exerciseUnits.contains(e['unit']));
}

/// Validate the complete supported shape before replacing any live data.
/// Unknown extra fields are retained for forward-compatible additive metadata;
/// schema version must still match. No OS permissions are included.
void validateState(Map<String, dynamic> data) {
  _require(_text(data['name']));
  for (final key in ['height', 'weight']) {
    _require(data[key] is String && _number(double.tryParse(data[key]), positive: true));
  }
  if (data['dob'] != null) _require(_date(data['dob']));
  if (data['sex'] != null) _require(['Male', 'Female', 'Intersex'].contains(data['sex']));
  if (data['goal'] != null) _require([
    'Lean muscle gain', 'Muscle gain', 'Fat loss', 'Body recomposition',
    'Weight maintenance', 'Strength', 'Endurance', 'General fitness',
  ].contains(data['goal']));
  if (data['theme'] != null) _require(_int(data['theme'], 0, 2));
  for(final key in ['haptics','motion','suggest','widgetStats']){
    if(data.containsKey(key)) _require(data[key] is bool);
  }
  if(data.containsKey('trainingDays')) _require(_int(data['trainingDays'],2,6));
  if(data.containsKey('equipment')) _require(['Gym','Home dumbbells','Bodyweight'].contains(data['equipment']));
  if(data.containsKey('experience')) _require(['Beginner','Intermediate','Advanced'].contains(data['experience']));
  if(data.containsKey('widgetMetric')) _require(['Steps','Protein','Water','Sleep','Workouts'].contains(data['widgetMetric']));
  if(data.containsKey('widgetTheme')) _require(['Light','Dark'].contains(data['widgetTheme']));
  if(data.containsKey('milestones')){
    for(final raw in _list(data['milestones'])){
      final g=_map(raw);
      _require(_text(g['name'])&&_text(g['unit'])&&_number(g['target'],positive:true));
      _require(['Workouts','Training weeks','Exercise','Walking km','Activity minutes','Custom'].contains(g['kind']));
      if(g['kind']=='Exercise') _exercise(g['move']);
      if(g['date']!=null)_require(_date(g['date']));
      if(g['completed']!=null)_require(_date(g['completed']));
    }
  }
  if (data.containsKey('alerts')) {
    final alerts = _map(data['alerts']);
    for (final key in ['live','rest','train','water','bed','recap']) {
      if (alerts.containsKey(key)) _require(alerts[key] is bool);
      if (alerts.containsKey('${key}Time')) _require(_int(alerts['${key}Time'],0,1439));
    }
  }
  if (data.containsKey('history')) {
    for (final item in _list(data['history'])) { _workout(item); }
  }
  if (data['active'] != null) _workout(data['active'], active: true);
  if (data['programme'] != null) {
    for (final item in _list(data['programme'])) {
      final routine = _map(item);
      _require(_int(routine['day'], 1, 7) && _text(routine['title']));
      for (final e in _list(routine['exercises'])) { _exercise(e); }
    }
  }
  if (data.containsKey('fuel')) {
    final f = _map(data['fuel']);
    if (f.containsKey('foods')) { for (final food in _list(f['foods'])) { _food(food); } }
    if (f.containsKey('meals')) {
      for (final item in _list(f['meals'])) {
        final m = _map(item);
        _require(_text(m['name']));
        for (final e in _list(m['entries'])) { _entry(e); }
      }
    }
    if (f.containsKey('targets')) {
      for (final e in _map(f['targets']).entries) {
        _require(nutrientKeys.contains(e.key) && _number(e.value, positive: true));
      }
    }
    _days(f, (d) {
      if (d.containsKey('entries')) { for (final item in _list(d['entries'])) { _entry(item); } }
      if (d.containsKey('water')) {
        for (final value in _list(d['water'])) { _require(_number(value, positive: true)); }
      }
    });
  }
  if (data.containsKey('health')) {
    final h = _map(data['health']);
    _require(_optionalBool(h, 'automatic'));
    if (h['enabledSince'] != null) _require(h['enabledSince'] is int);
    if (h['schedule'] != null) {
      final s = _map(h['schedule']);
      _require(_int(s['bed'], 0, 1439) && _int(s['wake'], 0, 1439) && s['bed'] != s['wake']);
    }
    if (h['dismissed'] != null) {
      for (final date in _list(h['dismissed'])) { _require(_date(date)); }
    }
    _days(h, (d) {
      if (d['manualMinutes'] != null) _require(_int(d['manualMinutes'], 0, 1440));
      if (d['estimate'] != null) {
        final e = _map(d['estimate']);
        _require(e['start'] is int && e['end'] is int && e['inactiveMs'] is int &&
          e['start'] >= 0 && e['end'] > e['start'] && e['inactiveMs'] >= 0 &&
          e['inactiveMs'] <= e['end'] - e['start'] && e['end'] - e['start'] <= 26 * 3600000);
      }
      if (d['recovery'] != null) {
        final r = _map(d['recovery']);
        for (final key in ['energy', 'soreness', 'rested']) { _require(_int(r[key], 1, 5)); }
      }
    });
  }
  if (data.containsKey('activity')) {
    final a = _map(data['activity']);
    _require(_optionalBool(a, 'enabled'));
    if (a['revision'] != null) _require(_int(a['revision'], 0, 1000000000));
    if (a['goal'] != null) _require(_int(a['goal'], 1, 1000000));
    if (a['stepLengthCm'] != null) _require(_number(a['stepLengthCm'], positive: true) && a['stepLengthCm'] <= 300);
    _days(a, (d) {
      for (final key in ['manualSteps', 'importedSteps', 'importedAt']) {
        if (d[key] != null) _require(_int(d[key], 0, 999999999999999));
      }
      if (d['entries'] != null) {
        for (final item in _list(d['entries'])) {
          final e = _map(item);
          _require(activityTypes.contains(e['type']) && _int(e['minutes'], 1, 1440));
          if (e['km'] != null) _require(_number(e['km'], positive: true));
        }
      }
    });
  }
  if (data.containsKey('progress')) {
    final p = _map(data['progress']);
    if (p.containsKey('weights')) {
      for (final e in _map(p['weights']).entries) {
        _require(_date(e.key) && _number(e.value, positive: true) && (e.value as num) <= 1000);
      }
    }
  }
}

/// Imported sensor snapshots persist, but opt-in flags must be explicitly
/// enabled again on the restored installation.
Map<String, dynamic> prepareRestore(Map<String, dynamic> data) {
  validateState(data);
  final copy = jsonDecode(jsonEncode(data)) as Map<String, dynamic>;
  copy.remove('widgetStats');
  final health = copy['health'];
  if (health is Map) { health['automatic'] = false; health.remove('enabledSince'); }
  final activity = copy['activity'];
  if (activity is Map) { activity['enabled'] = false; activity['revision'] = (activity['revision'] as int? ?? 0) + 1; }
  return copy;
}
