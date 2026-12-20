-- Grant authenticated users the table privileges required by the
-- RLS policies for submitting and viewing their own safety reports.
grant insert, select, update on public.vin_safety_reports to authenticated;
