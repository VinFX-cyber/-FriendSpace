-- FriendSpace MVP: explicit audience on posts.
-- Safe to run more than once; the client also falls back when an older schema is live.
alter table public.posts
  add column if not exists privacy text not null default 'public';

alter table public.posts
  drop constraint if exists posts_privacy_check;

alter table public.posts
  add constraint posts_privacy_check
  check (privacy in ('public', 'friends', 'private'));

create index if not exists posts_created_at_idx on public.posts (created_at desc);
create index if not exists posts_privacy_idx on public.posts (privacy);
