-- 5. Security & Performance Hardening (Supabase Advisors Remediation)
-- - Moves RLS helper private.is_gym_member(uuid) out of exposed public RPC schema
-- - Revokes anon/authenticated RPC execution on trigger & service-only functions
-- - Restricts RLS policies to authenticated role using (select auth.uid()) initplan caching
-- - Splits gyms FOR ALL policy to eliminate duplicate SELECT policy evaluation
-- - Covers all foreign keys with B-tree indexes

create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

create or replace function private.is_gym_member(target_gym_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.gyms g
    where g.id = target_gym_id and g.owner_id = (select auth.uid())
  ) or exists (
    select 1 from public.gym_staff gs
    where gs.gym_id = target_gym_id and gs.user_id = (select auth.uid())
  );
$$;

revoke all on function private.is_gym_member(uuid) from public, anon;
grant execute on function private.is_gym_member(uuid) to authenticated;

create or replace function private.is_gym_staff(target_gym_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.gym_staff gs
    where gs.gym_id = target_gym_id and gs.user_id = (select auth.uid())
  );
$$;

revoke all on function private.is_gym_staff(uuid) from public, anon;
grant execute on function private.is_gym_staff(uuid) to authenticated;

-- Tighten join_gym_by_code: require authenticated session and block anon calls
create or replace function public.join_gym_by_code(invite_code text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  target_gym_id uuid;
  caller_id uuid := (select auth.uid());
begin
  if caller_id is null then
    raise exception 'Authentication required';
  end if;

  select gym_id into target_gym_id
  from public.gym_invites
  where upper(code) = upper(trim(invite_code))
    and expires_at > now();

  if target_gym_id is null then
    raise exception 'Invalid or expired gym invite code';
  end if;

  insert into public.gym_staff (gym_id, user_id, role)
  values (target_gym_id, caller_id, 'trainer')
  on conflict (gym_id, user_id) do nothing;

  return target_gym_id;
end;
$$;

revoke all on function public.join_gym_by_code(text) from public, anon;
grant execute on function public.join_gym_by_code(text) to authenticated;

-- Trigger & maintenance functions should never be directly callable over Data API RPC
revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.seed_default_gym_plan() from public, anon, authenticated;
revoke all on function public.refresh_expired_memberships() from public, anon, authenticated;
grant execute on function public.refresh_expired_memberships() to service_role;

-- RLS policies: (select auth.uid()) initplan optimization + authenticated role scope + no duplicate SELECT
drop policy if exists "Users manage own profile" on public.profiles;
create policy "Users manage own profile" on public.profiles
  for all to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

drop policy if exists "Owners and staff read gyms" on public.gyms;
drop policy if exists "Owners manage own gyms" on public.gyms;
drop policy if exists "Owners insert own gyms" on public.gyms;
drop policy if exists "Owners update own gyms" on public.gyms;
drop policy if exists "Owners delete own gyms" on public.gyms;

create policy "Owners and staff read gyms" on public.gyms
  for select to authenticated
  using (
    owner_id = (select auth.uid())
    or private.is_gym_staff(id)
  );

create policy "Owners insert own gyms" on public.gyms
  for insert to authenticated
  with check (owner_id = (select auth.uid()));

create policy "Owners update own gyms" on public.gyms
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

create policy "Owners delete own gyms" on public.gyms
  for delete to authenticated
  using (owner_id = (select auth.uid()));

drop policy if exists "Gym staff visibility" on public.gym_staff;
create policy "Gym staff visibility" on public.gym_staff
  for select to authenticated
  using (user_id = (select auth.uid()) or private.is_gym_member(gym_id));

drop policy if exists "Owners manage own SaaS subscription" on public.saas_subscriptions;
create policy "Owners manage own SaaS subscription" on public.saas_subscriptions
  for all to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

drop policy if exists "Gym team manages members" on public.members;
create policy "Gym team manages members" on public.members
  for all to authenticated
  using (private.is_gym_member(gym_id))
  with check (private.is_gym_member(gym_id));

drop policy if exists "Gym team manages payments" on public.payments;
create policy "Gym team manages payments" on public.payments
  for all to authenticated
  using (private.is_gym_member(gym_id))
  with check (private.is_gym_member(gym_id));

drop policy if exists "Gym team manages whatsapp dispatches" on public.whatsapp_dispatches;
create policy "Gym team manages whatsapp dispatches" on public.whatsapp_dispatches
  for all to authenticated
  using (private.is_gym_member(gym_id))
  with check (private.is_gym_member(gym_id));

drop policy if exists "Gym team manages status events" on public.status_events;
create policy "Gym team manages status events" on public.status_events
  for all to authenticated
  using (private.is_gym_member(gym_id))
  with check (private.is_gym_member(gym_id));

drop policy if exists "Owners manage gym invites" on public.gym_invites;
create policy "Owners manage gym invites" on public.gym_invites
  for all to authenticated
  using (
    exists (
      select 1 from public.gyms g
      where g.id = gym_id and g.owner_id = (select auth.uid())
    )
  )
  with check (
    exists (
      select 1 from public.gyms g
      where g.id = gym_id and g.owner_id = (select auth.uid())
    )
  );

drop policy if exists "Gym team reads gym plans" on public.gym_plans;
drop policy if exists "Owners insert gym plans" on public.gym_plans;
drop policy if exists "Owners update gym plans" on public.gym_plans;
drop policy if exists "Owners delete gym plans" on public.gym_plans;

create policy "Gym team reads gym plans" on public.gym_plans
  for select to authenticated
  using (private.is_gym_member(gym_id));

create policy "Owners insert gym plans" on public.gym_plans
  for insert to authenticated
  with check (
    exists (
      select 1 from public.gyms g
      where g.id = gym_id and g.owner_id = (select auth.uid())
    )
  );

create policy "Owners update gym plans" on public.gym_plans
  for update to authenticated
  using (
    exists (
      select 1 from public.gyms g
      where g.id = gym_id and g.owner_id = (select auth.uid())
    )
  )
  with check (
    exists (
      select 1 from public.gyms g
      where g.id = gym_id and g.owner_id = (select auth.uid())
    )
  );

create policy "Owners delete gym plans" on public.gym_plans
  for delete to authenticated
  using (
    exists (
      select 1 from public.gyms g
      where g.id = gym_id and g.owner_id = (select auth.uid())
    )
  );

drop policy if exists "Gym team reads gym schemes" on public.gym_schemes;
drop policy if exists "Owners insert gym schemes" on public.gym_schemes;
drop policy if exists "Owners update gym schemes" on public.gym_schemes;
drop policy if exists "Owners delete gym schemes" on public.gym_schemes;

create policy "Gym team reads gym schemes" on public.gym_schemes
  for select to authenticated
  using (private.is_gym_member(gym_id));

create policy "Owners insert gym schemes" on public.gym_schemes
  for insert to authenticated
  with check (
    exists (
      select 1 from public.gyms g
      where g.id = gym_id and g.owner_id = (select auth.uid())
    )
  );

create policy "Owners update gym schemes" on public.gym_schemes
  for update to authenticated
  using (
    exists (
      select 1 from public.gyms g
      where g.id = gym_id and g.owner_id = (select auth.uid())
    )
  )
  with check (
    exists (
      select 1 from public.gyms g
      where g.id = gym_id and g.owner_id = (select auth.uid())
    )
  );

create policy "Owners delete gym schemes" on public.gym_schemes
  for delete to authenticated
  using (
    exists (
      select 1 from public.gyms g
      where g.id = gym_id and g.owner_id = (select auth.uid())
    )
  );

-- Now safe to remove old public.is_gym_member(uuid) RPC
drop function if exists public.is_gym_member(uuid);

-- Cover all unindexed foreign keys
create index if not exists idx_gym_invites_gym_id
  on public.gym_invites (gym_id);
create index if not exists idx_gym_invites_created_by
  on public.gym_invites (created_by);
create index if not exists idx_gym_staff_user_id
  on public.gym_staff (user_id);
create index if not exists idx_gyms_owner_id
  on public.gyms (owner_id);
create index if not exists idx_payments_gym_paid_at
  on public.payments (gym_id, paid_at desc);
create index if not exists idx_payments_member_id
  on public.payments (member_id);
create index if not exists idx_payments_recorded_by
  on public.payments (recorded_by);
create index if not exists idx_status_events_gym_created
  on public.status_events (gym_id, created_at desc);
create index if not exists idx_status_events_member_id
  on public.status_events (member_id);
create index if not exists idx_status_events_actor_id
  on public.status_events (actor_id);
create index if not exists idx_whatsapp_dispatches_gym_id
  on public.whatsapp_dispatches (gym_id);
create index if not exists idx_whatsapp_dispatches_member_id
  on public.whatsapp_dispatches (member_id);
create index if not exists idx_whatsapp_dispatches_sent_by
  on public.whatsapp_dispatches (sent_by);
