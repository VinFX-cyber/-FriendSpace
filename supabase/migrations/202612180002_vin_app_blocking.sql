create table if not exists public.vin_blocked_users (
  blocker_id uuid not null references auth.users(id) on delete cascade,
  blocked_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  constraint vin_blocked_users_not_self check (blocker_id <> blocked_id)
);

create index if not exists vin_blocked_users_blocked_idx
  on public.vin_blocked_users(blocked_id);

alter table public.vin_blocked_users enable row level security;
grant select, insert, delete on public.vin_blocked_users to authenticated;

drop policy if exists "Users view their own blocked accounts" on public.vin_blocked_users;
create policy "Users view their own blocked accounts"
on public.vin_blocked_users for select to authenticated
using (blocker_id = auth.uid());

drop policy if exists "Users block accounts themselves" on public.vin_blocked_users;
create policy "Users block accounts themselves"
on public.vin_blocked_users for insert to authenticated
with check (blocker_id = auth.uid() and blocked_id <> auth.uid());

drop policy if exists "Users unblock accounts themselves" on public.vin_blocked_users;
create policy "Users unblock accounts themselves"
on public.vin_blocked_users for delete to authenticated
using (blocker_id = auth.uid());
