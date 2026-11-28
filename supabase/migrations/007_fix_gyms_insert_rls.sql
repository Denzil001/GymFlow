-- 7. Fix gyms INSERT ... RETURNING RLS failure by checking owner_id directly
--    without sub-querying public.gyms inside private.is_gym_member(id).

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

drop policy if exists "Owners and staff read gyms" on public.gyms;
create policy "Owners and staff read gyms" on public.gyms
  for select to authenticated
  using (
    owner_id = (select auth.uid())
    or private.is_gym_staff(id)
  );
