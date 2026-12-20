-- Recoverable moderation removal for Vin App posts.
-- A moderator removal is a soft-hide; the original post and media remain intact.
alter table public.posts
  add column if not exists vin_moderation_removed_at timestamptz,
  add column if not exists vin_moderation_removed_by uuid references auth.users(id) on delete set null,
  add column if not exists vin_moderation_removal_reason text;

create index if not exists posts_vin_moderation_visibility_idx
  on public.posts(vin_moderation_removed_at);

create or replace function public.vin_moderate_post(p_post_id uuid, p_target_user_id uuid, p_reason text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_target_user_id uuid;
  v_action_id uuid;
begin
  if auth.uid() is null or not exists (
    select 1 from public.support_agents a where a.user_id = auth.uid()
  ) then
    raise exception 'Administrator access required';
  end if;

  if p_reason is null or char_length(trim(p_reason)) < 5 or char_length(p_reason) > 2000 then
    raise exception 'Provide a moderation reason of 5 to 2000 characters';
  end if;

  select user_id into v_target_user_id
    from public.posts
   where id = p_post_id
     and vin_moderation_removed_at is null
   for update;

  if v_target_user_id is null then
    raise exception 'Post not found or already removed';
  end if;
  if v_target_user_id is distinct from p_target_user_id then
    raise exception 'The target account ID does not match this post';
  end if;

  insert into public.vin_moderation_actions
    (target_user_id, action_type, content_type, content_reference, reason, created_by)
  values
    (v_target_user_id, 'content_removed', 'post', p_post_id::text, trim(p_reason), auth.uid())
  returning id into v_action_id;

  update public.posts
     set vin_moderation_removed_at = now(),
         vin_moderation_removed_by = auth.uid(),
         vin_moderation_removal_reason = trim(p_reason)
   where id = p_post_id;

  return v_action_id;
end;
$$;

revoke all on function public.vin_moderate_post(uuid, uuid, text) from public;
grant execute on function public.vin_moderate_post(uuid, uuid, text) to authenticated;

-- Extend the appeal trigger: approving an appeal linked to a post-removal action
-- restores the original post as well as reversing the audit-ledger entry.
create or replace function public.vin_reverse_action_on_approved_appeal()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_action public.vin_moderation_actions%rowtype;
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
       and status = 'active'
    returning * into v_action;

    if found
       and v_action.action_type = 'content_removed'
       and v_action.content_type = 'post'
       and v_action.content_reference ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$' then
      update public.posts
         set vin_moderation_removed_at = null,
             vin_moderation_removed_by = null,
             vin_moderation_removal_reason = null
       where id = v_action.content_reference::uuid;
    end if;
  end if;
  return new;
end;
$$;
