-- Add optional, manually entered profile location fields for Vin App.
-- No GPS or automatic location collection is used.
alter table public.profiles
  add column if not exists city text,
  add column if not exists hometown text,
  add column if not exists country text;
