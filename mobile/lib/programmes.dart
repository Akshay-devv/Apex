import 'package:material_ui/material_ui.dart';
import 'training.dart';
import 'apex_ui.dart';

List<Routine> starterPlan(int days,String equipment,String level){
  final slots=const {2:[1,4],3:[1,3,5],4:[1,2,4,5],5:[1,2,3,5,6],6:[1,2,3,4,5,6]}[days]!;
  final gym=defaultProgramme();
  final result=<Routine>[for(int i=1;i<=7;i++) Routine(i,'Rest',[])];
  for(final (i,slot) in slots.indexed){
    final a=i.isEven;
    final full=days<=3;
    final body=equipment=='Bodyweight';
    final home=equipment=='Home dumbbells';
    final push=body?'Push-up':home?'Dumbbell bench press':'Flat bench press';
    final pull=body?'Prone Y raise':home?'Dumbbell row':'Seated cable row';
    final squat=body?'Bodyweight squat':'Goblet squat';
    final hinge=body?'Glute bridge':'Dumbbell Romanian deadlift';
    final lower=days==4?!a:days==5&&(i==1||i==4);
    final split=days==6 && !body && !home;
    final name=split?gym[i].title:full?'Full body ${i+1}':days==6?
      '${["Push","Pull","Legs"][i%3]} ${i<3?"A":"B"}':'${lower?"Lower":"Upper"} ${i+1}';
    final moves=split?gym[i].exercises.map((e)=>e.name).toList():
      full?[squat,push,pull,hinge,a?'Plank':'Side plank']:
      lower||days==6&&i%3==2?[squat,hinge,body?'Reverse lunge':'Calf raise','Plank']:
      days==6&&i%3==0?[push,body?'Pike push-up':'Shoulder press','Plank']:
      days==6?[pull,body?'Reverse snow angel':'Hammer curl','Side plank']:
      [push,pull,body?'Pike push-up':'Shoulder press',body?'Reverse snow angel':'Hammer curl','Side plank'];
    result[slot-1]=Routine(slot,name,[for(final move in moves.take(level=='Beginner'?4:moves.length))
      ExerciseSpec(move,move=='Dumbbell row'?'kg per hand':
        body&&units(move)!='Seconds'?'Reps only':units(move))]);
  }
  return result;
}

class ProgrammeSetup extends StatefulWidget {
  final Map data;
  const ProgrammeSetup(this.data,{super.key});
  @override
  State<ProgrammeSetup> createState()=>_ProgrammeSetupState();
}
class _ProgrammeSetupState extends State<ProgrammeSetup>{
  late String level=widget.data['experience']??'Beginner',equipment=widget.data['equipment']??'Gym';
  late int days=widget.data['trainingDays']??3;
  int step=0;
  @override
  Widget build(BuildContext context){
    final plan=starterPlan(days,equipment,level);
    return Scaffold(appBar:AppBar(title:const Text('Your programme'),actions:[
      TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Skip'))]),
      body:SafeArea(child:ListView(padding:const EdgeInsets.all(20),children:[
        LinearProgressIndicator(value:(step+1)/2,color:flame),gap,
        if(step==0)...[
          display('How do you train?',38),gap,
          const ApexSectionLabel('Experience'),
          Wrap(spacing:6,children:[for(final x in ['Beginner','Intermediate','Advanced'])
            ChoiceChip(label:Text(x),selected:x==level,onSelected:(_)=>setState(()=>level=x))]),
          const ApexSectionLabel('Days per week'),
          Wrap(spacing:6,children:[for(int i=2;i<=6;i++)
            ChoiceChip(label:Text('$i'),selected:i==days,onSelected:(_)=>setState(()=>days=i))]),
          const ApexSectionLabel('Equipment'),
          Wrap(spacing:6,children:[for(final x in ['Gym','Home dumbbells','Bodyweight'])
            ChoiceChip(label:Text(x),selected:x==equipment,onSelected:(_)=>setState(()=>equipment=x))]),
          gap,action('Preview programme',()=>setState(()=>step=1)),
        ]else ...[
          display('Your week'),Text('$level · $equipment'),
          for(final r in plan)ListTile(contentPadding:EdgeInsets.zero,leading:Text(['Mon','Tue','Wed','Thu','Fri','Sat','Sun'][r.day-1]),
            title:Text(r.title),subtitle:r.rest?null:Text(r.exercises.map((e)=>e.name).join(' · '))),
          const Text('This replaces your weekly template. Saved sessions stay unchanged. Edit individual days in Train.'),
          gap,action('Use this programme',()=>Navigator.pop(context,<String,dynamic>{
            'experience':level,'equipment':equipment,'trainingDays':days,'programme':plan.map((r)=>r.toJson()).toList()})),
          TextButton(onPressed:()=>setState(()=>step=0),child:const Text('Change preferences')),
        ],
      ])));
  }
}
