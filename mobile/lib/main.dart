import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'training.dart';

const channel = MethodChannel('dev.akshay.apex/state');
const flame = Color(0xffff501d);
const gap = SizedBox(height: 22);
const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const goals = [
  'Lean muscle gain',
  'Muscle gain',
  'Fat loss',
  'Body recomposition',
  'Weight maintenance',
  'Strength',
  'Endurance',
  'General fitness',
];
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Anton',
    ], await rootBundle.loadString('assets/OFL.txt'));
  });
  try {
    final data = jsonDecode((await channel.invokeMethod<String>('load'))!);
    runApp(Apex(data));
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text('Could not open your profile. Restart APEX.'),
          ),
        ),
      ),
    );
  }
}

Widget display(String s, [double size = 36]) => Text(
  s.toUpperCase(),
  style: TextStyle(fontFamily: 'Anton', fontSize: size, height: 1.16),
);
Widget action(String s, VoidCallback press) => FilledButton(
  style: FilledButton.styleFrom(
    backgroundColor: flame,
    foregroundColor: Colors.black,
    shape: const RoundedRectangleBorder(),
    minimumSize: const Size(0, 52),
  ),
  onPressed: press,
  child: display(s, 19),
);
ThemeData style(Brightness brightness) {
  final paper = brightness == Brightness.light
      ? const Color(0xfffffaf3)
      : Colors.black;
  return ThemeData(
    brightness: brightness,
    scaffoldBackgroundColor: paper,
    colorScheme: ColorScheme.fromSeed(
      seedColor: flame,
      brightness: brightness,
      surface: paper,
    ),
  );
}

class Apex extends StatefulWidget {
  final Map<String, dynamic> data;
  const Apex(this.data, {super.key});
  @override
  State<Apex> createState() => _ApexState();
}

class _ApexState extends State<Apex> {
  Map<String, dynamic> get d => widget.data;
  List get history => d['history'] ??= [];
  Map? get active => d['active'];
  int tab = 0;
  bool failed = false;
  Future<void> queue = Future.value();
  void save() {
    setState(() {});
    final snapshot = jsonEncode(d);
    queue = queue.then((_) async {
      try {
        await channel.invokeMethod('save', snapshot);
        if (mounted && failed) setState(() => failed = false);
      } catch (_) {
        if (mounted) setState(() => failed = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'APEX',
    theme: style(Brightness.light),
    darkTheme: style(Brightness.dark),
    themeMode: ThemeMode.values[d['theme'] ?? 0],
    home: Builder(
      builder: (ctx) {
        final now = DateTime.now();
        final first = d['name'] == null;
        return Scaffold(
          body: SafeArea(
            child: ListView(
              key: ValueKey(first ? 'setup' : tab.toString()),
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    display('Apex', 26),
                    const Spacer(),
                    Text(
                      MaterialLocalizations.of(
                        ctx,
                      ).formatShortDate(now).toUpperCase(),
                    ),
                    if (!first)
                      IconButton(
                        tooltip: 'Profile',
                        onPressed: () => setState(() => tab = 3),
                        icon: const Icon(Icons.account_circle_outlined),
                      ),
                  ],
                ),
                const Divider(),
                gap,
                if (failed)
                  TextButton(
                    onPressed: save,
                    child: const Text('Changes unsaved. Tap to retry.'),
                  ),
                if (first || tab == 3)
                  Profile(d, () {
                    tab = 0;
                    save();
                  }, save)
                else if (tab == 2) ...[
                  display('History'),
                  gap,
                  if (history.isEmpty)
                    const Text('Your completed workouts will appear here.'),
                  for (final w in history.reversed)
                    ExpansionTile(
                      title: Text(w['title']),
                      subtitle: Text(
                        "${w['date']}  ·  ${w['sets'].length} sets",
                      ),
                      children: [
                        for (final e in w['sets'])
                          ListTile(
                            title: Text(e['name']),
                            subtitle: Text(e['summary']),
                          ),
                      ],
                    ),
                ] else if (active != null)
                  Workout(active!, history, save, (bool keep) {
                    if (keep) {
                      active!['date'] = MaterialLocalizations.of(
                        ctx,
                      ).formatShortDate(now);
                      history.add(active);
                      tab = 2;
                    }
                    d.remove('active');
                    save();
                  })
                else if (tab == 1) ...[
                  display('My programme'),
                  gap,
                  for (final (i, name) in plan.keys.indexed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Text(days[i]),
                      title: display(name, 23),
                      subtitle: Text('${plan[name]!.length} exercises'),
                      trailing: const Icon(Icons.arrow_forward),
                      onTap: () => start(name),
                    ),
                  const ListTile(title: Text('Sunday · Rest')),
                ] else
                  ...home(now),
              ],
            ),
          ),
          bottomNavigationBar: first
              ? null
              : NavigationBar(
                  selectedIndex: tab,
                  height: 72,
                  indicatorColor: flame,
                  onDestinationSelected: (i) => setState(() => tab = i),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      label: 'Home',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.fitness_center),
                      label: 'Train',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.history),
                      label: 'History',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.person_outline),
                      label: 'Profile',
                    ),
                  ],
                ),
        );
      },
    ),
  );
  void start(String title) {
    d['active'] = {'title': title, 'index': 0, 'sets': []};
    tab = 1;
    save();
  }

  List<Widget> home(DateTime date) {
    final rest = date.weekday == 7;
    final title = rest ? 'Rest' : plan.keys.elementAt(date.weekday - 1);
    return [
      Row(
        children: [
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(child: display(title, 78)),
                  Text(rest ? 'SUNDAY' : '${plan[title]!.length} EXERCISES'),
                  gap,
                  action(
                    rest ? 'Programme' : 'Start workout',
                    () => rest ? setState(() => tab = 1) : start(title),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Image.asset(
              'assets/grip.png',
              height: 285,
              fit: BoxFit.cover,
            ),
          ),
        ],
      ),
      gap,
      gap,
      Wrap(
        spacing: 0,
        runSpacing: 28,
        children: [
          for (final pair in [
            ('${d['weight']} kg', 'BODY WEIGHT'),
            ('${history.length}', 'WORKOUTS'),
            (
              '${history.fold<int>(0, (n, e) => n + (e['sets'] as List).length)}',
              'TOTAL SETS',
            ),
            ('${d['height']} cm', 'HEIGHT'),
          ])
            FractionallySizedBox(
              widthFactor: .5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(child: display(pair.$1, 37)),
                  Text(pair.$2),
                ],
              ),
            ),
        ],
      ),
      gap,
      const Divider(),
      Text(d['goal'].toString().toUpperCase()),
    ];
  }
}

