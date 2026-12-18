-- Vin App business advertising and manual payment tracking
-- Safe additive migration. Admin permissions reuse the existing support_agents allowlist.

create table if not exists public.vin_advertisements (
  id uuid primary key default gen_random_uuid(),
  advertiser_id uuid not null references auth.users(id) on delete cascade,
  business_name text not null check (char_length(trim(business_name)) between 2 and 120),
  contact_email text not null check (char_length(trim(contact_email)) <= 254),
  title text not null check (char_length(trim(title)) between 3 and 120),
  description text not null default '' check (char_length(description) <= 2000),
  image_url text,
  destination_url text,
  budget numeric(12,2) not null check (budget > 0),
  currency text not null default 'NGN' check (currency in ('NGN','USD','GBP','EUR')),
  duration_days integer not null default 7 check (duration_days between 1 and 90),
  status text not null default 'pending' check (status in ('pending','awaiting_payment','approved','rejected','paused','ended')),
  admin_note text not null default '' check (char_length(admin_note) <= 1000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.vin_ad_payments (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.vin_advertisements(id) on delete cascade,
  advertiser_id uuid not null references auth.users(id) on delete cascade,
  amount numeric(12,2) not null check (amount > 0),
  currency text not null default 'NGN' check (currency in ('NGN','USD','GBP','EUR')),
  payment_method text not null default 'bank_transfer' check (payment_method in ('bank_transfer','other')),
  payment_reference text not null check (char_length(trim(payment_reference)) between 3 and 160),
  status text not null default 'pending' check (status in ('pending','confirmed','rejected')),
  admin_note text not null default '' check (char_length(admin_note) <= 1000),
  confirmed_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  confirmed_at timestamptz
);

create index if not exists vin_ads_status_created_idx on public.vin_advertisements(status, created_at desc);
create index if not exists vin_ads_advertiser_idx on public.vin_advertisements(advertiser_id, created_at desc);
create index if not exists vin_ad_payments_status_created_idx on public.vin_ad_payments(status, created_at desc);
create index if not exists vin_ad_payments_advertiser_idx on public.vin_ad_payments(advertiser_id, created_at desc);

alter table public.vin_advertisements enable row level security;
alter table public.vin_ad_payments enable row level security;

grant select, insert, update on public.vin_advertisements to authenticated;
grant select, insert on public.vin_ad_payments to authenticated;

drop policy if exists "Vin users create their own ad requests" on public.vin_advertisements;
create policy "Vin users create their own ad requests"
on public.vin_advertisements for insert to authenticated
with check (advertiser_id = auth.uid() and status = 'pending');

drop policy if exists "Vin advertisers read own ad requests" on public.vin_advertisements;
create policy "Vin advertisers read own ad requests"
on public.vin_advertisements for select to authenticated
using (
  advertiser_id = auth.uid()
  or (status = 'approved' and (exists (select 1 from public.support_agents sa where sa.user_id = auth.uid())))
);

drop policy if exists "Vin admins read all ad requests" on public.vin_advertisements;
create policy "Vin admins read all ad requests"
on public.vin_advertisements for select to authenticated
using (exists (select 1 from public.support_agents sa where sa.user_id = auth.uid()));

drop policy if exists "Vin admins update ad requests" on public.vin_advertisements;
create policy "Vin admins update ad requests"
on public.vin_advertisements for update to authenticated
using (exists (select 1 from public.support_agents sa where sa.user_id = auth.uid()))
with check (exists (select 1 from public.support_agents sa where sa.user_id = auth.uid()));

drop policy if exists "Vin advertisers create own payment records" on public.vin_ad_payments;
create policy "Vin advertisers create own payment records"
on public.vin_ad_payments for insert to authenticated
with check (
  advertiser_id = auth.uid()
  and status = 'pending'
  and exists (
    select 1 from public.vin_advertisements a
    where a.id = advertisement_id and a.advertiser_id = auth.uid()
      and a.currency = public.vin_ad_payments.currency and a.budget = public.vin_ad_payments.amount
  )
);

drop policy if exists "Vin advertisers read own payment records" on public.vin_ad_payments;
create policy "Vin advertisers read own payment records"
on public.vin_ad_payments for select to authenticated
using (
  advertiser_id = auth.uid()
  or exists (select 1 from public.support_agents sa where sa.user_id = auth.uid())
);

drop policy if exists "Vin admins update payment records" on public.vin_ad_payments;
create policy "Vin admins update payment records"
on public.vin_ad_payments for update to authenticated
using (exists (select 1 from public.support_agents sa where sa.user_id = auth.uid()))
with check (exists (select 1 from public.support_agents sa where sa.user_id = auth.uid()));

-- Public feed visibility is restricted to approved campaigns; user-facing feed
-- code can query this view/table without exposing pending submissions.
drop policy if exists "Vin users read approved advertisements" on public.vin_advertisements;
create policy "Vin users read approved advertisements"
on public.vin_advertisements for select to authenticated
using (status = 'approved');
