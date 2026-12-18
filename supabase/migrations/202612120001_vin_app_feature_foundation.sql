-- Vin App feature foundation
-- Safe additive migration: creates new tables only; does not alter or delete existing app data.

create table if not exists public.vin_groups (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(trim(name)) between 2 and 80),
  description text not null default '' check (char_length(description) <= 1000),
  privacy text not null default 'public' check (privacy in ('public','private')),
  owner_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.vin_group_members (
  group_id uuid not null references public.vin_groups(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'member' check (role in ('owner','admin','member')),
  status text not null default 'active' check (status in ('pending','active')),
  created_at timestamptz not null default now(),
  primary key (group_id, user_id)
);

create table if not exists public.vin_marketplace_listings (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references auth.users(id) on delete cascade,
  title text not null check (char_length(trim(title)) between 2 and 100),
  description text not null default '' check (char_length(description) <= 3000),
  price numeric(12,2) not null check (price >= 0),
  currency text not null default 'NGN' check (currency in ('NGN','USD','GBP','EUR')),
  image_url text,
  status text not null default 'active' check (status in ('active','sold','archived')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.vin_events (
  id uuid primary key default gen_random_uuid(),
  creator_id uuid not null references auth.users(id) on delete cascade,
  title text not null check (char_length(trim(title)) between 2 and 120),
  description text not null default '' check (char_length(description) <= 3000),
  location text not null default '' check (char_length(location) <= 300),
  starts_at timestamptz not null,
  ends_at timestamptz,
  visibility text not null default 'public' check (visibility in ('public','private')),
  created_at timestamptz not null default now(),
  check (ends_at is null or ends_at > starts_at)
);

create table if not exists public.vin_event_attendees (
  event_id uuid not null references public.vin_events(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  response text not null default 'going' check (response in ('going','interested')),
  created_at timestamptz not null default now(),
  primary key (event_id, user_id)
);

create table if not exists public.vin_saved_posts (
  user_id uuid not null references auth.users(id) on delete cascade,
  post_id uuid not null references public.posts(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, post_id)
);

create index if not exists vin_groups_owner_idx on public.vin_groups(owner_id);
create index if not exists vin_group_members_user_idx on public.vin_group_members(user_id, status);
create index if not exists vin_marketplace_status_created_idx on public.vin_marketplace_listings(status, created_at desc);
create index if not exists vin_marketplace_seller_idx on public.vin_marketplace_listings(seller_id);
create index if not exists vin_events_starts_idx on public.vin_events(starts_at);
create index if not exists vin_event_attendees_user_idx on public.vin_event_attendees(user_id);
create index if not exists vin_saved_posts_user_idx on public.vin_saved_posts(user_id, created_at desc);

create or replace function public.vin_is_group_member(p_group_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.vin_group_members gm
    where gm.group_id = p_group_id
      and gm.user_id = auth.uid()
      and gm.status = 'active'
  );
$$;

create or replace function public.vin_add_group_owner()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.vin_group_members(group_id, user_id, role, status)
  values (new.id, new.owner_id, 'owner', 'active')
  on conflict (group_id, user_id) do nothing;
  return new;
end;
$$;

drop trigger if exists vin_group_owner_membership on public.vin_groups;
create trigger vin_group_owner_membership
after insert on public.vin_groups
for each row execute function public.vin_add_group_owner();

alter table public.vin_groups enable row level security;
alter table public.vin_group_members enable row level security;
alter table public.vin_marketplace_listings enable row level security;
alter table public.vin_events enable row level security;
alter table public.vin_event_attendees enable row level security;
alter table public.vin_saved_posts enable row level security;
grant select, insert, delete on public.vin_saved_posts to authenticated;

drop policy if exists "vin groups readable" on public.vin_groups;
create policy "vin groups readable" on public.vin_groups
for select to authenticated
using (privacy = 'public' or owner_id = auth.uid() or public.vin_is_group_member(id));

drop policy if exists "vin users create groups" on public.vin_groups;
create policy "vin users create groups" on public.vin_groups
for insert to authenticated
with check (owner_id = auth.uid());

drop policy if exists "vin owners update groups" on public.vin_groups;
create policy "vin owners update groups" on public.vin_groups
for update to authenticated
using (owner_id = auth.uid())
with check (owner_id = auth.uid());

drop policy if exists "vin owners delete groups" on public.vin_groups;
create policy "vin owners delete groups" on public.vin_groups
for delete to authenticated
using (owner_id = auth.uid());

drop policy if exists "vin group memberships readable" on public.vin_group_members;
create policy "vin group memberships readable" on public.vin_group_members
for select to authenticated
using (user_id = auth.uid() or public.vin_is_group_member(group_id) or exists (
  select 1 from public.vin_groups g where g.id = group_id and g.privacy = 'public'
));

drop policy if exists "vin users join public groups" on public.vin_group_members;
create policy "vin users join public groups" on public.vin_group_members
for insert to authenticated
with check (
  user_id = auth.uid()
  and role = 'member'
  and exists (select 1 from public.vin_groups g where g.id = group_id and g.privacy = 'public')
);

drop policy if exists "vin members leave groups" on public.vin_group_members;
create policy "vin members leave groups" on public.vin_group_members
for delete to authenticated
using (user_id = auth.uid() and role <> 'owner');

drop policy if exists "vin marketplace public read" on public.vin_marketplace_listings;
create policy "vin marketplace public read" on public.vin_marketplace_listings
for select to authenticated
using (status = 'active' or seller_id = auth.uid());

drop policy if exists "vin sellers create listings" on public.vin_marketplace_listings;
create policy "vin sellers create listings" on public.vin_marketplace_listings
for insert to authenticated
with check (seller_id = auth.uid());

drop policy if exists "vin sellers update listings" on public.vin_marketplace_listings;
create policy "vin sellers update listings" on public.vin_marketplace_listings
for update to authenticated
using (seller_id = auth.uid())
with check (seller_id = auth.uid());

drop policy if exists "vin sellers delete listings" on public.vin_marketplace_listings;
create policy "vin sellers delete listings" on public.vin_marketplace_listings
for delete to authenticated
using (seller_id = auth.uid());

drop policy if exists "vin events readable" on public.vin_events;
create policy "vin events readable" on public.vin_events
for select to authenticated
using (visibility = 'public' or creator_id = auth.uid());

drop policy if exists "vin users create events" on public.vin_events;
create policy "vin users create events" on public.vin_events
for insert to authenticated
with check (creator_id = auth.uid());

drop policy if exists "vin creators update events" on public.vin_events;
create policy "vin creators update events" on public.vin_events
for update to authenticated
using (creator_id = auth.uid())
with check (creator_id = auth.uid());

drop policy if exists "vin creators delete events" on public.vin_events;
create policy "vin creators delete events" on public.vin_events
for delete to authenticated
using (creator_id = auth.uid());

drop policy if exists "vin event responses readable" on public.vin_event_attendees;
create policy "vin event responses readable" on public.vin_event_attendees
for select to authenticated
using (user_id = auth.uid() or exists (
  select 1 from public.vin_events e where e.id = event_id and e.creator_id = auth.uid()
));

drop policy if exists "vin users respond to public events" on public.vin_event_attendees;
create policy "vin users respond to public events" on public.vin_event_attendees
for insert to authenticated
with check (user_id = auth.uid() and exists (
  select 1 from public.vin_events e where e.id = event_id and e.visibility = 'public'
));

drop policy if exists "vin users remove own event response" on public.vin_event_attendees;
create policy "vin users remove own event response" on public.vin_event_attendees
for delete to authenticated
using (user_id = auth.uid());

drop policy if exists "vin users read own saved posts" on public.vin_saved_posts;
create policy "vin users read own saved posts" on public.vin_saved_posts
for select to authenticated
using (user_id = auth.uid());

drop policy if exists "vin users save own posts" on public.vin_saved_posts;
create policy "vin users save own posts" on public.vin_saved_posts
for insert to authenticated
with check (user_id = auth.uid() and exists (
  select 1 from public.posts p where p.id = post_id
));

drop policy if exists "vin users unsave own posts" on public.vin_saved_posts;
create policy "vin users unsave own posts" on public.vin_saved_posts
for delete to authenticated
using (user_id = auth.uid());
