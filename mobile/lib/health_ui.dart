import 'package:material_ui/material_ui.dart';
import 'apex_ui.dart';
import 'fuel.dart' show dayOnly;
import 'health.dart';
import 'activity.dart';
import 'activity_ui.dart';

class HealthPage extends StatefulWidget {
  final HealthStore store;
  final VoidCallback save;
  final VoidCallback refresh;
  final bool importing;
  final String importStatus;
  final VoidCallback refreshSteps;
  final bool syncingSteps;
  final String stepsStatus;
  const HealthPage(this.store, this.save, this.refresh, this.importing,
    this.importStatus, this.refreshSteps, this.syncingSteps, this.stepsStatus, {super.key});
  @override
  State<HealthPage> createState() => _HealthPageState();
}

class _HealthPageState extends State<HealthPage> {
  DateTime date = dayOnly(DateTime.now());
  final activityKey = GlobalKey();
  HealthStore get store => widget.store;
  void changed() {
    setState(() {});
    widget.save();
  }
  Future<void> schedule() async {
    final value = await Navigator.of(context).push<SleepSchedule>(
      MaterialPageRoute(builder: (_) => SchedulePage(store.schedule)),
    );
    if (!mounted || value == null) return;
    store.setSchedule(value, DateTime.now());
    changed();
    widget.refresh();
  }
  Future<void> manual() async {
    final day = store.day(date);
    final mins = await showDialog<int>(
      context: context,
      builder: (_) => ManualSleepDialog(day.manualMinutes ?? day.estimate?.minutes),
    );
    if (!mounted || mins == null) return;
    store.setManual(date, mins);
    changed();
  }
  Future<void> checkIn() async {
    final check = await Navigator.of(context).push<RecoveryCheck>(
      MaterialPageRoute(builder: (_) => RecoveryPage(store.day(date).recovery)),
    );
    if (!mounted || check == null) return;
    store.setRecovery(date, check);
    changed();
  }
  Future<bool> confirm(String label) async => await showDialog<bool>(
    context: context, builder: (ctx) => AlertDialog(
      title: Text(label),
      content: const Text('This removes the selected entry from your diary.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
      ],
    ),
  ) ?? false;

