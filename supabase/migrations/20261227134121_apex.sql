-- Apply once to a dedicated Supabase project. All ownership comes from auth.uid().
begin;
create table public.apex_journals (
  owner_id uuid primary key references auth.users(id) on delete cascade,
  revision bigint not null check (revision > 0),
  mutation uuid not null,
  journal jsonb not null check (jsonb_typeof(journal) = 'object'
    and journal ? 'name' and jsonb_typeof(journal->'name') = 'string'
    and char_length(trim(journal->>'name')) > 0),
  modified_at timestamptz not null default now()
);
alter table public.apex_journals enable row level security;
revoke all on public.apex_journals from public, anon, authenticated;
grant select on public.apex_journals to authenticated;
create policy read_own_journal on public.apex_journals
  for select to authenticated using (owner_id = (select auth.uid()));

-- Single writer endpoint. A duplicate after a lost response acknowledges the
-- previous revision. Any other stale update fails without changing either copy.
create schema apex_private;
revoke all on schema apex_private from public, anon, authenticated;
grant usage on schema apex_private to authenticated;
create function apex_private.save_journal(p_owner uuid, p_base bigint, p_mutation uuid, p_journal jsonb)
returns bigint language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  saved bigint;
begin
  if uid is null or uid is distinct from p_owner then
    raise insufficient_privilege using message = 'Account mismatch';
  end if;
  if p_base is null or p_base < 0 or p_mutation is null or p_journal is null
     or octet_length(p_journal::text) > 16777216 then
    raise exception 'Invalid journal request';
  end if;
  if p_base = 0 then
    insert into public.apex_journals(owner_id, revision, mutation, journal)
      values(uid, 1, p_mutation, p_journal)
      on conflict (owner_id) do nothing returning revision into saved;
  else
    update public.apex_journals set revision = revision + 1,
      mutation = p_mutation, journal = p_journal, modified_at = now()
      where owner_id = uid and revision = p_base and mutation <> p_mutation
      returning revision into saved;
  end if;
  if saved is null then
    select revision into saved from public.apex_journals
      where owner_id = uid and mutation = p_mutation and revision = p_base + 1
        and journal = p_journal;
  end if;
  return coalesce(saved, -1);
end;
$$;
revoke all on function apex_private.save_journal(uuid,bigint,uuid,jsonb) from public, anon, authenticated;
grant execute on function apex_private.save_journal(uuid,bigint,uuid,jsonb) to authenticated;

-- The exposed API runs as the caller. Keep the narrowly scoped writer outside
-- the Data API and enforce ownership inside it even when called directly.
create function public.apex_save(p_owner uuid, p_base bigint, p_mutation uuid, p_journal jsonb)
returns bigint language sql security invoker set search_path = '' as $$
  select apex_private.save_journal(p_owner, p_base, p_mutation, p_journal);
$$;
revoke all on function public.apex_save(uuid,bigint,uuid,jsonb) from public, anon, authenticated;
grant execute on function public.apex_save(uuid,bigint,uuid,jsonb) to authenticated;
commit;
