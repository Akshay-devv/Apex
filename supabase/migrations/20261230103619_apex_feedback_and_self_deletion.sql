create table public.apex_feedback (
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
 category text not null check(category in ('Bug','Idea','Feedback')),
 area text not null check(area in ('Home','Train','Fuel','Health','Progress','Settings','Other')),
 message text not null check(length(trim(message)) between 3 and 1500),
 build text check(length(build)<=48),
 status text not null default 'Open' check(status in ('Open','Investigating','Resolved')),
 created_at timestamptz not null default now()
);
alter table public.apex_feedback enable row level security;
revoke all on public.apex_feedback from public,anon,authenticated;
grant insert(category,area,message,build) on public.apex_feedback to authenticated;
grant select on public.apex_feedback to authenticated;
create policy submit_own on public.apex_feedback for insert to authenticated with check(owner_id=(select auth.uid()));
create policy read_own on public.apex_feedback for select to authenticated using(owner_id=(select auth.uid()));
create index apex_feedback_owner_time on public.apex_feedback(owner_id,created_at desc);
create function apex_private.remove_account(expected uuid, confirmation text, expected_revision bigint)
returns boolean language plpgsql security definer set search_path='' as $$
declare u uuid := auth.uid();
begin
 if u is null or expected is distinct from u or confirmation is distinct from 'DELETE' then
   raise insufficient_privilege using message='Confirm the current account';
 end if;
 if not exists(select 1 from auth.sessions s where s.user_id=u
   and s.id::text=auth.jwt()->>'session_id' and s.created_at>now()-interval '5 minutes'
   and (s.not_after is null or s.not_after>now())) then
   raise insufficient_privilege using message='Recent sign-in required';
 end if;
 perform 1 from public.apex_journals where owner_id=u and revision=expected_revision for update;
 if not found then raise exception 'Sync before deleting'; end if;
 delete from auth.sessions where user_id=u;
 delete from auth.users where id=u;
 if not found then raise exception 'No account'; end if;
 return true;
end $$;
revoke all on function apex_private.remove_account(uuid,text,bigint) from public,anon,authenticated;
grant execute on function apex_private.remove_account(uuid,text,bigint) to authenticated;
create function public.apex_delete_self(expected uuid, confirmation text, expected_revision bigint)
returns boolean language sql security invoker set search_path='' as $$
 select apex_private.remove_account(expected,confirmation,expected_revision);
$$;
revoke all on function public.apex_delete_self(uuid,text,bigint) from public,anon,authenticated;
grant execute on function public.apex_delete_self(uuid,text,bigint) to authenticated;
