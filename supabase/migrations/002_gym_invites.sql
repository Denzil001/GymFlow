-- Gym Invites for trainers joining an existing gym + helper RPC

create table if not exists public.gym_invites (
  code text primary key,
  gym_id uuid not null references public.gyms(id) on delete cascade,
  created_by uuid not null references public.profiles(id) on delete cascade,
  expires_at timestamptz not null default (now() + interval '7 days'),
  created_at timestamptz not null default now()
);

alter table public.gym_invites enable row level security;

create policy "Owners manage gym invites" on public.gym_invites
  for all using (
    exists (select 1 from public.gyms g where g.id = gym_id and g.owner_id = auth.uid())
  )
  with check (
    exists (select 1 from public.gyms g where g.id = gym_id and g.owner_id = auth.uid())
  );

create or replace function public.join_gym_by_code(invite_code text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  target_gym_id uuid;
begin
  select gym_id into target_gym_id
  from public.gym_invites
  where upper(code) = upper(trim(invite_code))
    and expires_at > now();

  if target_gym_id is null then
    raise exception 'Invalid or expired gym invite code';
  end if;

  insert into public.gym_staff (gym_id, user_id, role)
  values (target_gym_id, auth.uid(), 'trainer')
  on conflict (gym_id, user_id) do nothing;

  return target_gym_id;
end;
$$;
