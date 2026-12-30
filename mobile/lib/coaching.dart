import 'training.dart';
import 'progress.dart';

typedef Suggestion = ({String text, int? count, String? kg});

Suggestion? progression(List history, ExerciseSpec move, int index, DateTime now){
  final sessions=history.whereType<Map>().where((w)=>w['sets'] is List &&
    setsFor(w['sets'],move).isNotEmpty).toList().reversed.take(2).toList();
  if(sessions.isEmpty)return null;
  final day=workoutDay(sessions.first);
  final latest=setsFor(sessions.first['sets'],move);
  if(index>=latest.length)return null;
  if(day==null || now.difference(day).inDays>=21){
    return (text:'Returning after a break? Start at a comfortable effort and reassess.',count:null,kg:null);
  }
  final entry=latest[index];
  final count=recordedCount(entry);
  if(count==null || move.weighted&&recordedLoad(entry)==null)return null;
  final old=sessions.length<2?<Map>[]:setsFor(sessions.last['sets'],move);
  final stable=old.length>index && recordedCount(old[index])==count &&
    (!move.weighted || recordedLoad(old[index])==recordedLoad(entry));
  final add=stable&&move.unit!='Seconds'&&count<12;
  final target=count+(add?1:0);
  final unit=move.unit=='Seconds'?'seconds':'reps';
  final detail=add?'Try $target reps only if the previous set felt comfortable.':
    stable&&count>=12&&move.weighted&&move.unit!='Assistance (kg)'?
      'Two consistent sessions. If comfortable, consider the smallest load increase or repeat $count reps.':
      'Match $target $unit at a comfortable effort.';
  return (text:detail,count:target,kg:entry['kg']?.toString());
}
