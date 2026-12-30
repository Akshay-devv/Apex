import 'package:apex/alerts.dart';
import 'package:apex/backup.dart';
import 'package:apex/cloud_sync.dart';
import 'package:apex/coaching.dart';
import 'package:apex/milestones.dart';
import 'package:apex/programmes.dart';
import 'package:apex/training.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main(){
  final date=DateTime(2026,12,30);
  const move=ExerciseSpec('Pull-up','Reps only');
  final workout=<String,dynamic>{'title':'Pull A','sets':[makeSet(move,null,6)],'date':'29/12/2026'};
  test('programmes respect frequency, equipment and rest days',(){
    for(final mode in ['Gym','Bodyweight','Home dumbbells']){
      for(int i=2;i<=6;i++){
        final plan=starterPlan(i,mode,'Beginner');
        expect(plan.where((r)=>!r.rest).length,i);
        expect(plan.length,7);
        for(final r in plan){
          expect(r.exercises.length,lessThanOrEqualTo(4));
          if(mode=='Bodyweight')expect(r.exercises.any((e)=>e.weighted),false);
        }
      }
    }
  });
  test('coaching needs a baseline and avoids stale progressions',(){
    expect(progression([],move,0,date),isNull);
    expect(progression([workout],move,0,date)?.count,6);
    expect(progression([workout,workout],move,0,date)?.count,7);
    expect(progression([workout],move,0,DateTime(2027,2))?.count,isNull);
    expect(progression([workout],move,1,date),isNull);
  });
  test('milestones unlock once and widget consent stays local',(){
    final data=<String,dynamic>{'name':'Test','height':'183','weight':'75','history':[workout],
      'widgetStats':true,'milestones':[<String,dynamic>{'name':'First pull-up','kind':'Exercise',
      'move':move.toJson(),'target':1,'unit':'reps'}]};
    expect(unlock(data,date),['First pull-up']);
    expect(unlock(data,date),isEmpty);
    expect(forServer(data)['widgetStats'],isNull);
    expect(prepareRestore(data)['widgetStats'],isNull);
    expect(data['widgetStats'],true);
    expect(decodeBackup(encodeBackup(data,date))['milestones'].first['completed'],'2026-12-30');
  });
  for(final accepted in [true,false]){
    testWidgets('Android notification choice $accepted', (tester)async{
      const bridge=MethodChannel('dev.akshay.apex/alerts');
      final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(bridge,(call)async=>accepted);
      addTearDown(()=>messenger.setMockMethodCallHandler(bridge,null));
      await tester.pumpWidget(const MaterialApp(home:Scaffold(body:Text('Today'))));
      final data=<String,dynamic>{};
      var saves=0;
      await offerAlerts(tester.element(find.text('Today')),data,()=>saves++);
      expect(saves,accepted?1:0);
      expect(data['alerts'],accepted?{'live':true,'rest':true}:null);
    });
  }
}
