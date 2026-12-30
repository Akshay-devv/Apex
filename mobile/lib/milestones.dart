import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'apex_ui.dart';
import 'training.dart';
import 'training_ui.dart';
import 'fuel.dart';
import 'week.dart';
import 'progress.dart';

const goalKinds=['Workouts','Training weeks','Exercise','Walking km','Activity minutes','Custom'];

double attained(Map data,Map goal){
  final sessions=(data['history'] as List? ?? []).whereType<Map>();
  switch(goal['kind']){
    case 'Workouts': return sessions.length.toDouble();
    case 'Training weeks': return sessions.map(workoutDay).whereType<DateTime>().map(monday).toSet().length.toDouble();
    case 'Exercise':
      final spec=ExerciseSpec.read(goal['move']);
      if(spec==null)return 0;
      double best=0;
      for(final w in sessions){
        for(final entry in setsFor(w['sets'],spec)){
          final value=goal['measure']=='Load'?(recordedLoad(entry)??0.0):(recordedCount(entry)??0).toDouble();
          if(value>best)best=value;
        }
      }
      return best;
    case 'Walking km':
    case 'Activity minutes':
      double sum=0;
      final days=data['activity']?['days'] as Map?;
      if(days!=null){
        for(final d in days.values){
          for(final e in (d['entries'] as List? ?? [])){
            if(goal['kind']=='Activity minutes'){sum+=(e['minutes'] as num).toDouble();}
            else if(e['type']=='Walk'){sum+=(e['km'] as num? ?? 0).toDouble();}
          }
        }
      }
      return sum;
    default:return goal['checked']==true?1:0;
  }
}

List<String> unlock(Map data,DateTime now){
  final result=<String>[];
  for(final g in (data['milestones'] as List? ?? []).whereType<Map>()){
    if(g['completed']==null && attained(data,g)>=(g['target'] as num)){
      g['completed']=dayKey(now);
      result.add(g['name']);
    }
  }
  return result;
}

class Milestones extends StatefulWidget{
  final Map<String,dynamic> data;
  final VoidCallback save;
  const Milestones(this.data,this.save,{super.key});
  @override
  State<Milestones> createState()=>_MilestonesState();
}
class _MilestonesState extends State<Milestones>{
  List get goals=>widget.data['milestones']??=[];
  Future<void> add()async{
    final result=await Navigator.push<Map<String,dynamic>>(context,MaterialPageRoute(builder:(_)=>NewGoal(widget.data)));
    if(!mounted||result==null)return;
    setState(()=>goals.add(result));
    widget.save();
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Milestones')),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(20),children:[
      action('Create milestone',add),gap,
      if(goals.isEmpty)const Text('Set a personal target. Progress includes your existing logs.'),
      for(final done in [false,true])...[
        if(goals.any((g)=>(g['completed']!=null)==done)) display(done?'Achieved':'In progress',28),
        for(final g in goals.where((g)=>(g['completed']!=null)==done))...[
          const Divider(),
          ListTile(contentPadding:EdgeInsets.zero,title:Text(g['name']),
            subtitle:Text(done?"Achieved · ${g['completed']}":"${quantity(attained(widget.data,g))} / ${quantity(g['target'])} ${g['unit']}${g['date']==null?'':' · '+g['date']}"),
            trailing:done?IconButton(tooltip:'Copy achievement',icon:const Icon(Icons.copy),onPressed:(){
              Clipboard.setData(ClipboardData(text:"APEX · ${g['name']} · ${g['completed']}"));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Copied for sharing')));
            }):IconButton(icon:const Icon(Icons.close),tooltip:'Remove milestone',onPressed:()async{
              final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Remove milestone?'),actions:[
                TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),
                TextButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Remove'))]));
              if(mounted&&ok==true){setState(()=>goals.remove(g));widget.save();}
            })),
          if(!done) ApexTargetBar(attained(widget.data,g),(g['target'] as num).toDouble(),g['name']),
          if(!done&&g['kind']=='Custom')TextButton(onPressed:(){setState(()=>g['checked']=true);widget.save();},child:const Text('Mark achieved')),
        ],
      ]
    ])));
}
class NewGoal extends StatefulWidget{
  final Map data;
  const NewGoal(this.data,{super.key});
  @override
  State<NewGoal> createState()=>_NewGoalState();
}
class _NewGoalState extends State<NewGoal>{
  String kind='Workouts',name='',input='',measure='Count';
  ExerciseSpec? move;
  DateTime? date;
  @override
  Widget build(BuildContext context){
    final custom=kind=='Custom',exercise=kind=='Exercise';
    final target=custom?1.0:double.tryParse(input);
    final unit=exercise?(measure=='Load'?move?.unit??'kg':move?.unit=='Seconds'?'seconds':'reps'):custom?'goal':kind.toLowerCase();
    final valid=target!=null&&target.isFinite&&target>0&&(!exercise||move!=null)&&(!custom||name.isNotEmpty)
      &&(unit.contains('kg')||kind=='Walking km'||target%1==0);
    return Scaffold(appBar:AppBar(title:const Text('New milestone')),body:SafeArea(child:ListView(padding:const EdgeInsets.all(20),children:[
      DropdownButton<String>(isExpanded:true,value:kind,items:[for(final k in goalKinds) DropdownMenuItem(value:k,child:Text(k))],
        onChanged:(v)=>setState(()=>kind=v!)),
      if(kind=='Training weeks')const Text('Counts distinct weeks with at least one saved session.'),
      if(kind=='Walking km')const Text('Distance from recorded walks.'),
      if(exercise)...[
        OutlinedButton(onPressed:()async{
          final m=await Navigator.push<ExerciseSpec>(context,MaterialPageRoute(builder:(_)=>ExercisePicker([
            ...exerciseLibrary(),for(final r in weeklyProgramme(widget.data['programme']))...r.exercises.where((x)=>!exerciseLibrary().any((y)=>x.key==y.key))])));
          if(mounted&&m!=null)setState((){move=m;measure='Count';});
        },child:Text(move?.name??'Select exercise')),
        if(move?.weighted==true&&move?.unit!='Assistance (kg)')SwitchListTile(title:const Text('Track load instead of reps'),
          value:measure=='Load',onChanged:(v)=>setState(()=>measure=v?'Load':'Count')),
      ],
      TextField(maxLength:60,decoration:InputDecoration(labelText:custom?'Milestone name':'Name (optional)'),onChanged:(v)=>setState(()=>name=v.trim())),
      if(!custom)TextField(keyboardType:const TextInputType.numberWithOptions(decimal:true),
        decoration:InputDecoration(labelText:'Target ($unit)'),onChanged:(v)=>setState(()=>input=v)),
      TextButton(onPressed:()async{
        final next=await showDatePicker(context:context,firstDate:DateTime.now(),lastDate:DateTime(DateTime.now().year+20));
        if(mounted)setState(()=>date=next);
      },child:Text(date==null?'Add target date (optional)':dayKey(date!))),
      FilledButton(onPressed:valid?()=>Navigator.pop(context,<String,dynamic>{
        'kind':kind,'target':target,'name':name.isEmpty?"${exercise?move!.name:kind} · ${quantity(target!)} $unit":name,
        'unit':unit,'measure':measure,if(exercise)'move':move!.toJson(),if(date!=null)'date':dayKey(date!),
      }):null,child:const Text('Create milestone')),
    ])));
  }
}
