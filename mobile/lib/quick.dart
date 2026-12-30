import 'package:material_ui/material_ui.dart';
import 'fuel.dart';
import 'fuel_ui.dart';
import 'progress.dart';
import 'progress_ui.dart';
import 'health.dart';
import 'health_ui.dart';

Future<void> quickLog(BuildContext context, Map<String,dynamic> data, VoidCallback save,
    VoidCallback train,{String? choice}) async {
  choice??=await showModalBottomSheet<String>(context:context,builder:(c)=>SafeArea(child:SingleChildScrollView(child:Column(
    mainAxisSize:MainAxisSize.min,children:[
      for(final item in [('water','Add water'),('food','Log food'),('weight','Log weight'),('sleep','Log sleep'),('train','Open workout')])
        ListTile(title:Text(item.$2),onTap:()=>Navigator.pop(c,item.$1)),
    ]))));
  if(!context.mounted || choice==null)return;
  final date=dayOnly(DateTime.now());
  final fuel=FuelStore(data);
  final health=HealthStore(data);
  final progress=ProgressStore(data);
  VoidCallback undo;
  switch(choice){
    case 'train':train();return;
    case 'water':
      final value=await showDialog<double>(context:context,builder:(_)=>const WaterDialog());
      if(value==null||!context.mounted)return;
      final index=fuel.day(date).water.length;
      fuel.addWater(date,value);
      undo=(){if(fuel.day(date).water.length==index+1&&fuel.day(date).water.last==value)fuel.undoWater(date);};
    case 'weight':
      final old=progress.weight(date);
      final value=await showDialog<double>(context:context,builder:(_)=>WeightDialog(old));
      if(value==null||!context.mounted)return;
      progress.setWeight(date,value);
      undo=(){if(progress.weight(date)==value)progress.setWeight(date,old);};
    case 'sleep':
      final old=health.day(date).manualMinutes;
      final value=await showDialog<int>(context:context,builder:(_)=>ManualSleepDialog(old));
      if(value==null||!context.mounted)return;
      health.setManual(date,value);
      undo=(){if(health.day(date).manualMinutes==value)health.setManual(date,old);};
    case 'food':
      final meal=await showDialog<String>(context:context,builder:(c)=>SimpleDialog(
        title:const Text('Meal'),children:[for(final m in mealNames) SimpleDialogOption(onPressed:()=>Navigator.pop(c,m),child:Text(m))]));
      if(meal==null||!context.mounted)return;
      final selected=await Navigator.push<Food>(context,MaterialPageRoute(builder:(_)=>FoodPicker(fuel,save)));
      if(selected==null||!context.mounted)return;
      final e=await Navigator.push<FoodEntry>(context,MaterialPageRoute(builder:(_)=>PortionPage(selected,meal)));
      if(e==null||!context.mounted)return;
      final index=fuel.day(date).entries.length;
      fuel.addEntry(date,e);
      undo=(){final list=fuel.day(date).entries;if(index<list.length&&list[index].toJson().toString()==e.toJson().toString())fuel.removeEntry(date,index);};
    default:return;
  }
  save();
  if(!context.mounted)return;
  ScaffoldMessenger.of(context)..clearSnackBars()..showSnackBar(SnackBar(content:const Text('Saved for today'),
    action:SnackBarAction(label:'Undo',onPressed:(){if(context.mounted){undo();save();}})));
}
