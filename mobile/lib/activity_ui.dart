import 'package:material_ui/material_ui.dart';
import 'activity.dart';
import 'apex_ui.dart';
import 'fuel.dart' show quantity;

class ActivityPanel extends StatefulWidget {
  final ActivityStore store;
  final DateTime date;
  final VoidCallback save, refresh;
  final bool syncing;
  final String status;
  const ActivityPanel(this.store, this.date, this.save, this.refresh, this.syncing,
      this.status, {super.key});
  @override
  State<ActivityPanel> createState() => _ActivityPanelState();
}
class _ActivityPanelState extends State<ActivityPanel> {
  ActivityStore get store => widget.store;
  void changed() {
    setState(() {});
    widget.save();
  }
  Future<void> manualSteps() async {
    final date = widget.date;
    final count = await showDialog<int>(
      context: context, builder: (_) => StepDialog(store.day(date).steps),
    );
    if (!mounted || count == null) return;
    store.setManual(date, count);
    changed();
  }
  Future<void> preferences() async {
    final value = await Navigator.of(context).push<(int?, double?)>(
      MaterialPageRoute(builder: (_) => ActivityPreferences(store.goal, store.stepLengthCm)),
    );
    if (!mounted || value == null) return;
    store.setPreferences(value.$1, value.$2);
    changed();
  }
  Future<void> entry(int? index) async {
    final date = widget.date;
    final existing = index == null ? null : store.day(date).entries[index];
    final value = await Navigator.of(context).push<ActivityEntry>(
      MaterialPageRoute(builder: (_) => ActivityEditor(existing)),
    );
    if (!mounted || value == null) return;
    if (index == null) store.addEntry(date, value);
    else store.editEntry(date, index, value);
    changed();
  }
  Future<bool> confirm(String title, String content) async =>
      await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: Text(title), content: Text(content),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      )) ?? false;
  @override
  Widget build(BuildContext context) {
    final date = widget.date;
    final day = store.day(date);
    final steps = day.steps;
    final distance = day.distance(store.stepLengthCm);
    final goal = store.goal;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: display('Activity', 30)),
        TextButton(onPressed: preferences, child: const Text('Preferences')),
      ]),
      const Text('STEPS'),
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
        child: display(steps == null ? 'Not logged' : '$steps', 48)),
      Text(day.isManual ? 'Manual daily total'
        : day.importedSteps != null ? 'Health Connect total' : 'No steps recorded'),
      if (day.importedAt != null && !day.isManual)
        Text('Last synced ${MaterialLocalizations.of(context).formatShortDate(
          DateTime.fromMillisecondsSinceEpoch(day.importedAt!))} '
          '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(
            DateTime.fromMillisecondsSinceEpoch(day.importedAt!)))}'),
      if (goal != null) ...[
        const SizedBox(height: 12),
        Text('Personal target: $goal steps'),
        const SizedBox(height: 6),
        LinearProgressIndicator(value: steps == null ? 0.0 : (steps / goal).clamp(0.0, 1.0).toDouble(),
          color: flame),
      ],
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: Text(distance == null && store.stepLengthCm == null
          ? 'Set step length in Preferences' : 'Estimated step distance')),
        Flexible(child: FittedBox(fit: BoxFit.scaleDown,
          child: display(distance == null ? 'No entry' : '${distance.toStringAsFixed(2)} km', 26))),
      ]),
      const SizedBox(height: 8),
      action(day.isManual ? 'Edit daily steps' : 'Log daily steps', manualSteps),
      if (day.isManual) TextButton(onPressed: () async {
        if (await confirm('Remove manual total?', 'The imported total, if available, will be shown again.') && mounted) {
          store.setManual(date, null);
          changed();
        }
      }, child: const Text('Remove manual steps')),
      gap,
      const Divider(),
      Row(children: [
        Expanded(child: display('Logged activity', 25)),
        display('${day.loggedMinutes} min', 24),
      ]),
      const SizedBox(height: 8),
      if (day.entries.isEmpty) const Text('No activity sessions logged'),
      for (var i = 0; i < day.entries.length; i++)
        ListTile(contentPadding: EdgeInsets.zero,
          title: Text(day.entries[i].type),
          subtitle: Text('${day.entries[i].minutes} min'
            '${day.entries[i].km == null ? '' : ' • ${quantity(day.entries[i].km!)} km'}'),
          onTap: () => entry(i),
          trailing: IconButton(
            tooltip: 'Delete activity',
            icon: const Icon(Icons.delete_outline), onPressed: () async {
              if (await confirm('Remove activity?', 'This session will be deleted from the diary.') && mounted) {
                store.removeEntry(date, i);
                changed();
              }
            }),
        ),
      OutlinedButton(onPressed: () => entry(null), child: const Text('Log activity')),
      const Text('Session minutes and distance are separate from daily step totals.'),
      gap,
      const Divider(),
      ApexDisclosure('Automatic steps', [
        StepsConnection(store, changed, widget.refresh, widget.syncing, widget.status),
      ], subtitle: store.enabled ? 'Enabled on this phone' : 'Off',
        key: const PageStorageKey('steps-connection')),
      const Divider(),
      ApexDisclosure('Steps history', [
        for (final dayDate in recentActivityDates(DateTime.now()).reversed)
          Builder(builder: (context) {
            final item = store.day(dayDate);
            return ListTile(contentPadding: EdgeInsets.zero,
              title: Text(MaterialLocalizations.of(context).formatMediumDate(dayDate)),
              subtitle: Text(item.steps == null ? 'No step total' : item.isManual ? 'Manual' : 'Health Connect'),
              trailing: Text(item.steps?.toString() ?? 'No entry'),
            );
          }),
      ], subtitle: 'Last 7 days', key: const PageStorageKey('steps-history')),
      const Divider(),
    ]);
  }
}

