import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'apex_ui.dart';
import 'cloud_backend.dart';
import 'cloud_sync.dart';
import 'alerts.dart';

class SupportPage extends StatefulWidget {
  const SupportPage({super.key});
  @override
  State<SupportPage> createState()=>_SupportPageState();
}
class _SupportPageState extends State<SupportPage>{
  String type='Bug',area='Home',message='',status='';
  bool busy=false, include=false;
  final input=TextEditingController();
  List reports=[];
  late final client=Supabase.instance.client;
  @override
  void initState(){super.initState(); load();}
  @override
  void dispose(){input.dispose();super.dispose();}
  Future<void> load() async {
    try{
      final rows=await client.from('apex_feedback').select('category,area,status,created_at').order('created_at').limit(10);
      if(mounted) setState(()=>reports=rows);
    }catch(_){if(mounted) setState(()=>status='Report history unavailable.');}
  }
  Future<void> send() async{
    if(busy || message.trim().length<3) return;
    setState(()=>busy=true);
    try{
      await client.from('apex_feedback').insert({'category':type,'area':area,
        'message':message.trim(),if(include)'build':'Android 1.1.0-beta.5+14'});
      if(!mounted)return;
      input.clear();
      setState((){message='';status='Thanks. Report sent.';});
      await load();
    }catch(_){if(mounted)setState(()=>status='Could not confirm delivery. Check your connection and recent reports.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Help & feedback')),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(20),children:[
      Wrap(spacing:8,children:[for(final t in ['Bug','Idea','Feedback'])
        ChoiceChip(label:Text(t),selected:t==type,onSelected:busy?null:(_)=>setState(()=>type=t))]),
      DropdownButton<String>(isExpanded:true,value:area,items:[for(final a in ['Home','Train','Fuel','Health','Progress','Settings','Other'])
        DropdownMenuItem(value:a,child:Text(a))],onChanged:busy?null:(v)=>setState(()=>area=v!)),
      TextField(controller:input,enabled:!busy,minLines:4,maxLines:8,maxLength:1500,
        decoration:const InputDecoration(labelText:'What should we know?'),onChanged:(v)=>setState(()=>message=v)),
      const Text('Sent privately to the APEX team with your account ID. Leave out medical details and passwords.'),
      CheckboxListTile(contentPadding:EdgeInsets.zero,title:const Text('Include app version and platform'),
        value:include,onChanged:(v)=>setState(()=>include=v!)),
      FilledButton(onPressed:busy||message.trim().length<3?null:send,child:Text(busy?'Sending…':'Send report')),
      Text(status),gap,display('Your reports',26),
      for(final r in reports) ListTile(contentPadding:EdgeInsets.zero,title:Text("${r['category']} · ${r['area']}"),
        subtitle:Text(r['created_at'].toString().split('T').first),trailing:Text(r['status'])),
    ])));
}

class DeletePage extends StatefulWidget {
  final JournalSync sync;
  final String email;
  final bool Function() ready;
  final VoidCallback export;
  const DeletePage(this.sync,this.email,this.ready,this.export,{super.key});
  @override
  State<DeletePage> createState()=>_DeletePageState();
}
class _DeletePageState extends State<DeletePage>{
  bool busy=false,confirmed=false,deleted=false;
  String status='';
  late final client=Supabase.instance.client;
  Future<void> remove() async {
    if(busy || !confirmed)return;
    setState(()=>busy=true);
    try {
      final owner=(widget.sync.remote as SupabaseJournal).owner;
      if(!deleted){
        if(!widget.ready() || !widget.sync.canExit || widget.sync.hasRemoteChange ||
           client.auth.currentUser?.id!=owner){
          setState(()=>status='Finish syncing this account first.');return;
        }
        final ok=await client.rpc('apex_delete_self',params:{
          'expected':owner,'confirmation':'DELETE','expected_revision':widget.sync.revision});
        if(ok!=true)throw StateError('Not confirmed');
        deleted=true;
      }
      await widget.sync.disk.clear();
      await syncAlerts({});
      if(client.auth.currentUser?.id==owner)await client.auth.signOut(scope:SignOutScope.local);
    }on PostgrestException catch(e){
      if(mounted)setState(()=>status=e.code=='42501'?
        'Sign out, sign in again with Google, then return here within five minutes.':
        'Check your sync status and retry. Deletion could not be confirmed.');
    }catch(_){
      if(mounted)setState(()=>status=deleted?'Account deleted. Retry local cleanup.':
        'Could not confirm deletion. Reconnect and check your account.');
    }finally{if(mounted)setState(()=>busy=false);}
  }
  @override
  Widget build(BuildContext context)=>PopScope(canPop:!busy&&!deleted,child:Scaffold(
    appBar:AppBar(title:const Text('Delete account')),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(20),children:[
      display('Permanent deletion',32),gap,Text(widget.email),
      const Text('Removes your APEX sign-in, cloud journal, workouts, milestones and feedback. This cannot be undone. Files you exported and offline copies on other devices may remain. Your Google account stays intact.'),
      OutlinedButton(onPressed:busy||deleted?null:widget.export,child:const Text('Export encrypted backup')),
      gap,const Text('For safety, sign in with Google within five minutes of deleting. Type DELETE to confirm.'),
      TextField(enabled:!busy&&!deleted,onChanged:(v)=>setState(()=>confirmed=v=='DELETE')),
      gap,Text(status),
      FilledButton(style:FilledButton.styleFrom(backgroundColor:Theme.of(context).colorScheme.error),
        onPressed:confirmed&&!busy?remove:null,child:Text(deleted?'Retry cleanup':busy?'Deleting…':'Permanently delete account')),
    ]))));
}
