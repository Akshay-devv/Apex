import 'alerts.dart';
import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'apex_ui.dart';
import 'backup.dart';
import 'backup_ui.dart';
import 'cloud_backend.dart';
import 'cloud_sync.dart';

typedef SignedApp = Widget Function(Journal data, JournalSync sync, String email,
    String? suggestedName, Future<void> Function() signOut);

class CloudGate extends StatefulWidget {
  final SupabaseClient? client;
  final SignedApp app;
  const CloudGate(this.client, this.app, {super.key});
  @override
  State<CloudGate> createState() => _CloudGateState();
}

class _CloudGateState extends State<CloudGate> with WidgetsBindingObserver {
  StreamSubscription<AuthState>? subscription;
  JournalSync? sync;
  Journal? journal;
  String? owner;
  bool loading = false;
  bool migration = false;
  String? error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final client = widget.client;
    if (client == null) {
      error = configured ? 'Could not open secure sign-in. Restart APEX.'
          : 'Cloud setup is missing from this build. Ask the project owner for a configured APK.';
      return;
    }
    subscription = client.auth.onAuthStateChange.listen((event) {
      final id = event.session?.user.id;
      if (id != owner) unawaited(open(id));
    }, onError: (Object _) {
      if (mounted && journal == null) setState(() {
        error = 'Sign-in could not finish. Check your connection and try again.';
        loading = false;
      });
    });
    final user = client.auth.currentSession?.user;
    if (user != null) unawaited(open(user.id));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    subscription?.cancel();
    sync?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && journal != null) {
      unawaited(sync?.sync());
    }
  }

  Future<void> open(String? id) async {
    if (mounted && (id == null || id != owner)) unawaited(syncAlerts({}));
    if (!mounted) return;
    sync?.dispose();
    final session = id == null ? null : JournalSync(
      SupabaseJournal(widget.client!, id), DeviceCache(id),
    );
    setState(() {
      owner = id;
      sync = session;
      journal = null;
      error = null;
      migration = false;
      loading = id != null;
    });
    if (session == null) return;
    try {
      final existing = await session.open();
      if (!mounted || session != sync) return;
      if (!existing) {
        final legacy = jsonDecode((await stateChannel.invokeMethod<String>('load'))!) as Journal;
        if (!mounted || session != sync) return;
        if (legacy['name'] != null) {
          setState(() { loading = false; migration = true; });
          return;
        }
      }
      setState(() { journal = session.snapshot; loading = false; });
      session.start();
    } catch (_) {
      if (mounted && session == sync) setState(() {
        error = 'Could not open your journal. Check your connection and retry. Your saved records are unchanged.';
        loading = false;
      });
    }
  }

  Future<void> importLegacy() async {
    final session = sync!;
    setState(() { loading = true; error = null; });
    try {
      final legacy = jsonDecode((await stateChannel.invokeMethod<String>('load'))!) as Journal;
      if (!mounted || session != sync) return;
      await session.save(jsonEncode(prepareRestore(legacy)), claimLegacy: true);
      if (!mounted || session != sync) return;
      setState(() { migration = false; loading = false; journal = session.snapshot; });
      session.start();
    } catch (_) {
      if (mounted && session == sync) setState(() {
        error = 'Could not import this profile. Your original records remain on this device.';
        loading = false;
      });
    }
  }

  Future<void> signIn() async {
    setState(() { loading = true; error = null; });
    try {
      final opened = await widget.client!.auth.signInWithOAuth(
        OAuthProvider.google, redirectTo: redirect,
        authScreenLaunchMode: LaunchMode.externalApplication,
        queryParams: const {'prompt': 'select_account'},
      );
      if (!opened) throw StateError('Browser unavailable');
    } catch (_) {
      if (mounted && owner == null) setState(() {
        error = 'Could not open Google sign-in. Check your browser and connection.';
      });
    } finally {
      if (mounted && owner == null) setState(() => loading = false);
    }
  }

  Future<void> signOut() async {
    final session = sync;
    if (session != null && !session.canExit) throw StateError('Pending changes');
    // Clear only the departing user's acknowledged cache. Never clear V.0 data.
    if (journal != null) await session?.disk.clear();
    await widget.client!.auth.signOut(scope: SignOutScope.local);
    if (mounted && session == sync) await open(null);
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.client?.auth.currentSession?.user;
    if (journal != null && user != null && owner == user.id) {
      return KeyedSubtree(key: ValueKey(owner), child: widget.app(
        journal!, sync!, user.email ?? 'Google account',
        user.userMetadata?['full_name'] as String?, signOut,
      ));
    }
    return Scaffold(
      body: SafeArea(child: Center(child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [display('Apex', 42), const Spacer(),
              Container(width: 32, height: 5, color: flame)]),
            const Divider(),
            gap,
            if (loading) ...[
              display('Opening APEX', 32), gap,
              const LinearProgressIndicator(color: flame),
            ] else if (owner == null) ...[
              Image.asset('assets/grip.png', height: 210, fit: BoxFit.cover),
              gap,
              display('Your training log', 39),
              const SizedBox(height: 12),
              const Text('Sign in to keep your workouts, meals and progress across devices. Once set up, you can log sets offline.'),
              gap,
              if (widget.client != null) action('Continue with Google', signIn),
              const SizedBox(height: 16),
              const Text('By continuing, you agree to sync your profile and fitness records, including sleep and daily steps, to your APEX account. A working copy stays on this phone until sign-out. Sensor access is optional.'),
            ] else ...[
              display(migration ? 'Bring your logs' : 'Journal unavailable', 36),
              gap,
              Text(user?.email ?? 'Google account'),
              if (migration) ...[
                gap,
                const Text('A V.0 profile exists on this phone. Only import it if it is yours. Your fitness history will sync to this Google-linked APEX account.'),
                gap,
                action('Import my V.0 profile', importLegacy),
                TextButton(onPressed: () {
                  setState(() { migration = false; journal = {}; });
                  sync!.start();
                }, child: const Text('Start fresh and leave V.0 on this device')),
              ] else ...[
                gap, action('Retry', () => open(owner)),
              ],
              TextButton(onPressed: () async {
                try { await signOut(); } catch (_) {
                  if (mounted) setState(() => error = 'Could not sign out. Please retry.');
                }
              }, child: const Text('Switch account')),
            ],
            if (error != null) ...[gap, Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))],
          ]),
        ),
      ))),
    );
  }
}