class StepsConnection extends StatelessWidget {
  final ActivityStore store;
  final VoidCallback changed, refresh;
  final bool syncing;
  final String status;
  const StepsConnection(this.store, this.changed, this.refresh, this.syncing,
    this.status, {super.key});

  Future<void> requestPermission(BuildContext context) async {
    try {
      final granted = await activityChannel.invokeMethod<bool>('requestSteps');
      if (!context.mounted) return;
      if (granted != true) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Steps access was not granted. You can still log manually.')));
      }
      refresh();
    } catch (_) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Health Connect is unavailable. Try its settings or log manually.')));
    }
  }
  Future<void> managePermission(BuildContext context) async {
    try {
      await activityChannel.invokeMethod<void>('manageSteps');
    } catch (_) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Open Android Settings and search for Health Connect.')));
    }
  }
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    SwitchListTile(contentPadding: EdgeInsets.zero,
      value: store.enabled,
      title: const Text('Sync Health Connect'),
      subtitle: const Text('Read-only daily step totals from the last 7 days.'),
      onChanged: (value) {
        store.setEnabled(value);
        changed();
        if (value) refresh();
      }),
    if (store.enabled) ...[
      const Text('Step recording depends on Android and Health Connect. Totals may include connected sources and update with a delay.'),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: () => requestPermission(context), child: const Text('Allow Steps access')),
      TextButton(onPressed: syncing ? null : refresh,
        child: Text(syncing ? 'Syncing…' : 'Refresh steps')),
      if (status.isNotEmpty) Text(status),
    ],
    TextButton(onPressed: () => managePermission(context), child: const Text('Manage Health Connect permissions')),
    TextButton(onPressed: () async {
      final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Clear imported steps?'),
        content: const Text('This stops APEX sync and removes imported totals from your journal. '
          'Manual entries stay. Revoke Steps access separately in Health Connect if desired.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ));
      if (confirmed == true && context.mounted) {
        store.disconnectAndClear();
        changed();
      }
    }, child: const Text('Disconnect and clear imported steps')),
  ]);
}

int? stepCount(String? input, {bool positive = false}) {
  final value = int.tryParse(input?.trim() ?? '');
  return value != null && value >= (positive ? 1 : 0) && value <= 1000000 ? value : null;
}
double? positiveDecimal(String? input, double max) {
  final value = double.tryParse(input?.trim() ?? '');
  return value != null && value.isFinite && value > 0 && value <= max ? value : null;
}

