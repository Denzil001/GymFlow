-- 6. Store provided membership plan name on offer schemes

alter table public.gym_schemes
  add column if not exists plan_name text not null default 'Standard Plan';
