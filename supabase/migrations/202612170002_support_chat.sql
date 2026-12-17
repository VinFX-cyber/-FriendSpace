create table if not exists public.support_messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  sender_role text not null default 'customer' check (sender_role in ('customer','support')),
  content text not null check (char_length(content) between 1 and 3000),
  created_at timestamptz not null default now()
);
create index if not exists support_messages_user_created_idx on public.support_messages(user_id, created_at);
alter table public.support_messages enable row level security;
drop policy if exists "Customers can read their own support messages" on public.support_messages;
create policy "Customers can read their own support messages" on public.support_messages
for select to authenticated using (user_id = auth.uid());
drop policy if exists "Customers can send their own support messages" on public.support_messages;
create policy "Customers can send their own support messages" on public.support_messages
for insert to authenticated with check (user_id = auth.uid() and sender_role = 'customer');
