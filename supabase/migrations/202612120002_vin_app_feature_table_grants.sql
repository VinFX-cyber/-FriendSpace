-- Vin App feature table privileges
-- RLS remains enabled and continues to enforce per-user access.
-- These grants allow authenticated clients to reach the tables through Supabase;
-- the policies in the foundation migration still control which rows/actions are allowed.

grant usage on schema public to authenticated;

grant select, insert, update, delete on table
  public.vin_groups,
  public.vin_group_members,
  public.vin_marketplace_listings,
  public.vin_events,
  public.vin_event_attendees,
  public.vin_saved_posts
to authenticated;

grant execute on function public.vin_is_group_member(uuid) to authenticated;
