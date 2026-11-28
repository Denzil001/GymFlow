-- 3. Per-Gym Membership Plans (default ₹500/month Standard Plan)

create table if not exists public.gym_plans (
  id uuid primary key default gen_random_uuid(),
  gym_id uuid not null references public.gyms(id) on delete cascade,
  name text not null,
  monthly_fee numeric(10, 2) not null check (monthly_fee >= 0),
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_gym_plans_gym_sort
  on public.gym_plans (gym_id, sort_order, created_at);

alter table public.gym_plans enable row level security;

create policy "Gym team reads gym plans" on public.gym_plans
  for select using (public.is_gym_member(gym_id));

create policy "Owners insert gym plans" on public.gym_plans
  for insert with check (
    exists (
      select 1 from public.gyms g
      where g.id = gym_id and g.owner_id = auth.uid()
    )
  );

create policy "Owners update gym plans" on public.gym_plans
  for update
  using (
    exists (
      select 1 from public.gyms g
      where g.id = gym_id and g.owner_id = auth.uid()
    )
  )
  with check (
    exists (
      select 1 from public.gyms g
      where g.id = gym_id and g.owner_id = auth.uid()
    )
  );

create policy "Owners delete gym plans" on public.gym_plans
  for delete using (
    exists (
      select 1 from public.gyms g
      where g.id = gym_id and g.owner_id = auth.uid()
    )
  );

create or replace function public.seed_default_gym_plan()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.gym_plans (gym_id, name, monthly_fee, sort_order)
  values (new.id, 'Standard Plan', 500.00, 0);
  return new;
end;
$$;

drop trigger if exists trg_seed_default_gym_plan on public.gyms;
create trigger trg_seed_default_gym_plan
  after insert on public.gyms
  for each row execute function public.seed_default_gym_plan();

insert into public.gym_plans (gym_id, name, monthly_fee, sort_order)
select g.id, 'Standard Plan', 500.00, 0
from public.gyms g
where not exists (
  select 1 from public.gym_plans gp where gp.gym_id = g.id
);

alter table public.gyms alter column default_monthly_fee set default 500.00;
