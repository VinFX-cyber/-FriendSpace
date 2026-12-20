-- Allow approved Vin App support agents to update safety report review status.
grant update on public.vin_safety_reports to authenticated;

drop policy if exists "Support agents can update safety reports" on public.vin_safety_reports;
create policy "Support agents can update safety reports"
on public.vin_safety_reports
for update to authenticated
using (
  exists (select 1 from public.support_agents a where a.user_id = auth.uid())
)
with check (
  exists (select 1 from public.support_agents a where a.user_id = auth.uid())
);
