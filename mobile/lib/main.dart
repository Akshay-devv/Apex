import 'milestones.dart';
import 'programmes.dart';
import 'account_tools.dart';
import 'quick.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'training.dart';
import 'week.dart';
import 'alerts.dart';
import 'apex_ui.dart';
import 'training_ui.dart';
import 'fuel.dart';
import 'fuel_ui.dart';
import 'health.dart';
import 'health_ui.dart';
import 'activity.dart';
import 'progress.dart';
import 'progress_ui.dart';
import 'backup_ui.dart';
import 'cloud_backend.dart';
import 'cloud_sync.dart';
import 'cloud_ui.dart';
import 'settings_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase, SupabaseClient, FlutterAuthClientOptions, AuthFlowType;

const channel = MethodChannel('dev.akshay.apex/state');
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
  SupabaseClient? client;
  if (configured) {
    try {
      final instance = await Supabase.initialize(
        url: projectUrl,
        publishableKey: publicKey,
        debug: false,
        authOptions: FlutterAuthClientOptions(
          authFlowType: AuthFlowType.pkce, localStorage: SessionVault(),
        ),
      );
      client = instance.client;
    } catch (_) {
      // Fail closed. Never open another account or upload the legacy row.
    }
  }
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: style(Brightness.light), darkTheme: style(Brightness.dark),
    home: CloudGate(client, (data, sync, email, suggestedName, signOut) =>
      Apex(data, sync: sync, email: email, suggestedName: suggestedName, signOut: signOut)),
  ));
}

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
  final JournalSync? sync;
  final String? email, suggestedName;
  final Future<void> Function()? signOut;
  const Apex(this.data, {this.sync, this.email, this.suggestedName, this.signOut, super.key});
  @override
  State<Apex> createState() => _ApexState();
}

class _ApexState extends State<Apex> with WidgetsBindingObserver {
  late Map<String, dynamic> _data = widget.data;
  Map<String, dynamic> get d => _data;
  List get history => d['history'] ??= [];
  Map? get active => d['active'];
  List<Routine> get programme => weeklyProgramme(d['programme']);
  final nav=GlobalKey<NavigatorState>();
  bool offered=false;
  bool settingUp=false;

  Future<void> choosePlan(BuildContext ctx) async {
    settingUp=true;
    final updated=await Navigator.push<Map<String,dynamic>>(ctx,MaterialPageRoute(builder:(_)=>ProgrammeSetup(d)));
    settingUp=false;
    if(!mounted)return;
    if(updated!=null){d.addAll(updated);save();}
    await deviceActions();
  }

  Future<void> deviceActions() async {
    final ctx=nav.currentState?.overlay?.context;
    if(!mounted||ctx==null||d['name']==null||settingUp)return;
    if(!offered){
      offered=true;
      await offerAlerts(ctx,d,save);
    }
    final shortcut=await takeShortcut();
    if(!mounted||!ctx.mounted||shortcut==null||nav.currentState!.canPop())return;
    if(shortcut=='apex.home'){setState(()=>tab=0);return;}
    await quickLog(ctx,d,save,quickTrain,choice:shortcut.split('.').last);
  }
  void quickTrain(){
    final now=DateTime.now();
    final r=programme[now.weekday-1];
    if(active!=null||r.rest||completions(history,programme,now).containsKey(r.day)){
      setState(()=>tab=1);
    }else{start(r);}
  }

