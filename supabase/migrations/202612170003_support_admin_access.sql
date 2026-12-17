-- Secure administrator access for Vin App customer support.
create table if not exists public.support_agents (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

alter table public.support_agents enable row level security;
grant select on public.support_agents to authenticated;
drop policy if exists "Support agents can view their own access" on public.support_agents;
create policy "Support agents can view their own access"
on public.support_agents for select to authenticated
using (user_id = auth.uid());

grant select, insert on public.support_messages to authenticated;

drop policy if exists "Support agents can read all support messages" on public.support_messages;
create policy "Support agents can read all support messages"
on public.support_messages for select to authenticated
using (exists (
  select 1 from public.support_agents
  where support_agents.user_id = auth.uid()
));

drop policy if exists "Support agents can reply to customer messages" on public.support_messages;
create policy "Support agents can reply to customer messages"
on public.support_messages for insert to authenticated
with check (
  sender_role = 'support'
  and exists (
    select 1 from public.support_agents
    where support_agents.user_id = auth.uid()
  )
);