  @override
  Widget build(BuildContext context) {
    final today = dayOnly(DateTime.now());
    final log = store.day(date);
    final estimate = log.estimate;
    final recovery = log.recovery;
    final check = recovery;
    final schedule = store.schedule;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: display('Health', 54)),
        TextButton(onPressed: () {
          final target = activityKey.currentContext;
          if (target != null) Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 250));
        }, child: const Text('Activity')),
      ]),
      const Divider(),
      Row(children: [
        IconButton(tooltip: 'Previous health day',
          onPressed: () => setState(() => date = DateTime(date.year, date.month, date.day - 1)),
          icon: const Icon(Icons.chevron_left)),
        Expanded(child: TextButton(
          onPressed: () async {
            final selected = await showDatePicker(context: context,
              firstDate: DateTime(1900), lastDate: today, initialDate: date);
            if (mounted && selected != null) setState(() => date = selected);
          },
          child: Text(date == today ? 'TODAY' :
            MaterialLocalizations.of(context).formatMediumDate(date).toUpperCase()),
        )),
        IconButton(tooltip: 'Next health day', icon: const Icon(Icons.chevron_right),
          onPressed: date.isBefore(today)
            ? () => setState(() => date = DateTime(date.year, date.month, date.day + 1)) : null),
      ]),
      const Divider(),
      const Text('SLEEP • NIGHT ENDING THIS DAY'),
      display(log.sleepMinutes == null ? 'Not logged' : sleepDuration(log.sleepMinutes!), 48),
      Text(log.isManual ? 'Manually logged duration'
        : estimate != null ? 'Phone inactivity estimate — not measured sleep' : 'No sleep entry yet'),
      if (estimate != null) ...[
        const SizedBox(height: 12),
        Text('Screen non-interactive: ${sleepDuration(estimate.minutes)}'
            ' / ${sleepDuration(estimate.windowMinutes)} scheduled'),
        TextButton(onPressed: () async {
          if (await confirm('Remove phone estimate?') && mounted) {
            store.deleteEstimate(date);
            changed();
          }
        }, child: const Text('Remove estimate')),
      ],
      const SizedBox(height: 14),
      action(log.isManual ? 'Edit sleep' : 'Log actual sleep', manual),
      if (log.isManual) TextButton(onPressed: () async {
        if (await confirm('Remove manual sleep?') && mounted) {
          store.setManual(date, null);
          changed();
        }
      }, child: const Text('Remove manual sleep')),
      gap,
      const Divider(),
      Row(children: [
        Expanded(child: display('Recovery', 30)),
        TextButton(onPressed: checkIn, child: Text(check == null ? 'Check in' : 'Edit')),
      ]),
      if (check == null)
        const Text('Record how you feel today.')
      else ...[
        for (final (name, value) in [
          ('ENERGY', check.energy), ('MUSCLE SORENESS', check.soreness),
          ('FEELING RESTED', check.rested),
        ]) ...[
          const Divider(),
          Row(children: [Expanded(child: Text(name)), display('$value / 5', 28)]),
        ],
        TextButton(onPressed: () async {
          if (await confirm('Remove recovery check-in?') && mounted) {
            store.setRecovery(date, null);
            changed();
          }
        }, child: const Text('Remove check-in')),
      ],
      gap,
      const Divider(),
      Row(children: [
        Expanded(child: display('Sleep schedule', 28)),
        TextButton(onPressed: this.schedule, child: const Text('Edit schedule')),
      ]),
      display('${clockLabel(schedule.bed)}  —  ${clockLabel(schedule.wake)}', 31),
      const SizedBox(height: 8),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Estimate from phone inactivity'),
        subtitle: const Text('Optional. Only completed windows after enabling are imported.'),
        value: store.automatic,
        onChanged: (enabled) {
          store.setAutomatic(enabled, DateTime.now());
          changed();
          widget.refresh();
        },
      ),
      if (store.automatic) ...[
        const Text('Allow APEX Usage access in Android settings, then return. '
            'APEX reads only screen-state transitions and saves nightly totals, not app names.'),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: () async {
          try {
            await healthChannel.invokeMethod<void>('openUsageSettings');
          } catch (_) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Open Settings → Apps → Special app access → Usage access.')));
          }
        }, child: const Text('Open Usage access settings')),
        TextButton(onPressed: widget.importing ? null : widget.refresh,
          child: Text(widget.importing ? 'Checking…' : 'Refresh phone estimate')),
        if (widget.importStatus.isNotEmpty) Text(widget.importStatus),
      ],
      const SizedBox(height: 8),
      const Text('A dark or ambient screen does not prove you are asleep. Other devices, '
          'reboots or missing Android history can affect estimates. Use manual sleep for corrections.'),
      gap,
      const Divider(),
      display('Last 7 days', 28),
      for (var i = 0; i < 7; i++)
        Builder(builder: (context) {
          final day = DateTime(today.year, today.month, today.day - i);
          final item = store.day(day);
          return ListTile(contentPadding: EdgeInsets.zero,
            title: Text(MaterialLocalizations.of(context).formatMediumDate(day)),
            subtitle: Text(item.isManual ? 'Manual sleep'
              : item.estimate != null ? 'Phone estimate' : 'Not logged'),
            trailing: Text(item.sleepMinutes == null ? '—' : sleepDuration(item.sleepMinutes!)),
            onTap: () => setState(() => date = day),
          );
        }),
      gap,
      const Divider(),
      ActivityPanel(ActivityStore(store.data), date, widget.save, widget.refreshSteps,
        widget.syncingSteps, widget.stepsStatus, key: activityKey),
    ]);
  }
}