  void privacy(BuildContext ctx){
    final sync=widget.sync!;
    showModalBottomSheet<void>(context:ctx,builder:(sheet)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
      ListTile(title:const Text('Export encrypted backup'),onTap:(){Navigator.pop(sheet);openBackup(ctx);}),
      ListTile(title:const Text('Clear device cache and sign out'),subtitle:const Text('Keeps the cloud journal. Only available when synced.'),
        onTap:sync.canExit&&!sync.hasRemoteChange&&sync.phase==SyncPhase.current&&outstanding==0&&!failed?()async{
          Navigator.pop(sheet);
          final yes=await showDialog<bool>(context:ctx,builder:(c)=>AlertDialog(title:const Text('Clear cache and sign out?'),
            actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),
              TextButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Sign out'))]));
          if(yes==true&&mounted&&sync.canExit&&outstanding==0&&!failed) {
            try{await widget.signOut!();}catch(_){if(ctx.mounted)ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content:Text('Sync and try again.')));}
          }
        }:null),
      ListTile(title:const Text('Delete my account'),onTap:(){
        Navigator.pop(sheet);
        Navigator.push(ctx,MaterialPageRoute(builder:(route)=>DeletePage(sync,widget.email!,
          ()=>mounted&&!failed&&!restoring&&outstanding==0&&!importingHealth&&!syncingSteps,
          ()=>Navigator.push(route,MaterialPageRoute(builder:(_)=>BackupPage(()=>d,restoreState,exportOnly:true))))));
      }),
    ])));
  }

  Timer? rollover;
  void scheduleRollover() {
    rollover?.cancel();
    final now = DateTime.now();
    rollover = Timer(DateTime(now.year, now.month, now.day + 1).difference(now), () {
      if (!mounted) return;
      setState(() {});
      syncAlerts(d);
      scheduleRollover();
    });
  }

  int tab = 0;
  bool showingHistory = false;
  bool restoring = false;
  bool failed = false;
  bool importingHealth = false;
  String healthStatus = '';
  bool syncingSteps = false;
  String stepsStatus = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) { scheduleRollover(); syncAlerts(d); deviceActions(); refreshHealth(); refreshSteps(); }
    });
  }
  @override
  void dispose() {
    rollover?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) { setState(() {}); scheduleRollover(); syncAlerts(d); deviceActions(); refreshHealth(); refreshSteps(); }
  }
  Future<void> refreshHealth() async {
    if (!mounted || restoring || importingHealth || !HealthStore(d).automatic) return;
    final source = d;
    setState(() => importingHealth = true);
    final result = await importPhoneSleep(HealthStore(source), DateTime.now());
    if (!mounted || !identical(source, d)) return;
    setState(() {
      importingHealth = false;
      healthStatus = result.status;
    });
    if (result.added > 0) save();
  }

  Future<void> refreshSteps() async {
    if (!mounted || restoring || syncingSteps || !ActivityStore(d).enabled) return;
    final source = d;
    setState(() => syncingSteps = true);
    final result = await importActivity(ActivityStore(source), DateTime.now());
    if (!mounted || !identical(source, d)) return;
    setState(() {
      syncingSteps = false;
      stepsStatus = result.status;
    });
    if (result.changed) save();
  }

  Future<void> queue = Future.value();
  int outstanding = 0;
  Future<void> persist(String snapshot) async {
    final sync = widget.sync;
    if (sync == null) {
      await channel.invokeMethod('save', snapshot);
    } else {
      await sync.save(snapshot);
      unawaited(sync.sync());
    }
  }

  void loadCloudCopy() {
    setState(() {
      _data = widget.sync!.snapshot;
      syncAlerts(d);
      tab = 0;
      showingHistory = false;
      importingHealth = syncingSteps = false;
      healthStatus = stepsStatus = '';
    });
  }

  void save() {
    if (restoring) return;
    final achieved=unlock(d,DateTime.now());
    if(achieved.isNotEmpty){
      if(d["haptics"]!=false)HapticFeedback.mediumImpact();
      final ctx=nav.currentState?.overlay?.context;
      if(ctx!=null)ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content:Text("Milestone unlocked · ${achieved.join(", ")}")));
    }
    setState(() {});
    syncAlerts(d);
    outstanding++;
    final snapshot = jsonEncode(d);
    queue = queue.then((_) async {
      try {
        await persist(snapshot);
        if (mounted && failed) setState(() => failed = false);
      } catch (_) {
        if (mounted) setState(() => failed = true);
      } finally {
        outstanding--;
        if (mounted && widget.sync != null) setState(() {});
      }
    });
  }

  Future<void> restoreState(Map<String, dynamic> next) async {
    if (restoring) throw StateError('Restore already in progress');
    restoring = true;
    try {
      // All earlier writes must finish before atomically replacing the row.
      await queue;
      await persist(jsonEncode(next));
      if (!mounted) return;
      setState(() {
        _data = next;
        syncAlerts(d);
        tab = 0;
        showingHistory = false;
        failed = false;
        importingHealth = false;
        syncingSteps = false;
        healthStatus = '';
        stepsStatus = '';
      });
    } catch (_) {
      restoring = false;
      if (mounted) save();
      rethrow;
    } finally {
      restoring = false;
    }
  }

  void openBackup(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => BackupPage(() => d, restoreState),
    ));
  }

  void editPersonalDetails(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(builder: (routeContext) =>
      Scaffold(
        appBar: AppBar(title: display('Personal details', 24)),
        body: SafeArea(child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Profile(d, () {
              save();
              Navigator.of(routeContext).pop();
            }, save, showAppearance: false, heading: false),
          ],
        )),
      ),
    ));
  }

  Widget? accountPanel({required bool account}) {
    if (widget.sync == null) return null;
    return SyncPanel(widget.sync!, widget.email!, widget.signOut!, loadCloudCopy,
      account: account,
      locked: restoring || failed || outstanding > 0 || importingHealth || syncingSteps);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey:nav,
    debugShowCheckedModeBanner: false,
    title: 'APEX',
    theme: style(Brightness.light),
    darkTheme: style(Brightness.dark),
    themeMode: ThemeMode.values[d['theme'] ?? 0],
    home: Builder(
      builder: (ctx) {
        final now = DateTime.now();
        final first = d['name'] == null;
        final done = completions(history, programme, now);
        final total = programme.where((r) => !r.rest).length;
        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            titleSpacing: 20,
            title: Row(children: [
              display('Apex', 26),
              const SizedBox(width: 8),
              Expanded(child: Text(
                MaterialLocalizations.of(ctx).formatShortDate(now).toUpperCase(),
                style: Theme.of(ctx).textTheme.bodyMedium,
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              )),
              if (!first)
                IconButton(
                  tooltip: tab == 5 ? 'Close settings' : 'Profile',
                  onPressed: () => setState(() => tab = tab == 5 ? 0 : 5),
                  icon: Icon(tab == 5 ? Icons.close : Icons.account_circle_outlined),
                ),
            ]),
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Padding(padding: EdgeInsets.symmetric(horizontal: 20),
                child: Divider(height: 1)),
            ),
          ),
          body: SafeArea(
            child: ListView(
              key: ValueKey(
                first ? 'setup' : tab == 1 && active != null ? 'workout' : tab.toString(),
              ),
              padding: const EdgeInsets.all(20),
              children: [
                if (failed)
                  TextButton(
                    onPressed: save,
                    child: const Text('Changes unsaved. Tap to retry.'),
                  ),
                if (widget.sync != null && (first || tab != 5))
                  accountPanel(account: first)!,
                if (first) ...[
                  TextButton(onPressed: () => openBackup(ctx), child: const Text('Restore existing backup')),
                  Profile(d, () {
                    tab = 0;
                    save();
                    if(widget.sync!=null) choosePlan(ctx);
                  }, save, suggestedName: widget.suggestedName),
                ] else if (tab == 5)
                  SettingsPage(d,
                    programme:active==null?()=>choosePlan(ctx):null,
                    privacy:widget.sync==null?null:()=>privacy(ctx),
                    account: accountPanel(account: true),
                    editProfile: () => editPersonalDetails(ctx),
                    backup: () => openBackup(ctx),
                    save: save,
                    refreshHealth: refreshHealth,
                    refreshSteps: refreshSteps,
                    importingHealth: importingHealth,
                    syncingSteps: syncingSteps,
                    healthStatus: healthStatus,
                    stepsStatus: stepsStatus,
                  )
                else if (tab == 2)
                  FuelPage(FuelStore(d), save)
                else if (tab == 3)
                  HealthPage(HealthStore(d), save, refreshHealth, importingHealth, healthStatus,
                    refreshSteps, syncingSteps, stepsStatus)
                else if (tab == 4) ...[
                  if (showingHistory) ...[
                    TextButton(onPressed: () => setState(() => showingHistory = false),
                      child: const Text('Back to progress')),
                    TrainingHistory(history, save),
                  ] else
                    ProgressPage(d, save, () => setState(() => showingHistory = true)),
                ] else if (tab == 1 && active != null)
                  Workout(active!, history, save, finishWorkout, library: library,
                    preferences:d, slot: slotFor(active!, programme), updateProgramme: updateProgramme)
                else if (tab == 1) ...[
                  display('My programme'),
                  const SizedBox(height: 8),
                  Text('${done.length} / $total COMPLETED THIS WEEK'),
                  TweenAnimationBuilder<double>(
                    tween:Tween(end:done.length.toDouble()),
                    duration:d['motion']==false||MediaQuery.disableAnimationsOf(ctx)?Duration.zero:const Duration(milliseconds:240),
                    builder:(_,n,child)=>ApexTargetBar(n,total.toDouble(),'Weekly workouts')),
                  gap,
                  for (final routine in programme) ...[
                    const Divider(),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Text(days[routine.day - 1].toUpperCase()),
                      title: display(routine.title, 23),
                      subtitle: Text(
                        done.containsKey(routine.day) ? 'Completed · View summary' :
                        routine.rest ? 'Rest day' : '${routine.exercises.length} exercises',
                      ),
                      trailing: done.containsKey(routine.day)
                          ? const Icon(Icons.check_circle, color: Colors.green, semanticLabel: 'Completed')
                          : IconButton(
                        tooltip: 'Edit ${days[routine.day - 1]} programme',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => editRoutine(ctx, routine),
                      ),
                      onTap: () => done.containsKey(routine.day)
                          ? showSummary(ctx, done[routine.day]!)
                          : routine.rest
                          ? editRoutine(ctx, routine)
                          : start(routine),
                    ),
                  ],
                ] else
                  ...home(now),
              ],
            ),
          ),
          floatingActionButton:!first&&tab==0?FloatingActionButton(
            tooltip:'Quick log',backgroundColor:flame,foregroundColor:Colors.black,
            onPressed:()=>quickLog(ctx,d,save,quickTrain),child:const Icon(Icons.add)):null,
          bottomNavigationBar: first
              ? null
              : NavigationBar(
                  selectedIndex: tab == 5 ? 0 : tab,
                  height: 72,
                  indicatorColor: flame,
                  onDestinationSelected: (i) => setState(() { tab = i; if (i == 4) showingHistory = false; }),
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
                      icon: Icon(Icons.restaurant_outlined),
                      label: 'Fuel',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.favorite_border),
                      label: 'Health',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.bar_chart),
                      label: 'Progress',
                    ),
                  ],
                ),
        );
      },
    ),
  );
  void showSummary(BuildContext ctx, Map workout) {
    showDialog<void>(context: ctx, builder: (c) => AlertDialog(
      scrollable: true, title: Text(workout['title'].toString()),
      content: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text("Completed ${workout['date']} · Read only"),
        const Divider(),
        for (final entry in (workout['sets'] as List).whereType<Map>())
          Text("${entry['name']} · ${exerciseSummary(entry)}"),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close'))],
    ));
  }

  void start(Routine routine) {
    if (completions(history, programme, DateTime.now()).containsKey(routine.day)) return;
    if (routine.rest) return;
    if (active == null) d['active'] = newWorkout(routine, DateTime.now());
    tab = 1;
    save();
  }

  List<ExerciseSpec> get library {
    final byKey = <String, ExerciseSpec>{};
    for (final exercise in [
      ...exerciseLibrary(),
      for (final r in programme) ...r.exercises,
      for (final workout in history)
        if (workout is Map && workout['sets'] is List)
          for (final set in workout['sets'])
            if (set is Map)
              ExerciseSpec(set['name'].toString(), setUnit(set)),
    ]) {
      byKey[exercise.key] = exercise;
    }
    return byKey.values.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  Future<void> editRoutine(BuildContext ctx, Routine routine) async {
    final edited = await Navigator.of(ctx).push<Routine>(
      MaterialPageRoute(builder: (_) => RoutineEditor(routine, library)),
    );
    if (!mounted || edited == null) return;
    updateProgramme(edited);
    save();
  }

  void updateProgramme(Routine edited) {
    final list = programme;
    list[edited.day - 1] = edited;
    d['programme'] = list.map((r) => r.toJson()).toList();
  }

  void finishWorkout(bool keep) {
    final completed = active;
    if (completed == null) return;
    if (keep) {
      final now = DateTime.now();
      final elapsed = elapsedSeconds(completed, now);
      completed['date'] = "${now.day}/${now.month}/${now.year}";
      completed['completedAt'] = now.toUtc().toIso8601String();
      if (elapsed != null) completed['durationSeconds'] = elapsed;
      completed.remove('restUntil');
      final slot = slotFor(completed, programme);
      if (slot != null) completed['slot'] = slot;
      history.add(completed);
      if(d['haptics']!=false) HapticFeedback.mediumImpact();
      tab = 4;
      showingHistory = true;
    }
    d.remove('active');
    save();
  }

  List<Widget> home(DateTime date) {
    final today = programme[date.weekday - 1];
    final done = completions(history, programme, date).containsKey(today.day);
    final rest = today.rest;
    final title = active?['title']?.toString() ?? today.title;
    final inProgress = active != null;
    final fuel = FuelStore(d).day(date);
    final health = HealthStore(d).day(date);
    final activity = ActivityStore(d).day(date);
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
                  Text(
                    inProgress
                        ? 'SESSION IN PROGRESS'
                        : done ? 'COMPLETED THIS WEEK' : rest
                            ? 'REST DAY'
                            : '${today.exercises.length} EXERCISES',
                  ),
                  gap,
                  action(
                    inProgress
                        ? 'Resume workout'
                        : done ? 'View programme' : rest ? 'Programme' : 'Start workout',
                    () => inProgress || rest || done
                        ? setState(() => tab = 1)
                        : start(today),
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
      const Divider(),
      Row(children: [
        Expanded(child: display('Fuel today', 27)),
        TextButton(onPressed: () => setState(() => tab = 2), child: const Text('Log food')),
      ]),
      for (final (label, value) in [
        ('ENERGY', '${quantity(fuel.total.energy)} kcal'),
        ('PROTEIN', '${quantity(fuel.total.protein)} g'),
        ('WATER', '${quantity(fuel.waterTotal)} mL'),
      ]) ...[
        const Divider(),
        Row(children: [Expanded(child: Text(label)), display(value, 28)]),
      ],
      gap,
      const Divider(),
      Row(children: [
        Expanded(child: display('Health today', 27)),
        TextButton(onPressed: () => setState(() => tab = 3), child: const Text('Open health')),
      ]),
      Row(children: [
        const Expanded(child: Text('STEPS')),
        display(activity.steps?.toString() ?? '—', 28),
      ]),
      const Divider(),
      Row(children: [
        Expanded(child: Text(health.isManual ? 'SLEEP' : 'SLEEP • ESTIMATE')),
        display(health.sleepMinutes == null ? '—' : sleepDuration(health.sleepMinutes!), 28),
      ]),
      const Divider(),
      Row(children: [
        const Expanded(child: Text('RECOVERY • ENERGY')),
        display(health.recovery == null ? '—' : '${health.recovery!.energy}/5', 28),
      ]),
      gap,
      Wrap(
        spacing: 0,
        runSpacing: 28,
        children: [
          for (final pair in [
            ('${ProgressStore(d).latestWeight(date) == null ? d['weight'] : quantity(ProgressStore(d).latestWeight(date)!)} kg', 'BODY WEIGHT'),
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
  final String? suggestedName;
  final bool showAppearance, heading;
  const Profile(this.d, this.done, this.save, {this.suggestedName, this.showAppearance = true,
    this.heading = true, super.key});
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
        if (widget.heading) ...[display('Your profile'), gap],
        for (final (key, label) in [
          ('name', 'Name'),
          ('height', 'Height (cm)'),
          ('weight', 'Weight (kg)'),
        ])
          TextFormField(
            initialValue: draft[key] ?? (key == 'name' ? widget.suggestedName : null),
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
        if (widget.showAppearance) ...[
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
        ],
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
          for (final key in ['name', 'height', 'weight', 'dob', 'sex', 'goal', if (widget.showAppearance) 'theme']) {
            if (draft.containsKey(key)) widget.d[key] = draft[key];
          }
          widget.done();
        }),
      ],
    ),
  );
}

