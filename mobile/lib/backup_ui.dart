import 'package:material_ui/material_ui.dart';
import 'apex_ui.dart';
import 'backup.dart';
import 'fuel.dart' show dayKey;

class BackupPage extends StatefulWidget {
  final Map<String, dynamic> Function() snapshot;
  final Future<void> Function(Map<String, dynamic>) restore;
  final bool exportOnly;
  const BackupPage(this.snapshot, this.restore, {this.exportOnly = false, super.key});
  @override
  State<BackupPage> createState() => _BackupPageState();
}
class _BackupPageState extends State<BackupPage> {
  bool busy = false;
  String status = '';

  Future<String?> password(bool exporting) => showDialog<String>(
    context: context, builder: (_) => BackupPasswordDialog(exporting),
  );

  Future<void> exportFile() async {
    final secret = await password(true);
    if (!mounted || secret == null) return;
    setState(() { busy = true; status = 'Choose a location for your encrypted backup.'; });
    try {
      final now = DateTime.now();
      final payload = encodeBackup(widget.snapshot(), now);
      final result = await backupChannel.invokeMethod<bool>('export', {
        'password': secret, 'snapshot': payload, 'filename': 'APEX-${dayKey(now)}.apex',
      });
      if (!mounted) return;
      setState(() => status = result == true ? 'Encrypted backup saved.' : 'Export cancelled.');
    } catch (_) {
      if (mounted) setState(() => status = 'Backup could not be saved. Check storage and try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> restoreFile() async {
    final secret = await password(false);
    if (!mounted || secret == null) return;
    setState(() { busy = true; status = 'Choose your encrypted APEX backup.'; });
    try {
      final payload = await backupChannel.invokeMethod<String>('import', {'password': secret});
      if (!mounted) return;
      if (payload == null) { setState(() => status = 'Restore cancelled.'); return; }
      final data = decodeBackup(payload);
      final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Replace your APEX data?'),
        content: Text('Backup: ${data['name']}\n'
          '${(data['history'] as List? ?? []).length} saved workouts.\n\n'
          'This also syncs to the signed-in account. It replaces the current profile and all logs, programmes, preferences and active workout. '
          'Export a backup of your current data first if you want to keep it. Sync permissions must be enabled again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Restore and replace')),
        ],
      ));
      if (!mounted) return;
      if (ok != true) { setState(() => status = 'Restore cancelled.'); return; }
      await widget.restore(prepareRestore(data));
      if (!mounted) return;
      setState(() { status = 'Backup restored successfully.'; busy = false; });
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted) setState(() => status = 'Restore failed. Check the password and file. Your existing records were not replaced.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(title: display('Backup & restore', 25)),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
        display('Your data', 46),
        const Text('Your signed-in journal syncs to your cloud account. Save an encrypted backup file anywhere you choose using Android’s file picker.'),
        gap,
        const Divider(),
        display('Export backup', 28),
        const Text('Includes profile, workout programme and history, active workout, meal library, food diary, hydration, sleep, recovery, activity and weight history.'),
        const SizedBox(height: 12),
        if (widget.snapshot()['name'] != null && !busy)
          action('Create encrypted backup', exportFile)
        else if (widget.snapshot()['name'] == null)
          const Text('Create a profile before exporting.'),
        gap,
        const Divider(),
        if (!widget.exportOnly) ...[
        display('Restore backup', 28),
        const Text('Restore your encrypted file with its password. Existing records are not changed until you confirm replacement and the new data is saved.'),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: busy ? null : restoreFile, child: const Text('Restore from file')),
        gap,
        const Divider(),
        ],
        const Text('Keep the backup file and password somewhere safe. APEX cannot recover forgotten backup passwords. Android 8 or newer is required for encrypted backup.'),
        if (busy) const Padding(padding: EdgeInsets.symmetric(vertical: 12),
          child: LinearProgressIndicator()),
        if (status.isNotEmpty) Semantics(liveRegion: true, child: Text(status)),
        gap,
        const Text('APEX • Personal Android tracker'),
      ])),
    ),
  );
}
class BackupPasswordDialog extends StatefulWidget {
  final bool exporting;
  const BackupPasswordDialog(this.exporting, {super.key});
  @override
  State<BackupPasswordDialog> createState() => _BackupPasswordDialogState();
}
class _BackupPasswordDialogState extends State<BackupPasswordDialog> {
  final form = GlobalKey<FormState>();
  final first = TextEditingController();
  final second = TextEditingController();
  @override
  void dispose() {
    first.dispose();
    second.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.exporting ? 'Protect your backup' : 'Backup password'),
    content: Form(key: form, child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextFormField(controller: first, obscureText: true, enableSuggestions: false,
        autocorrect: false, decoration: const InputDecoration(labelText: 'Password'),
        validator: (s) => s == null || s.length < 12 || s.length > 256
          ? 'Use 12–256 characters' : null),
      if (widget.exporting) TextFormField(controller: second, obscureText: true,
        enableSuggestions: false, autocorrect: false,
        decoration: const InputDecoration(labelText: 'Confirm password'),
        validator: (s) => s != first.text ? 'Passwords do not match' : null),
      const SizedBox(height: 8),
      if (widget.exporting) const Text('Save this password. Without it the backup cannot be recovered.'),
    ])),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      TextButton(onPressed: () {
        if (form.currentState!.validate()) Navigator.pop(context, first.text);
      }, child: const Text('Continue')),
    ],
  );
}