class Profile extends StatefulWidget {
  final Map<String, dynamic> d;
  final VoidCallback done, save;
  const Profile(this.d, this.done, this.save, {super.key});
  @override
  State<Profile> createState() => _ProfileState();
}

class _ProfileState extends State<Profile> {
  final form = GlobalKey<FormState>();
  late final Map<String, dynamic> draft = Map<String, dynamic>.of(widget.d);
  String? validationMessage;
  @override
  Widget build(BuildContext context) => Form(
    key: form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        display('Your profile'),
        gap,
        for (final (key, label) in [
          ('name', 'Name'),
          ('height', 'Height (cm)'),
          ('weight', 'Weight (kg)'),
        ])
          TextFormField(
            initialValue: draft[key],
            decoration: InputDecoration(labelText: label),
            keyboardType: key == 'name'
                ? TextInputType.name
                : const TextInputType.numberWithOptions(decimal: true),
            validator: (s) =>
                s == null ||
                    s.trim().isEmpty ||
                    (key != 'name' && !validNumber(s))
                ? 'Enter a valid value'
                : null,
            onSaved: (v) => draft[key] = v!.trim(),
          ),
        FormField<String>(
          initialValue: draft['dob'],
          validator: (v) => v == null ? 'Select date of birth' : null,
          builder: (field) => ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Date of birth'),
            subtitle: Text(field.errorText ?? field.value ?? 'Choose date'),
            trailing: const Icon(Icons.calendar_month),
            onTap: () async {
              final date = await showDatePicker(
                context: context,
                firstDate: DateTime(1900),
                lastDate: DateTime.now(),
                initialDate:
                    DateTime.tryParse(field.value ?? '') ?? DateTime(2000),
              );
              if (date != null && field.mounted) {
                draft['dob'] = date.toIso8601String().split('T').first;
                field.didChange(draft['dob']);
              }
            },
          ),
        ),
        for (final (key, label, items) in [
          ('sex', 'Sex', ['Male', 'Female', 'Intersex']),
          ('goal', 'Primary goal', goals),
        ])
          DropdownButtonFormField<String>(
            initialValue: draft[key],
            decoration: InputDecoration(labelText: label),
            items: [
              for (final v in items) DropdownMenuItem(value: v, child: Text(v)),
            ],
            onChanged: (v) => draft[key] = v,
            validator: (v) => v == null ? 'Choose an option' : null,
          ),
        gap,
        const Text('APPEARANCE'),
        const SizedBox(height: 8),
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 0, label: Text('System')),
            ButtonSegment(value: 1, label: Text('Light')),
            ButtonSegment(value: 2, label: Text('Dark')),
          ],
          selected: {widget.d['theme'] ?? 0},
          onSelectionChanged: (s) {
            widget.d['theme'] = draft['theme'] = s.first;
            widget.save();
          },
        ),
        gap,
        if (validationMessage != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              validationMessage!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
          const SizedBox(height: 8),
        ],
        action('Save profile', () {
          FocusScope.of(context).unfocus();
          final state = form.currentState!;
          if (!state.validate()) {
            setState(() {
              validationMessage =
                  'Complete all required fields above before saving.';
            });
            return;
          }
          state.save();
          widget.d.addAll(draft);
          widget.done();
        }),
      ],
    ),
  );
}

