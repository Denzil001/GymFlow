-- 4. Per-Gym Multi-Month Offer Schemes (e.g., 3-Month Offer)

create table if not exists public.gym_schemes (
  id uuid primary key default gen_random_uuid(),
  gym_id uuid not null references public.gyms(id) on delete cascade,
  name text not null,
  duration_months integer not null check (duration_months >= 1),
  total_price numeric(10, 2) not null check (total_price >= 0),
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_gym_schemes_gym_sort
  on public.gym_schemes (gym_id, sort_order, created_at);

alter table public.gym_schemes enable row level security;

create policy "Gym team reads gym schemes" on public.gym_schemes
  for select using (public.is_gym_member(gym_id));

create policy "Owners insert gym schemes" on public.gym_schemes
  for insert with check (
    exists (
      select 1 from public.gyms g
      where g.id = gym_id and g.owner_id = auth.uid()
    )
  );

create policy "Owners update gym schemes" on public.gym_schemes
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

create policy "Owners delete gym schemes" on public.gym_schemes
  for delete using (
    exists (
      select 1 from public.gyms g
      where g.id = gym_id and g.owner_id = auth.uid()
    )
  );
