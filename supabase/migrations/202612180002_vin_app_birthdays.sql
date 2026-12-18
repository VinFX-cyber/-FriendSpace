-- Add a birthday field to Vin App profiles for upcoming birthday reminders.
alter table public.profiles
  add column if not exists date_of_birth date;

comment on column public.profiles.date_of_birth is
  'Optional birthday used to show upcoming birthday reminders in Vin App.';
