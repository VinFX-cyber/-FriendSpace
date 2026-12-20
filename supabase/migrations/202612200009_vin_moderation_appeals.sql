-- Vin App moderation appeals: users can challenge a moderation decision.
create table if not exists public.vin_moderation_appeals (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  report_id uuid references public.vin_safety_reports(id) on delete set null,
  decision_reference text,
  appeal_reason text not null check (char_length(appeal_reason) between 10 and 3000),
  status text not null default 'pending' check (status in ('pending','reviewing','approved','denied')),
  admin_response text check (admin_response is null or char_length(admin_response) <= 2000),
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists vin_moderation_appeals_created_idx on public.vin_moderation_appeals(created_at desc);
alter table public.vin_moderation_appeals enable row level security;
grant select, insert, update on public.vin_moderation_appeals to authenticated;
drop policy if exists "Users can submit own moderation appeals" on public.vin_moderation_appeals;
create policy "Users can submit own moderation appeals" on public.vin_moderation_appeals
for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "Users can view own moderation appeals" on public.vin_moderation_appeals;
create policy "Users can view own moderation appeals" on public.vin_moderation_appeals
for select to authenticated using (user_id = auth.uid());
drop policy if exists "Support agents can review moderation appeals" on public.vin_moderation_appeals;
create policy "Support agents can review moderation appeals" on public.vin_moderation_appeals
for select to authenticated using (exists (select 1 from public.support_agents a where a.user_id = auth.uid()));
drop policy if exists "Support agents can update moderation appeals" on public.vin_moderation_appeals;
create policy "Support agents can update moderation appeals" on public.vin_moderation_appeals
for update to authenticated
using (exists (select 1 from public.support_agents a where a.user_id = auth.uid()))
with check (exists (select 1 from public.support_agents a where a.user_id = auth.uid()));