class SchedulePage extends StatefulWidget {
  final SleepSchedule schedule;
  const SchedulePage(this.schedule, {super.key});
  @override
  State<SchedulePage> createState() => _SchedulePageState();
}
class _SchedulePageState extends State<SchedulePage> {
  late int bed = widget.schedule.bed;
  late int wake = widget.schedule.wake;
  String? error;
  Future<void> pick(bool bedtime) async {
    final value = bedtime ? bed : wake;
    final time = await showTimePicker(context: context,
      initialTime: TimeOfDay(hour: value ~/ 60, minute: value % 60));
    if (!mounted || time == null) return;
    setState(() {
      if (bedtime) bed = time.hour * 60 + time.minute;
      else wake = time.hour * 60 + time.minute;
      error = null;
    });
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: display('Sleep schedule', 25)),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Choose the window when you normally plan to sleep. Overnight windows are logged on the wake date.'),
      gap,
      ListTile(contentPadding: EdgeInsets.zero, title: const Text('Bedtime'),
        trailing: display(clockLabel(bed), 28), onTap: () => pick(true)),
      const Divider(),
      ListTile(contentPadding: EdgeInsets.zero, title: const Text('Wake time'),
        trailing: display(clockLabel(wake), 28), onTap: () => pick(false)),
      gap,
      if (error != null) Text(error!),
      action('Save schedule', () {
        if (bed == wake) { setState(() => error = 'Choose different bedtime and wake times.'); return; }
        Navigator.pop(context, SleepSchedule(bed, wake));
      }),
      gap,
      const Text('Changing the schedule affects future windows only. Existing entries stay unchanged.'),
    ])),
  );
}

class ManualSleepDialog extends StatefulWidget {
  final int? minutes;
  const ManualSleepDialog(this.minutes, {super.key});
  @override
  State<ManualSleepDialog> createState() => _ManualSleepDialogState();
}
class _ManualSleepDialogState extends State<ManualSleepDialog> {
  final form = GlobalKey<FormState>();
  late String hours = widget.minutes == null ? '' : '${widget.minutes! ~/ 60}';
  late String minutes = widget.minutes == null ? '' : '${widget.minutes! % 60}';
  String? error;
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Actual sleep duration'),
    content: Form(key: form, child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextFormField(key: const ValueKey('sleep-hours'), initialValue: hours,
        keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Hours'),
        onChanged: (s) => hours = s,
        validator: (s) { final v = int.tryParse(s ?? ''); return v == null || v < 0 || v > 24 ? 'Enter 0–24' : null; }),
      TextFormField(key: const ValueKey('sleep-minutes'), initialValue: minutes,
        keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Minutes'),
        onChanged: (s) => minutes = s,
        validator: (s) { final v = int.tryParse(s ?? ''); return v == null || v < 0 || v > 59 ? 'Enter 0–59' : null; }),
      if (error != null) Text(error!),
    ])),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      TextButton(onPressed: () {
        if (!form.currentState!.validate()) return;
        final total = int.parse(hours) * 60 + int.parse(minutes);
        if (total > 1440) { setState(() => error = 'Duration cannot exceed 24 hours.'); return; }
        Navigator.pop(context, total);
      }, child: const Text('Save sleep')),
    ],
  );
}

class RecoveryPage extends StatefulWidget {
  final RecoveryCheck? previous;
  const RecoveryPage(this.previous, {super.key});
  @override
  State<RecoveryPage> createState() => _RecoveryPageState();
}
class _RecoveryPageState extends State<RecoveryPage> {
  final form = GlobalKey<FormState>();
  late int? energy = widget.previous?.energy;
  late int? soreness = widget.previous?.soreness;
  late int? rested = widget.previous?.rested;

  Widget rating(String title, String low, String high, int? value, ValueChanged<int?> set) =>
    DropdownButtonFormField<int>(
      initialValue: value,
      decoration: InputDecoration(labelText: title),
      items: [for (var i = 1; i <= 5; i++) DropdownMenuItem(
        value: i, child: Text(i == 1 ? '1 — $low' : i == 5 ? '5 — $high' : '$i'))],
      validator: (v) => v == null ? 'Choose a rating' : null,
      onChanged: set,
    );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: display('Recovery check-in', 25)),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Your own ratings, not a medical or readiness score.'),
      gap,
      Form(key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        rating('Energy', 'Very low', 'Very high', energy, (v) => energy = v),
        gap,
        rating('Muscle soreness', 'None', 'High', soreness, (v) => soreness = v),
        gap,
        rating('Feeling rested', 'Not rested', 'Fully rested', rested, (v) => rested = v),
        gap,
        action('Save check-in', () {
          if (form.currentState!.validate()) Navigator.pop(context, RecoveryCheck(energy!, soreness!, rested!));
        }),
      ])),
    ])),
  );
}
