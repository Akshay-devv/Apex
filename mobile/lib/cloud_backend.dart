import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'cloud_sync.dart';

const stateChannel = MethodChannel('dev.akshay.apex/state');
const projectUrl = String.fromEnvironment('SUPABASE_URL');
const publicKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
const redirect = 'dev.akshay.apex://login-callback/';
bool get configured {
  final uri = Uri.tryParse(projectUrl);
  return uri != null && uri.scheme == 'https' && uri.host.endsWith('.supabase.co')
      && publicKey.startsWith('sb_publishable_');
}

class SessionVault extends LocalStorage {
  final _vault = const FlutterSecureStorage();
  String get key => 'apex.auth.${Uri.parse(projectUrl).host}';
  @override
  Future<void> initialize() async {}
  @override
  Future<String?> accessToken() => _vault.read(key: key);
  @override
  Future<bool> hasAccessToken() => _vault.containsKey(key: key);
  @override
  Future<void> persistSession(String value) => _vault.write(key: key, value: value);
  @override
  Future<void> removePersistedSession() => _vault.delete(key: key);
}

class SupabaseJournal implements JournalBackend {
  final SupabaseClient client;
  final String owner;
  SupabaseJournal(this.client, this.owner);
  void _check() {
    if (client.auth.currentSession?.user.id != owner) {
      throw StateError('Account changed');
    }
  }

  @override
  Future<CloudCopy?> read() async {
    _check();
    final record = await client.from('apex_journals').select('revision,journal')
        .eq('owner_id', owner).maybeSingle().timeout(const Duration(seconds: 10));
    _check();
    return record == null ? null : CloudCopy(record['revision'], record['journal']);
  }

  @override
  Future<int> upload(int revision, String mutation, Journal data) async {
    _check();
    final result = await client.rpc('apex_save', params: {
      'p_owner': owner, 'p_base': revision, 'p_mutation': mutation, 'p_journal': data,
    }).timeout(const Duration(seconds: 15));
    _check();
    return result as int;
  }
}

class DeviceCache implements JournalCache {
  final String key;
  DeviceCache(String owner) : key = '${Uri.parse(projectUrl).host}/$owner';

  @override
  Future<Journal?> read() async {
    final raw = await stateChannel.invokeMethod<String>('cacheRead', key);
    return raw == null ? null : jsonDecode(raw) as Journal;
  }

  @override
  Future<void> put(Journal envelope, {bool claimLegacy = false}) =>
      stateChannel.invokeMethod<void>('cacheWrite', {
        'account': key, 'payload': jsonEncode(envelope), 'claim': claimLegacy,
      });

  @override
  Future<void> clear() => stateChannel.invokeMethod<void>('cacheClear', key);
}
