import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'backup.dart';

typedef Journal = Map<String, dynamic>;

class CloudCopy {
  final int revision;
  final Journal data;
  CloudCopy(this.revision, this.data);
}

abstract interface class JournalBackend {
  Future<CloudCopy?> read();
  Future<int> upload(int revision, String mutation, Journal data);
}

abstract interface class JournalCache {
  Future<Journal?> read();
  Future<void> put(Journal envelope, {bool claimLegacy = false});
  Future<void> clear();
}

// Never replicate another device's permission choices.
Journal forServer(Journal source) {
  final copy = jsonDecode(jsonEncode(source)) as Journal;
  copy.remove('widgetStats');
  final health = copy['health'];
  if (health is Map) {
    health.remove('automatic');
    health.remove('enabledSince');
  }
  final activity = copy['activity'];
  if (activity is Map) {
    activity.remove('enabled');
    activity.remove('revision');
  }
  return copy;
}

enum SyncPhase { current, queued, syncing, offline, newer, conflict, blocked }

/// One account. The latest working snapshot subsumes earlier offline edits.
/// A previously attempted write is immutable until acknowledged, even across
/// process death, so a lost response can be replayed with the same id.
class JournalSync extends ChangeNotifier {
  final JournalBackend remote;
  final JournalCache disk;
  JournalSync(this.remote, this.disk);
  Journal _row = {'revision': 0, 'data': <String, dynamic>{}};
  bool _closed = false;
  bool _busy = false;
  int _saving = 0;
  Future<void> _tail = Future.value();
  Timer? _timer;
  SyncPhase phase = SyncPhase.current;
  CloudCopy? _other;
  int get revision => _row['revision'] as int;
  bool get pending => _row['dirty'] == true || _row['sending'] != null;
  bool get canExit => !_busy && _saving == 0 && !pending;
  bool get hasRemoteChange => _other != null;
  bool get busy => _busy || _saving > 0;
  Journal get snapshot => jsonDecode(jsonEncode(_row['data'])) as Journal;

  Future<T> _serial<T>(Future<T> Function() operation) {
    final result = _tail.then((_) => operation());
    _tail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  void _show(SyncPhase value) {
    if (_closed) return;
    phase = value;
    notifyListeners();
  }

  Future<void> _commit(Journal row, {bool claimLegacy = false}) async {
    await disk.put(row, claimLegacy: claimLegacy);
    _row = row;
  }

  // True when this installation already has a working copy.
  Future<bool> open() async {
    final saved = await disk.read();
    if (saved != null) {
      _row = saved;
      if (snapshot['name'] != null) validateState(snapshot);
      if (pending) _show(SyncPhase.queued);
      return true;
    }
    final copy = await remote.read();
    if (copy == null) return false;
    await _commit({'revision': copy.revision, 'data': prepareRestore(copy.data)});
    return true;
  }

  Future<void> save(String encoded, {bool claimLegacy = false}) {
    if (_closed) throw StateError('Session closed');
    final data = jsonDecode(encoded) as Journal;
    if (data['name'] == null) return Future.value(); // incomplete profile
    _saving++;
    return _serial(() async {
      try {
        await _commit({..._row, 'data': data, 'dirty': true}, claimLegacy: claimLegacy);
        _show(_other == null ? SyncPhase.queued : SyncPhase.conflict);
      } finally {
        _saving--;
        if (!_closed) notifyListeners();
      }
    });
  }

  void start() {
    _timer ??= Timer.periodic(const Duration(seconds: 30), (_) {
      if (pending || phase == SyncPhase.offline) unawaited(sync());
    });
    unawaited(sync());
  }

  Future<void> sync() async {
    if (_closed || _busy || _other != null) return;
    _busy = true;
    _show(SyncPhase.syncing);
    try {
      await _tail;
      if (!pending) {
        final other = await remote.read();
        if (_closed) return;
        if (other == null && revision > 0) throw StateError('Missing cloud journal');
        if (other != null && other.revision != revision) {
          validateState(other.data);
          _other = other;
          _show(pending ? SyncPhase.conflict : SyncPhase.newer);
          return;
        }
      }
      while (!_closed && pending) {
        final sending = await _serial(() async {
          if (_row['sending'] == null) {
            final payload = forServer(_row['data'] as Journal);
            validateState(payload);
            final attempt = {'id': const Uuid().v4(), 'data': payload};
            await _commit({..._row, 'sending': attempt, 'dirty': false});
          }
          return _row['sending'] as Journal;
        });
        if (_closed) return;
        final next = await remote.upload(revision, sending['id'], sending['data']);
        if (_closed) return;
        if (next == -1) {
          final other = await remote.read();
          if (other == null) throw StateError('Missing cloud journal');
          validateState(other.data);
          _other = other;
          _show(SyncPhase.conflict);
          return;
        }
        if (next != revision + 1) throw StateError('Unexpected revision');
        await _serial(() => _commit({..._row, 'revision': next}..remove('sending')));
      }
      _show(SyncPhase.current);
    } on FormatException {
      _show(SyncPhase.blocked);
    } catch (_) {
      _show(SyncPhase.offline);
    } finally {
      _busy = false;
      if (!_closed) notifyListeners();
    }
  }

  /// Called only after explicit confirmation. The UI first offers encrypted
  /// export of the version being replaced. Writes still use compare-and-swap.
  Future<void> resolve({required bool useCloud}) async {
    if (busy || _closed) throw StateError('Finish saving first');
    final other = _other!;
    _busy = true;
    try {
      final row = <String, dynamic>{
        'revision': other.revision,
        'data': useCloud ? prepareRestore(other.data) : snapshot,
        'dirty': !useCloud,
      };
      await _serial(() => _commit(row));
      _other = null;
      _show(useCloud ? SyncPhase.current : SyncPhase.queued);
    } finally {
      _busy = false;
      if (!_closed) notifyListeners();
    }
    if (!useCloud) unawaited(sync());
  }

  Journal get otherData => prepareRestore(_other!.data);

  @override
  void dispose() {
    _closed = true;
    _timer?.cancel();
    super.dispose();
  }
}