class StepDialog extends StatefulWidget {
  final int? count;
  const StepDialog(this.count, {super.key});
  @override
  State<StepDialog> createState() => _StepDialogState();
}
class _StepDialogState extends State<StepDialog> {
  final form = GlobalKey<FormState>();
  late String input = widget.count?.toString() ?? '';
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Daily step total'),
    content: Form(key: form, child: TextFormField(
      key: const ValueKey('manual-steps'), initialValue: input,
      keyboardType: TextInputType.number, onChanged: (v) => input = v,
      decoration: const InputDecoration(labelText: 'Total steps'),
      validator: (v) => stepCount(v) == null ? 'Enter a whole number, zero or more' : null,
    )),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      TextButton(onPressed: () {
        if (form.currentState!.validate()) Navigator.pop(context, stepCount(input));
      }, child: const Text('Save steps')),
    ],
  );
}

class ActivityPreferences extends StatefulWidget {
  final int? goal;
  final double? length;
  const ActivityPreferences(this.goal, this.length, {super.key});
  @override
  State<ActivityPreferences> createState() => _ActivityPreferencesState();
}
class _ActivityPreferencesState extends State<ActivityPreferences> {
  final form = GlobalKey<FormState>();
  late String goal = widget.goal?.toString() ?? '';
  late String length = widget.length?.toString() ?? '';
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: display('Activity preferences', 25)),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Both are optional. Leave a field blank to track without it.'),
      gap,
      Form(key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextFormField(initialValue: goal, onChanged: (v) => goal = v,
          decoration: const InputDecoration(labelText: 'Personal step target'),
          keyboardType: TextInputType.number,
          validator: (v) => v == null || v.trim().isEmpty || stepCount(v, positive: true) != null
            ? null : 'Enter a positive whole number'),
        const SizedBox(height: 12),
        TextFormField(initialValue: length, onChanged: (v) => length = v,
          decoration: const InputDecoration(labelText: 'Average step length (cm)'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          validator: (v) => v == null || v.trim().isEmpty || positiveDecimal(v, 300) != null
            ? null : 'Enter a length from 0 to 300 cm, above zero'),
        const SizedBox(height: 12),
        const Text('Use your measured average step length. Distance is calculated as steps × length and is not GPS measured. Changing length updates all displayed estimates.'),
        gap,
        action('Save preferences', () {
          if (form.currentState!.validate()) Navigator.pop(context,
            (stepCount(goal, positive: true), positiveDecimal(length, 300)));
        }),
      ])),
    ])),
  );
}

class ActivityEditor extends StatefulWidget {
  final ActivityEntry? existing;
  const ActivityEditor(this.existing, {super.key});
  @override
  State<ActivityEditor> createState() => _ActivityEditorState();
}
class _ActivityEditorState extends State<ActivityEditor> {
  final form = GlobalKey<FormState>();
  late String type = widget.existing?.type ?? 'Walk';
  late String minutes = widget.existing?.minutes.toString() ?? '';
  late String km = widget.existing?.km?.toString() ?? '';
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: display(widget.existing == null ? 'Log activity' : 'Edit activity', 25)),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
      Form(key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DropdownButtonFormField<String>(
          initialValue: type, decoration: const InputDecoration(labelText: 'Activity type'),
          items: [for (final t in activityTypes) DropdownMenuItem(value: t, child: Text(t))],
          onChanged: (v) => type = v!,
        ),
        TextFormField(key: const ValueKey('activity-minutes'), initialValue: minutes, onChanged: (v) => minutes = v,
          decoration: const InputDecoration(labelText: 'Duration (minutes)'),
          keyboardType: TextInputType.number,
          validator: (v) {
            final n = int.tryParse(v?.trim() ?? '');
            return n == null || n < 1 || n > 1440 ? 'Enter 1–1440 minutes' : null;
          }),
        TextFormField(key: const ValueKey('activity-distance'), initialValue: km, onChanged: (v) => km = v,
          decoration: const InputDecoration(labelText: 'Distance (km, optional)'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          validator: (v) => v == null || v.trim().isEmpty || positiveDecimal(v, 1000) != null
            ? null : 'Enter a positive distance or leave blank'),
        gap,
        action('Save activity', () {
          if (form.currentState!.validate()) Navigator.pop(context,
            ActivityEntry(type, int.parse(minutes.trim()), positiveDecimal(km, 1000)));
        }),
      ])),
    ])),
  );
}
