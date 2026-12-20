-- Vin App moderation action ledger and appeal reversal audit.
-- This records moderation actions explicitly; it does not itself delete content,
-- suspend accounts, or restore content. Those operations require dedicated app workflows.
create table if not exists public.vin_moderation_actions (
  id uuid primary key default gen_random_uuid(),
  target_user_id uuid not null references auth.users(id) on delete cascade,
  action_type text not null check (action_type in ('warning','content_removed','account_restricted','account_suspended','feature_limited','other')),
  content_type text check (content_type is null or content_type in ('post','comment','message','profile','reel','marketplace','other')),
  content_reference text,
  reason text not null check (char_length(reason) between 5 and 2000),
  status text not null default 'active' check (status in ('active','reversed')),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  reversed_by uuid references auth.users(id),
  reversed_at timestamptz,
  reversal_reason text check (reversal_reason is null or char_length(reversal_reason) <= 2000)
);
create index if not exists vin_moderation_actions_target_created_idx
  on public.vin_moderation_actions(target_user_id, created_at desc);
alter table public.vin_moderation_actions enable row level security;
grant select, insert, update on public.vin_moderation_actions to authenticated;
drop policy if exists "Support agents manage moderation action ledger" on public.vin_moderation_actions;
create policy "Support agents manage moderation action ledger"
on public.vin_moderation_actions for all to authenticated
using (exists (select 1 from public.support_agents a where a.user_id = auth.uid()))
with check (exists (select 1 from public.support_agents a where a.user_id = auth.uid()));

alter table public.vin_moderation_appeals
  add column if not exists moderation_action_id uuid
  references public.vin_moderation_actions(id) on delete set null;

create index if not exists vin_moderation_appeals_action_idx
  on public.vin_moderation_appeals(moderation_action_id);

-- When an appeal is approved and explicitly linked to an active action,
-- mark that ledger entry reversed and retain an audit explanation.
create or replace function public.vin_reverse_action_on_approved_appeal()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.status = 'approved'
     and old.status is distinct from 'approved'
     and new.moderation_action_id is not null then
    update public.vin_moderation_actions
       set status = 'reversed',
           reversed_by = new.reviewed_by,
           reversed_at = coalesce(new.reviewed_at, now()),
           reversal_reason = coalesce(new.admin_response, 'Appeal approved')
     where id = new.moderation_action_id
       and status = 'active';
  end if;
  return new;
end;
$$;

drop trigger if exists vin_appeal_approval_reverses_action on public.vin_moderation_appeals;
create trigger vin_appeal_approval_reverses_action
after update of status on public.vin_moderation_appeals
for each row execute function public.vin_reverse_action_on_approved_appeal();
