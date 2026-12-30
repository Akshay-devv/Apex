import 'dart:async';
import 'dart:convert';
import 'package:apex/cloud_sync.dart';
import 'package:apex/cloud_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Journal profile(String name) => {'name': name, 'height': '183', 'weight': '75'};
class Cache implements JournalCache {
  Journal? row;
  bool broken = false;
  bool migrated = false;
  @override
  Future<Journal?> read() async => row;
  @override
  Future<void> put(Journal envelope, {bool claimLegacy = false}) async {
    if (broken) throw StateError('disk');
    row = jsonDecode(jsonEncode(envelope));
    if (claimLegacy) migrated = true;
  }
  @override
  Future<void> clear() async { row = null; }
}

class Server implements JournalBackend {
  CloudCopy? row;
  String? last;
  bool offline = false, loseResponse = false;
  Completer<void>? hold;
  final started = Completer<void>();
  @override
  Future<CloudCopy?> read() async {
    if (offline) throw StateError('offline');
    return row;
  }
  @override
  Future<int> upload(int revision, String mutation, Journal data) async {
    if (!started.isCompleted) started.complete();
    await hold?.future;
    if (offline) throw StateError('offline');
    if (last == mutation) return row!.revision;
    if ((row?.revision ?? 0) != revision) return -1;
    row = CloudCopy(revision + 1, data);
    last = mutation;
    if (loseResponse) { loseResponse = false; throw StateError('timeout'); }
    return revision + 1;
  }
}

void main() {
  late Cache cache;
  late Server api;
  late JournalSync sync;
  setUp(() {
    cache = Cache();
    api = Server();
    sync = JournalSync(api, cache);
  });
  tearDown(() => sync.dispose());

  test('offline workout survives restart and retries without duplicate sets', () async {
    api.offline = true;
    final data = profile('A')..['active'] = {'title':'Pull A','sets':[
      {'name':'Row', 'count':10, 'kg':15}
    ]};
    await sync.save(jsonEncode(data));
    await sync.sync();
    expect(sync.canExit, isFalse);
    sync.dispose();
    sync = JournalSync(api, cache);
    expect(await sync.open(), true);
    expect(sync.snapshot, data);
    api.offline = false;
    await sync.sync();
    await sync.sync();
    expect(api.row!.data, data);
    expect(api.row!.revision, 1);
    expect(sync.canExit, true);
  });

  test('lost acknowledgment and subsequent change both survive restart', () async {
    api.loseResponse = true;
    await sync.save(jsonEncode(profile('first')));
    await sync.sync();
    await sync.save(jsonEncode(profile('second')));
    sync.dispose();
    sync = JournalSync(api, cache);
    await sync.open();
    await sync.sync();
    expect(api.row!.revision, 2);
    expect(api.row!.data['name'], 'second');
    expect(sync.pending, false);
  });

  test('an edit made during upload stays in the queue', () async {
    api.hold = Completer<void>();
    await sync.save(jsonEncode(profile('first')));
    final job = sync.sync();
    await api.started.future;
    await sync.save(jsonEncode(profile('second')));
    api.hold!.complete();
    await job;
    expect(api.row!.data['name'], 'second');
    expect(sync.revision, 2);
  });

  test('stale offline copy cannot silently replace a newer cloud journal', () async {
    await sync.save(jsonEncode(profile('phone')));
    api.row = CloudCopy(3, profile('cloud'));
    await sync.sync();
    expect(sync.phase, SyncPhase.conflict);
    expect(sync.snapshot['name'], 'phone');
    expect(sync.otherData['name'], 'cloud');
    expect(sync.canExit, false);
    await sync.resolve(useCloud: true);
    expect(sync.snapshot['name'], 'cloud');
    expect(sync.revision, 3);
  });

  test('new device retrieves journal without enabling sensor imports', () async {
    api.row = CloudCopy(1, profile('owner')..['health'] = {'automatic':true}
      ..['activity'] = {'enabled':true});
    expect(await sync.open(), true);
    expect(sync.snapshot['health']['automatic'], false);
    expect(sync.snapshot['activity']['enabled'], false);
    await sync.save(jsonEncode(sync.snapshot));
    await sync.sync();
    expect(api.row!.data['activity'].containsKey('enabled'), false);
    expect(api.row!.data['health'].containsKey('automatic'), false);
  });

  test('failed migration leaves device source untouched', () async {
    cache.broken = true;
    await expectLater(sync.save(jsonEncode(profile('A')), claimLegacy:true), throwsStateError);
    expect(cache.migrated, false);
    expect(sync.pending, false);
    cache.broken = false;
    await sync.save(jsonEncode(profile('A')), claimLegacy:true);
    expect(cache.migrated, true);
    expect(sync.pending, true);
  });

  test('setup never claims a V.0 journal or uploads partial forms automatically', () async {
    expect(await sync.open(), false);
    await sync.save('{"theme":1}');
    await sync.sync();
    expect(api.row, isNull);
    expect(cache.migrated, false);
  });

  testWidgets('missing configuration does not silently open a guest journal', (tester) async {
    await tester.pumpWidget(MaterialApp(home: CloudGate(null,
      (_, _, _, _, _) => const Text('Private journal'))));
    expect(find.textContaining('Cloud setup is missing'), findsOneWidget);
    expect(find.text('Private journal'), findsNothing);
  });
}
