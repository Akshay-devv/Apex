-- Only for an empty disposable PostgreSQL CI database.
create role anon;
create role authenticated;
create schema auth;
create table auth.users(id uuid primary key);
create function auth.uid() returns uuid language sql stable as
  $$ select current_setting('request.jwt.claim.sub', true)::uuid $$;
grant usage on schema auth to authenticated;
insert into auth.users values ('11111111-1111-4111-8111-111111111111'),('22222222-2222-4222-8222-222222222222');
\ir ../migrations/20261227134121_apex.sql
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-4111-8111-111111111111';
do $$
declare
  a uuid := auth.uid();
  b uuid := '22222222-2222-4222-8222-222222222222';
  first_id uuid := gen_random_uuid();
  next_id uuid := gen_random_uuid();
begin
  assert public.apex_save(a,0,first_id,'{"name":"one"}') = 1;
  assert public.apex_save(a,0,first_id,'{"name":"one"}') = 1;
  assert public.apex_save(a,0,first_id,'{"name":"other"}') = -1;
  assert public.apex_save(a,1,next_id,'{"name":"two"}') = 2;
  assert public.apex_save(a,1,next_id,'{"name":"two"}') = 2;
  assert public.apex_save(a,1,gen_random_uuid(),'{"name":"stale"}') = -1;
  assert (select journal->>'name' from public.apex_journals) = 'two';
  begin
    perform public.apex_save(b,0,gen_random_uuid(),'{"name":"other"}');
    raise exception 'Cross-user write succeeded';
  exception when insufficient_privilege then null; end;
  begin
    delete from public.apex_journals;
    raise exception 'Direct delete succeeded';
  exception when insufficient_privilege then null; end;
  assert not has_schema_privilege('anon','apex_private','USAGE');
  assert not has_function_privilege('anon','apex_private.save_journal(uuid,bigint,uuid,jsonb)','EXECUTE');
  assert not (select prosecdef from pg_proc where oid = 'public.apex_save(uuid,bigint,uuid,jsonb)'::regprocedure);
  assert not has_function_privilege('anon','public.apex_save(uuid,bigint,uuid,jsonb)','EXECUTE');
  assert not has_table_privilege('anon','public.apex_journals','SELECT');
end $$;
set request.jwt.claim.sub = '22222222-2222-4222-8222-222222222222';
do $$ begin
  assert (select count(*) from public.apex_journals) = 0;
  assert public.apex_save(auth.uid(),0,gen_random_uuid(),'{"name":"private"}') = 1;
  assert (select count(*) from public.apex_journals) = 1;
end $$;
reset role;
create table auth.sessions(id uuid primary key,user_id uuid,created_at timestamptz,not_after timestamptz);
create function auth.jwt() returns jsonb language sql stable as
 $$ select jsonb_build_object('session_id',current_setting('request.jwt.claim.sid',true)) $$;
\ir ../migrations/20261230103619_apex_feedback_and_self_deletion.sql
insert into auth.sessions values ('33333333-3333-4333-8333-333333333333',auth.uid(),now(),null);
set role authenticated;
insert into public.apex_feedback(category,area,message) values('Bug','Home','sample');
do $$ begin
  assert not has_function_privilege('anon','public.apex_delete_self(uuid,text,bigint)','execute');
  begin
    perform public.apex_delete_self(auth.uid(),'DELETE',1);
    raise exception 'missing session allowed';
  exception when insufficient_privilege then null; end;
end $$;
set request.jwt.claim.sub = '11111111-1111-4111-8111-111111111111';
do $$ begin assert (select count(*) from public.apex_feedback)=0; end $$;
set request.jwt.claim.sub = '22222222-2222-4222-8222-222222222222';
set request.jwt.claim.sid = '33333333-3333-4333-8333-333333333333';
do $$ begin
  begin
    perform public.apex_delete_self('11111111-1111-4111-8111-111111111111','DELETE',2);
    raise exception 'cross-account deletion';
  exception when insufficient_privilege then null; end;
  assert public.apex_delete_self(auth.uid(),'DELETE',1);
end $$;
reset role;
do $$ begin
 assert (select count(*) from public.apex_feedback)=0;
 assert (select count(*) from public.apex_journals)=1;
 assert (select count(*) from auth.users)=1;
end $$;
