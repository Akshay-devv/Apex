import 'package:apex/alerts.dart';
import 'package:apex/insights.dart';
import 'package:apex/training.dart';
import 'package:apex/week.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final tuesday = DateTime(2026,12,29);
  final plan = defaultProgramme();
  test('a late completion locks the planned slot until next Monday', () {
    final w = newWorkout(plan.first,tuesday)..['date']='29/12/2026';
    expect(completions([w,w],plan,tuesday).keys,[1]);
    expect(completions([w],plan,DateTime(2027,1,3)).keys,[1]);
    expect(completions([w],plan,DateTime(2027,1,4)),isEmpty);
    w.remove('slot');
    expect(slotFor(w,plan),1);
    expect(slotFor(w,[...plan,plan.first]),isNull);
  });
  test('swap pulldown for row without losing prior work, order or timer', () {
    final w = newWorkout(plan[1],tuesday)..['index']=2..['restUntil']='deadline';
    final moves = sessionExercises(w);
    (w['sets'] as List).add(makeSet(moves.first,30,8));
    expect(updateMoves(w,moves.sublist(1)),isFalse);
    expect(updateMoves(w,[]),isFalse);
    moves[2] = const ExerciseSpec('Seated cable row','kg');
    expect(updateMoves(w,moves),isTrue);
    expect(updateMoves(w,moves.reversed.toList()),isTrue);
    expect(sessionExercises(w)[w['index']].name,'Seated cable row');
    expect(w['restUntil'],'deadline');
    expect((w['sets'] as List).length,1);
    expect(plan[1].exercises[2].name,'Cable lat pulldown');
  });
  test('strength records use best assistance and distinguish unknown moves', () {
    final move=plan[1].exercises.first;
    final log=StrengthLog([{'date':'29/12/2026','sets':[
      makeSet(move,20,5), makeSet(move,15,4),
      makeSet(const ExerciseSpec('Custom','kg'),10,8),
    ]}],tuesday,tuesday);
    expect(log.counts,{'Back':2,'Other':1});
    expect(recordedLoad(log.records(move).single.$2),15);
  });
  test('no alerts by default and training reminders skip completed slots', () {
    expect(alertPayload({},tuesday),isEmpty);
    final payload=alertPayload({'alerts':{'train':true,'bed':false},
      'history':[{'date':'29/12/2026','slot':1}]},tuesday);
    expect(payload['train'],1080);
    expect(payload.containsKey('bed'),isFalse);
    expect(payload['done'],[1]);
    expect(payload['days'],[1,2,3,4,5,6]);
  });
}
