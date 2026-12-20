-- Add an accountable review outcome to each Vin App safety report.
alter table public.vin_safety_reports
  add column if not exists review_decision text
    check (review_decision is null or review_decision in ('violation_confirmed','no_violation','insufficient_evidence')),
  add column if not exists review_notes text
    check (review_notes is null or char_length(review_notes) <= 2000),
  add column if not exists reviewed_by uuid references auth.users(id) on delete set null,
  add column if not exists reviewed_at timestamptz;