class Workout extends StatefulWidget {
  final Map w;
  final List history;
  final VoidCallback save;
  final ValueChanged<bool> finish;
  const Workout(this.w, this.history, this.save, this.finish, {super.key});
  @override
  State<Workout> createState() => _WorkoutState();
}

class _WorkoutState extends State<Workout> {
  final kg = TextEditingController(), count = TextEditingController();
  String? error;
  Map get w => widget.w;
  List get sets => w['sets'];
  List<String> get moves => plan[w['title']]!;
  String get move => moves[w['index']];
  String get unit => units(move);
  bool get weighted => unit.contains('kg');
  List get current => sets.where((e) => e['name'] == move).toList();
  @override
  void initState() {
    super.initState();
    fill();
  }

  void fill() {
    final past = previous(widget.history, move);
    final n = current.length;
    final last = n < past.length
        ? past[n]
        : n > 0
        ? current.last
        : null;
    kg.text = last?['kg'] ?? '';
    count.text = last?['count'] ?? '';
    error = null;
  }

  @override
  void dispose() {
    kg.dispose();
    count.dispose();
    super.dispose();
  }

  void log() {
    final reps = int.tryParse(count.text);
    if (reps == null ||
        reps < 1 ||
        (weighted && !validNumber(kg.text, zero: true))) {
      setState(() => error = 'Check your load and count.');
      return;
    }
    final summary = weighted
        ? '${kg.text} $unit × $reps'
        : '$reps ${unit == 'Seconds' ? 'sec' : 'reps'}';
    sets.add({
      'name': move,
      'summary': summary,
      'kg': kg.text,
      'count': count.text,
    });
    fill();
    widget.save();
  }

  @override
  Widget build(BuildContext context) {
    final past = previous(widget.history, move);
    final i = w['index'] as int;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text("${w['title']}   /   ${i + 1} OF ${moves.length}"),
        gap,
        display(move, 40),
        gap,
        if (past.isNotEmpty)
          Text("Last session · ${past.map((e) => e['summary']).join('  /  ')}"),
        for (final (index, e) in current.indexed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text("Set ${index + 1}    ${e['summary']}"),
            trailing: IconButton(
              tooltip: 'Remove set',
              icon: const Icon(Icons.undo),
              onPressed: () {
                sets.remove(e);
                fill();
                widget.save();
              },
            ),
          ),
        Row(
          children: [
            if (weighted)
              Expanded(
                child: TextField(
                  controller: kg,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(labelText: unit),
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: count,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: unit == 'Seconds' ? 'Seconds' : 'Reps',
                ),
              ),
            ),
          ],
        ),
        if (error != null) Text(error!),
        gap,
        action('Complete set', log),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final dir in [-1, 1])
              TextButton(
                onPressed: i + dir < 0 || i + dir >= moves.length
                    ? null
                    : () {
                        w['index'] = i + dir;
                        fill();
                        widget.save();
                      },
                child: Text(dir < 0 ? 'Previous' : 'Next exercise'),
              ),
          ],
        ),
        gap,
        OutlinedButton(
          onPressed: () async {
            final keep = sets.isNotEmpty;
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(
                  keep
                      ? 'Save ${sets.length} sets to history?'
                      : 'Discard empty workout?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(keep ? 'Save' : 'Discard'),
                  ),
                ],
              ),
            );
            if (ok == true && mounted) widget.finish(keep);
          },
          child: Text(
            sets.isEmpty ? 'Discard empty workout' : 'Finish workout',
          ),
        ),
      ],
    );
  }
}
