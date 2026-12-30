import 'activity.dart';
import 'fuel.dart';
import 'health.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'training.dart';
import 'week.dart';

const _bridge = MethodChannel('dev.akshay.apex/alerts');
const alertTypes = {
  'live': ('Live workout', -1),
  'rest': ('Rest timer finished', -1),
  'train': ('Workout on training days', 1080),
  'water': ('Hydration', 900),
  'bed': ('Bedtime', 1350),
  'recap': ('Monday recap', 540),
};

Map<String, dynamic> alertPayload(Map<String,dynamic> data, DateTime now) {
  final prefs = data['alerts'];
  if (prefs is! Map || !alertTypes.keys.any((k) => prefs[k] == true)) return {};
  final w = data['active'];
  final plan = weeklyProgramme(data['programme']);
  final history = data['history'] as List? ?? [];
  final done = completions(history, plan, now);
  final last = completions(history, plan, DateTime(now.year, now.month, now.day - now.weekday));
  final moves = w is Map ? sessionExercises(w) : <ExerciseSpec>[];
  final current = moves.isEmpty ? null : moves[(w['index'] as int? ?? 0).clamp(0,moves.length-1)];
  return {
    for (final entry in alertTypes.entries)
      if (prefs[entry.key] == true)
        entry.key: prefs['${entry.key}Time'] ?? entry.value.$2,
    'days': [for (final r in plan) if (!r.rest) r.day],
    'done': done.keys.toList(),
    'monday': monday(now).millisecondsSinceEpoch,
    'previous': last.length,
    if (w is Map && current != null) ...{
      'start': DateTime.tryParse(w['startedAt'].toString())?.millisecondsSinceEpoch,
      'until': DateTime.tryParse(w['restUntil'].toString())?.millisecondsSinceEpoch,
      'session': "${w['title']} · ${current.name} · ${setsFor(w['sets'], current).length} sets",
    },
  };
}

Future<bool> syncAlerts(Map<String,dynamic> data) async {
  try {
    final now=DateTime.now();
    final fuel=FuelStore(data).day(now);
    final stats={
      'Steps':'${ActivityStore(data).day(now).steps ?? "No"} steps',
      'Protein':'${quantity(fuel.total.protein)} g protein',
      'Water':'${quantity(fuel.waterTotal)} mL water',
      'Sleep':HealthStore(data).day(now).sleepMinutes==null?'No sleep logged':sleepDuration(HealthStore(data).day(now).sleepMinutes!),
      'Workouts':'${completions(data['history']??[],weeklyProgramme(data['programme']),now).length} workouts this week',
    };
    final compact=stats[data['widgetMetric']]??stats['Steps']!;
    await _bridge.invokeMethod('widget',data['name']==null?<String,String>{}:{
      'day':dayKey(now),'theme':data['widgetTheme']??'Dark',
      'title':data['widgetStats']==true?weeklyProgramme(data['programme'])[now.weekday-1].title.toUpperCase():'TODAY',
      'compact':data['widgetStats']==true?compact:'Open APEX',
      'values':data['widgetStats']==true?'$compact · ${stats[data['widgetMetric']=='Water'?'Protein':'Water']}':'Quick log',
    });
    return await _bridge.invokeMethod<bool>('sync', alertPayload(data, DateTime.now())) ?? false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

class AlertSettings extends StatefulWidget {
  final Map<String,dynamic> data;
  final VoidCallback save;
  const AlertSettings(this.data,this.save,{super.key});
  @override
  State<AlertSettings> createState() => _AlertSettingsState();
}

class _AlertSettingsState extends State<AlertSettings> with WidgetsBindingObserver {
  bool? allowed;
  Map get prefs => widget.data['alerts'] ??= <String,dynamic>{};
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  Future<void> refresh() async {
    final ok = await syncAlerts(widget.data);
    if (mounted) setState(() => allowed = ok);
  }
  void change(String key, Object value) {
    setState(() => prefs[key] = value);
    widget.save();
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notifications')),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
      if (allowed == false)
        OutlinedButton(onPressed: () async {
          try { await _bridge.invokeMethod('permission'); } on PlatformException { return; }
          if (mounted) await refresh();
        }, child: const Text('Allow notifications on this device')),
      const Text('Choose which alerts to receive. Reminders use local time and may be delayed by battery saving.'),
      for (final entry in alertTypes.entries) ...[
        SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(entry.value.$1),
          value: prefs[entry.key] == true,
          onChanged: allowed == true || prefs[entry.key] == true
              ? (v) => change(entry.key,v) : null),
        if (prefs[entry.key] == true && entry.value.$2 >= 0)
          timeRow('${entry.key}Time',entry.value.$2),
      ],
    ])),
  );
  Widget timeRow(String key,int fallback) {
    final n = prefs[key] as int? ?? fallback;
    final time = TimeOfDay(hour: n ~/ 60, minute: n % 60);
    return ListTile(title: Text(time.format(context)), trailing: const Icon(Icons.schedule),
      onTap: () async {
        final next = await showTimePicker(context: context, initialTime: time);
        if (mounted && next != null) change(key,next.hour * 60 + next.minute);
      });
  }
}

Future<String?> takeShortcut() async {
  try{return await _bridge.invokeMethod<String>('shortcut');}
  on MissingPluginException{return null;} on PlatformException{return null;}
}

Future<void> offerAlerts(BuildContext context,Map<String,dynamic> data,VoidCallback save) async {
  final prefs=data['alerts'];
  if(prefs is Map && prefs.keys.any(alertTypes.containsKey)) {
    final alreadyAllowed=await syncAlerts(data);
    if(alreadyAllowed || !context.mounted || !alertTypes.keys.any((k)=>prefs[k]==true)) return;
  }
  try{
    final result=await _bridge.invokeMethod<Object>('offer');
    if(!context.mounted)return;
    var accepted=result==true;
    if(result=='ask'){
      accepted=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
        title:const Text('Enable workout alerts?'),
        content:const Text('See your live workout and get an alert when your rest ends. Change reminders in Settings anytime.'),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Later')),
          FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Enable')),
        ]))==true;
    }
    if(accepted && context.mounted){
      if(prefs is! Map || prefs.isEmpty)data['alerts']=<String,dynamic>{'live':true,'rest':true};
      save();
    }
  }on MissingPluginException{return;}on PlatformException{return;}
}
