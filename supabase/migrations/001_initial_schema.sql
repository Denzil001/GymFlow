-- GymFlow Initial Schema (PostgreSQL / Supabase)
-- Supports Google OAuth profiles, multi-gym ownership & trainer invites,
-- member subscriptions, partial/waiver payment ledger, vendor-agnostic
-- WhatsApp API dispatches, and SaaS maintenance fee gating.

create extension if not exists "pgcrypto";

-- 1. User Profiles (synced with auth.users via trigger)
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  email text not null,
  avatar_url text,
  role text not null default 'owner' check (role in ('owner', 'trainer')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 2. Gyms Owned
create table if not exists public.gyms (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  name text not null,
  city text,
  phone text,
  default_monthly_fee numeric(10, 2) not null default 65.00,
  whatsapp_provider text not null default 'meta_cloud' check (whatsapp_provider in ('meta_cloud', 'twilio', 'manual')),
  whatsapp_sender_number text,
  whatsapp_auto_remind boolean not null default true,
  whatsapp_template text not null default 'Hi {{member_name}}, your {{gym_name}} membership due of ₹{{amount}} is pending ({{days_label}}). Please renew to avoid interruption.',
  created_at timestamptz not null default now()
);

-- 3. Gym Staff / Trainer Access (allows invited trainers to manage assigned gyms)
create table if not exists public.gym_staff (
  gym_id uuid not null references public.gyms(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null default 'trainer' check (role in ('owner', 'trainer')),
  invited_at timestamptz not null default now(),
  primary key (gym_id, user_id)
);

-- 4. GymFlow Monthly Maintenance Fee Subscriptions (for WhatsApp API & Cloud Sync)
create table if not exists public.saas_subscriptions (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null unique references public.profiles(id) on delete cascade,
  plan_code text not null default 'monthly_590' check (plan_code in ('monthly_590', 'annual_5900', 'trial')),
  status text not null default 'active' check (status in ('active', 'grace', 'past_due', 'canceled')),
  provider text not null default 'razorpay' check (provider in ('razorpay', 'stripe', 'manual')),
  provider_subscription_id text,
  base_amount numeric(10, 2) not null default 500.00,
  gst_amount numeric(10, 2) not null default 90.00,
  total_amount numeric(10, 2) not null default 590.00,
  whatsapp_quota_limit integer not null default 1000,
  whatsapp_quota_used integer not null default 0,
  current_period_start timestamptz not null default now(),
  current_period_end timestamptz not null default (now() + interval '30 days'),
  updated_at timestamptz not null default now()
);

-- 5. Gym Members
create table if not exists public.members (
  id uuid primary key default gen_random_uuid(),
  gym_id uuid not null references public.gyms(id) on delete cascade,
  member_code text,
  full_name text not null,
  phone_e164 text not null,
  whatsapp_opt_in boolean not null default true,
  plan_name text not null default 'Monthly Standard',
  monthly_fee numeric(10, 2) not null default 65.00,
  late_penalty numeric(10, 2) not null default 0.00,
  joined_at date not null default current_date,
  last_paid_at date,
  subscription_end_at date not null,
  payment_status text not null default 'due' check (payment_status in ('paid', 'due', 'frozen')),
  notes text,
  archived_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_members_gym_status_expiry
  on public.members (gym_id, payment_status, subscription_end_at)
  where archived_at is null;

-- 6. Member Payment Ledger (Full, Partial & Waiver settlements)
create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.members(id) on delete cascade,
  gym_id uuid not null references public.gyms(id) on delete cascade,
  cycle_label text not null,
  base_amount numeric(10, 2) not null,
  late_fee numeric(10, 2) not null default 0.00,
  waiver_amount numeric(10, 2) not null default 0.00,
  amount_paid numeric(10, 2) not null,
  remaining_due numeric(10, 2) not null default 0.00,
  method text not null default 'upi' check (method in ('upi', 'cash', 'card', 'bank_transfer')),
  note text,
  recorded_by uuid references public.profiles(id),
  paid_at timestamptz not null default now()
);

-- 7. Vendor-Agnostic WhatsApp API Dispatch Logs
create table if not exists public.whatsapp_dispatches (
  id uuid primary key default gen_random_uuid(),
  gym_id uuid not null references public.gyms(id) on delete cascade,
  member_id uuid not null references public.members(id) on delete cascade,
  provider text not null default 'meta_cloud' check (provider in ('meta_cloud', 'twilio')),
  template_name text not null,
  message_preview text not null,
  provider_message_id text,
  status text not null default 'queued' check (status in ('queued', 'sent', 'delivered', 'read', 'failed')),
  error_message text,
  sent_by uuid references public.profiles(id),
  sent_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 8. Member Status & Audit Timeline
create table if not exists public.status_events (
  id uuid primary key default gen_random_uuid(),
  gym_id uuid not null references public.gyms(id) on delete cascade,
  member_id uuid not null references public.members(id) on delete cascade,
  event_type text not null check (event_type in ('created', 'marked_paid', 'marked_due', 'whatsapp_sent', 'profile_edited', 'frozen', 'deleted')),
  summary text not null,
  actor_id uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

-- Helper function: does current user belong to gym?
create or replace function public.is_gym_member(target_gym_id uuid)
returns boolean
language sql
stable
security definer
as $$
  select exists (
    select 1 from public.gyms g
    where g.id = target_gym_id and g.owner_id = auth.uid()
  ) or exists (
    select 1 from public.gym_staff gs
    where gs.gym_id = target_gym_id and gs.user_id = auth.uid()
  );
$$;

-- Row Level Security
alter table public.profiles enable row level security;
alter table public.gyms enable row level security;
alter table public.gym_staff enable row level security;
alter table public.saas_subscriptions enable row level security;
alter table public.members enable row level security;
alter table public.payments enable row level security;
alter table public.whatsapp_dispatches enable row level security;
alter table public.status_events enable row level security;

create policy "Users manage own profile" on public.profiles
  for all using (id = auth.uid()) with check (id = auth.uid());

create policy "Owners and staff read gyms" on public.gyms
  for select using (public.is_gym_member(id));

create policy "Owners manage own gyms" on public.gyms
  for all using (owner_id = auth.uid()) with check (owner_id = auth.uid());

create policy "Gym staff visibility" on public.gym_staff
  for select using (user_id = auth.uid() or public.is_gym_member(gym_id));

create policy "Owners manage own SaaS subscription" on public.saas_subscriptions
  for all using (owner_id = auth.uid()) with check (owner_id = auth.uid());

create policy "Gym team manages members" on public.members
  for all using (public.is_gym_member(gym_id)) with check (public.is_gym_member(gym_id));

create policy "Gym team manages payments" on public.payments
  for all using (public.is_gym_member(gym_id)) with check (public.is_gym_member(gym_id));

create policy "Gym team manages whatsapp dispatches" on public.whatsapp_dispatches
  for all using (public.is_gym_member(gym_id)) with check (public.is_gym_member(gym_id));

create policy "Gym team manages status events" on public.status_events
  for all using (public.is_gym_member(gym_id)) with check (public.is_gym_member(gym_id));

-- Daily expiry transition function (invokable via pg_cron or Edge Function)
create or replace function public.refresh_expired_memberships()
returns integer
language plpgsql
security definer
as $$
declare
  affected integer;
begin
  update public.members
  set payment_status = 'due',
      updated_at = now()
  where archived_at is null
    and payment_status = 'paid'
    and subscription_end_at < current_date;

  get diagnostics affected = row_count;
  return affected;
end;
$$;