class SyncPanel extends StatefulWidget {
  final JournalSync sync;
  final String email;
  final Future<void> Function() signOut;
  final VoidCallback reloadData;
  final bool account;
  final bool locked;
  const SyncPanel(this.sync, this.email, this.signOut, this.reloadData,
      {required this.account, required this.locked, super.key});
  @override
  State<SyncPanel> createState() => _SyncPanelState();
}

class _SyncPanelState extends State<SyncPanel> {
  bool waiting = false;
  String? error;

  Future<void> confirm(String title, String detail, String label,
      Future<void> Function() run) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) =>
      AlertDialog(title: Text(title), content: Text(detail), actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(label)),
      ]));
    if (ok != true || !mounted || widget.locked) return;
    setState(() { waiting = true; error = null; });
    try {
      await run();
    } catch (_) {
      if (mounted) setState(() => error = 'Could not complete that action. Retry after saving.');
    } finally {
      if (mounted) setState(() => waiting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sync = widget.sync;
    return ListenableBuilder(listenable: sync, builder: (context, _) {
      final label = switch (sync.phase) {
        SyncPhase.current => sync.revision == 0 ? 'Ready to sync' : 'Synced',
        SyncPhase.queued => 'Saved on phone. Sync pending.',
        SyncPhase.syncing => 'Syncing…',
        SyncPhase.offline => sync.pending ? 'Saved on phone. Retrying sync.' : 'Cloud unavailable. Showing saved data.',
        SyncPhase.newer => 'New data available. Open Settings to review.',
        SyncPhase.conflict => 'Conflicting changes. Open Settings to review.',
        SyncPhase.blocked => 'Sync paused. Check your data and export a backup.',
      };
      if (!widget.account && !sync.hasRemoteChange && sync.phase != SyncPhase.offline &&
          sync.phase != SyncPhase.blocked) return const SizedBox.shrink();
      final enabled = !widget.locked && !waiting && !sync.busy;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.account) ...[
          const ApexSectionLabel('Account'), Text(widget.email), const SizedBox(height: 6),
        ],
        Row(children: [
          Icon(sync.hasRemoteChange ? Icons.warning_amber : Icons.cloud_outlined, color: flame),
          const SizedBox(width: 10),
          Expanded(child: Text(label)),
          if (!sync.hasRemoteChange) IconButton(tooltip: 'Sync now',
            onPressed: enabled ? sync.sync : null, icon: const Icon(Icons.refresh)),
        ]),
        if (widget.account) ...[
          if (sync.hasRemoteChange) ...[
            Text('Phone: ${(sync.snapshot["history"] as List?)?.length ?? 0} workouts. '
              'Cloud: ${(sync.otherData["history"] as List?)?.length ?? 0} workouts. '
              'Choosing one replaces the entire other journal. Export a backup before continuing.'),
            TextButton(onPressed: enabled ? () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => BackupPage(() => sync.otherData, (_) async {}, exportOnly: true),
            )) : null, child: const Text('Export cloud copy')),
            OutlinedButton(onPressed: enabled ? () => confirm('Load cloud copy?',
              'This replaces all data on this phone, including unsynced changes. Export your phone copy in Backup & restore first.',
              'Replace phone copy', () async {
                await sync.resolve(useCloud: true);
                if (mounted) widget.reloadData();
              }) : null, child: const Text('Load cloud copy')),
            if (sync.pending)
              TextButton(onPressed: enabled ? () => confirm('Replace cloud journal?',
                'This replaces the entire cloud journal with this phone’s data. Export the cloud copy first.',
                'Replace cloud copy', () => sync.resolve(useCloud: false)) : null,
                child: const Text('Keep this phone’s copy')),
          ],
          TextButton(onPressed: enabled && sync.canExit ? () => confirm('Sign out?',
            'Clears the signed-in cache on this device. Your synced journal stays in your account.',
            'Sign out', widget.signOut) : null, child: const Text('Sign out')),
          if (sync.pending) const Text('Finish syncing before signing out.'),
          if (error != null) Text(error!),
          const Divider(), const SizedBox(height: 8),
        ],
      ]);
    });
  }
}
