-- Vin App Community Standards and user reporting
create table if not exists public.vin_safety_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references auth.users(id) on delete cascade,
  report_type text not null check (report_type in ('profile','post','comment','message','other')),
  reported_user_id uuid references auth.users(id) on delete set null,
  content_id text,
  reason text not null check (char_length(reason) between 2 and 80),
  details text check (details is null or char_length(details) <= 2000),
  status text not null default 'open' check (status in ('open','reviewing','actioned','closed')),
  created_at timestamptz not null default now()
);
create index if not exists vin_safety_reports_created_at_idx on public.vin_safety_reports(created_at desc);
create index if not exists vin_safety_reports_status_idx on public.vin_safety_reports(status);
alter table public.vin_safety_reports enable row level security;
drop policy if exists "Users can submit safety reports" on public.vin_safety_reports;
create policy "Users can submit safety reports" on public.vin_safety_reports
for insert to authenticated with check (reporter_id = auth.uid());
drop policy if exists "Users can view own safety reports" on public.vin_safety_reports;
create policy "Users can view own safety reports" on public.vin_safety_reports
for select to authenticated using (reporter_id = auth.uid());
drop policy if exists "Support agents can review safety reports" on public.vin_safety_reports;
create policy "Support agents can review safety reports" on public.vin_safety_reports
for select to authenticated using (
  exists (select 1 from public.support_agents a where a.user_id = auth.uid())
);
