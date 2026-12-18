-- Vin App privacy, activity history, and friend presence
-- Apply this migration once in the Supabase SQL Editor.

create table if not exists public.vin_user_settings (
  user_id uuid primary key references auth.users(id) on delete cascade,
  allow_friend_requests boolean not null default true,
  show_active_status boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.vin_activity_log (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  action text not null check (action in ('login','setting_changed','friend_request_sent')),
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists vin_activity_log_user_created_idx
  on public.vin_activity_log(user_id, created_at desc);

create table if not exists public.vin_user_presence (
  user_id uuid primary key references auth.users(id) on delete cascade,
  last_seen timestamptz not null default now()
);

alter table public.vin_user_settings enable row level security;
alter table public.vin_activity_log enable row level security;
alter table public.vin_user_presence enable row level security;

drop policy if exists "Users can view their own Vin settings" on public.vin_user_settings;
create policy "Users can view their own Vin settings"
  on public.vin_user_settings for select to authenticated
  using (user_id = auth.uid());

drop policy if exists "Users can create their own Vin settings" on public.vin_user_settings;
create policy "Users can create their own Vin settings"
  on public.vin_user_settings for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists "Users can update their own Vin settings" on public.vin_user_settings;
create policy "Users can update their own Vin settings"
  on public.vin_user_settings for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists "Users can read their own Vin activity" on public.vin_activity_log;
create policy "Users can read their own Vin activity"
  on public.vin_activity_log for select to authenticated
  using (user_id = auth.uid());

drop policy if exists "Users can add their own Vin activity" on public.vin_activity_log;
create policy "Users can add their own Vin activity"
  on public.vin_activity_log for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists "Users can read their own Vin presence" on public.vin_user_presence;
create policy "Users can read their own Vin presence"
  on public.vin_user_presence for select to authenticated
  using (user_id = auth.uid());

drop policy if exists "Accepted friends can read shared active status" on public.vin_user_presence;
create policy "Accepted friends can read shared active status"
  on public.vin_user_presence for select to authenticated
  using (
    exists (
      select 1
      from public.friend_requests fr
      where fr.status = 'accepted'
        and (
          (fr.sender_id = auth.uid() and fr.recipient_id = vin_user_presence.user_id)
          or
          (fr.recipient_id = auth.uid() and fr.sender_id = vin_user_presence.user_id)
        )
    )
  );

drop policy if exists "Users can publish their own Vin presence" on public.vin_user_presence;
create policy "Users can publish their own Vin presence"
  on public.vin_user_presence for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists "Users can update their own Vin presence" on public.vin_user_presence;
create policy "Users can update their own Vin presence"
  on public.vin_user_presence for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists "Users can clear their own Vin presence" on public.vin_user_presence;
create policy "Users can clear their own Vin presence"
  on public.vin_user_presence for delete to authenticated
  using (user_id = auth.uid());

grant select, insert, update on public.vin_user_settings to authenticated;
grant select, insert on public.vin_activity_log to authenticated;
grant select, insert, update, delete on public.vin_user_presence to authenticated;
