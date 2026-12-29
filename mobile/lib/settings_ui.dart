import 'alerts.dart';
import 'package:material_ui/material_ui.dart';
import 'activity.dart';
import 'activity_ui.dart';
import 'apex_ui.dart';
import 'health.dart';
import 'health_ui.dart';

class SettingsPage extends StatelessWidget {
  final Map<String, dynamic> data;
  final Widget? account;
  final VoidCallback editProfile, backup, save, refreshHealth, refreshSteps;
  final bool importingHealth, syncingSteps;
  final String healthStatus, stepsStatus;
  const SettingsPage(this.data, {required this.editProfile, required this.backup,
    required this.save, required this.refreshHealth, required this.refreshSteps,
    required this.importingHealth, required this.syncingSteps,
    required this.healthStatus, required this.stepsStatus, this.account, super.key});

  Widget destination(IconData icon, String title, String description, VoidCallback open) =>
    ListTile(contentPadding: EdgeInsets.zero, leading: Icon(icon),
      title: Text(title), subtitle: Text(description),
      trailing: const Icon(Icons.chevron_right), onTap: open);

  @override
  Widget build(BuildContext context) {
    final health = HealthStore(data);
    final steps = ActivityStore(data);
    final theme = data['theme'] as int? ?? 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      display('Settings', 48),
      const SizedBox(height: 10),
      Row(children: [
        CircleAvatar(radius: 24, backgroundColor: flame,
          foregroundColor: Colors.black, child: const Icon(Icons.person_outline, size: 28)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(data['name']?.toString() ?? 'Your profile',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          Text(data['goal']?.toString() ?? 'Fitness journal'),
        ])),
      ]),
      const SizedBox(height: 16),
      const Divider(),
      if (account != null) account!,
      const ApexSectionLabel('Personal'),
      destination(Icons.person_outline, 'Edit personal details', 'Profile, measurements and fitness goal', editProfile),
      const Divider(),
      const ApexSectionLabel('Appearance'),
      Wrap(spacing: 8, runSpacing: 6, children: [
        for (final (value, label, icon) in [
          (0, 'System', Icons.phone_android),
          (1, 'Light', Icons.light_mode_outlined),
          (2, 'Dark', Icons.dark_mode_outlined),
        ])
          ChoiceChip(label: Text(label), avatar: Icon(icon, size: 18),
            selected: theme == value, showCheckmark: false,
            onSelected: (_) {
              if (theme == value) return;
              data['theme'] = value;
              save();
            }),
      ]),
      const SizedBox(height: 12),
      const Divider(),
      const ApexSectionLabel('Permissions & connections'),
      destination(Icons.notifications_outlined, 'Notifications', 'Workout, rest and daily reminders', () =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => AlertSettings(data, save)))),
      ApexDisclosure('Sleep tracking', [
        SleepConnection(health, save, refreshHealth, importingHealth, healthStatus),
      ], subtitle: health.automatic ? 'Phone estimates enabled' : 'Phone estimates off',
        key: const PageStorageKey('settings-sleep')),
      const Divider(),
      ApexDisclosure('Health Connect', [
        StepsConnection(steps, save, refreshSteps, syncingSteps, stepsStatus),
      ], subtitle: steps.enabled ? 'Step import enabled' : 'Step import off',
        key: const PageStorageKey('settings-steps')),
      const Divider(),
      const ApexSectionLabel('Data & storage'),
      destination(Icons.backup_outlined, 'Backup & restore', 'Password-protected journal export and import', backup),
      const Divider(),
      ApexDisclosure('How your data is stored', [
        Text(account == null
          ? 'Your journal is stored in private app storage. Back it up before removing the app.'
          : 'Your signed-in journal syncs to the cloud. A working copy stays in private app storage for offline logging. Sign out after syncing to clear that account’s local copy.'),
        const SizedBox(height: 8),
        if (account != null) const Text('Signing out does not delete your cloud account or journal.'),
        const Text('Device permissions are controlled in Android settings.'),
      ], subtitle: account == null ? 'Local journal' : 'Cloud journal · offline working copy'),
      const Divider(),
      const ApexSectionLabel('About'),
      const Text('APEX 1.1 · Cloud beta 4'),
      const SizedBox(height: 20),
      const Divider(),
      const CreatorCredit(),
    ]);
  }
}

/// A quiet signature at the end of Settings, with a readable screen-reader label.
class CreatorCredit extends StatelessWidget {
  const CreatorCredit({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Semantics(
      key: const ValueKey('creator-credit'),
      label: 'Made with love by Akshay Balaji',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          runSpacing: 4,
          children: [
            Text('Made with', style: theme.textTheme.bodySmall?.copyWith(color: muted)),
            const Icon(Icons.favorite, color: flame, size: 15),
            Text('by', style: theme.textTheme.bodySmall?.copyWith(color: muted)),
            Text('Akshay Balaji', style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
