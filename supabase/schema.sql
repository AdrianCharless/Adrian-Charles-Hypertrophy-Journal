-- =====================================================================
-- Hyper Trophy / Aleena's Lifts: cloud schema for Supabase
-- Run this ONCE in the Supabase dashboard: SQL Editor > New query > paste > Run.
-- It is safe to run again later (everything is "create or replace" / "if not exists").
--
-- Privacy model (enforced by the database itself, not by the app):
--   * Your workouts table is private. Only you can read or write your own rows.
--   * Friends never see your workout log. They only see POSTS you chose to share,
--     which are self-contained snapshots.
--   * A post is visible to its author and to the author's ACCEPTED friends only.
--   * Likes and comments are visible to anyone who can see the post.
--   * Nobody can read anybody's email address (it lives in auth.users, not here).
-- =====================================================================

-- ---------- profiles ----------------------------------------------------
create table if not exists public.profiles (
  id           uuid primary key references auth.users(id) on delete cascade,
  username     text not null unique,
  display_name text not null default '',
  created_at   timestamptz not null default now(),
  constraint profiles_username_format check (username ~ '^[a-z0-9_]{3,20}$'),
  constraint profiles_display_name_len check (char_length(display_name) <= 40)
);

-- Create a profile automatically when someone signs up. The app passes the wanted
-- username in the sign-up metadata. If it is invalid or already taken we fall back to
-- a generated one so sign-up never fails; the user can change it later.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  wanted text := lower(coalesce(new.raw_user_meta_data->>'username', ''));
  final  text;
  shown  text := left(coalesce(new.raw_user_meta_data->>'display_name', ''), 40);
begin
  if wanted ~ '^[a-z0-9_]{3,20}$' and not exists (select 1 from public.profiles where username = wanted) then
    final := wanted;
  else
    final := 'user_' || substr(replace(new.id::text, '-', ''), 1, 8);
  end if;
  begin
    insert into public.profiles (id, username, display_name) values (new.id, final, shown);
  exception when unique_violation then
    insert into public.profiles (id, username, display_name)
    values (new.id, 'user_' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 12), shown);
  end;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- workouts (private cloud copy of each person's own log) -----------
create table if not exists public.workouts (
  user_id    uuid    not null references public.profiles(id) on delete cascade,
  id         text    not null,
  data       jsonb   not null,
  deleted    boolean not null default false,
  updated_at bigint  not null,                          -- client clock in ms, used for last-write-wins
  synced_at  timestamptz not null default clock_timestamp(), -- server clock, used as the pull cursor
  primary key (user_id, id),
  constraint workouts_id_format check (id ~ '^[A-Za-z0-9_-]{1,64}$'),
  constraint workouts_data_size check (octet_length(data::text) <= 100000)
);
create index if not exists workouts_pull_idx on public.workouts (user_id, synced_at);

-- Last-write-wins on the server: a stale or repeated write is silently ignored, so an old
-- phone that comes back online can never overwrite newer data. Every accepted write gets a
-- fresh synced_at so other devices notice it.
create or replace function public.workouts_guard()
returns trigger
language plpgsql
as $$
begin
  if tg_op = 'UPDATE' and new.updated_at <= old.updated_at then
    return null;
  end if;
  new.synced_at := clock_timestamp();
  return new;
end;
$$;

drop trigger if exists workouts_guard_trg on public.workouts;
create trigger workouts_guard_trg
  before insert or update on public.workouts
  for each row execute function public.workouts_guard();

-- ---------- friendships ---------------------------------------------------------
create table if not exists public.friendships (
  requester  uuid not null references public.profiles(id) on delete cascade,
  addressee  uuid not null references public.profiles(id) on delete cascade,
  status     text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  primary key (requester, addressee),
  constraint friendships_not_self check (requester <> addressee)
);
-- Only one friendship row per pair of people, whichever direction it was requested in.
create unique index if not exists friendships_pair_idx
  on public.friendships (least(requester, addressee), greatest(requester, addressee));
create index if not exists friendships_addressee_idx on public.friendships (addressee);

-- Is the signed-in user friends (accepted) with `other`? Uses auth.uid() internally, so it
-- cannot be used to probe whether two OTHER people are friends.
create or replace function public.is_my_friend(other uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.friendships f
    where f.status = 'accepted'
      and ((f.requester = auth.uid() and f.addressee = other)
        or (f.requester = other and f.addressee = auth.uid()))
  );
$$;

-- ---------- posts, likes, comments ------------------------------------------------
create table if not exists public.posts (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  workout_id text,
  caption    text not null default '' check (char_length(caption) <= 500),
  snapshot   jsonb not null check (octet_length(snapshot::text) <= 60000),
  created_at timestamptz not null default now()
);
create index if not exists posts_created_idx on public.posts (created_at desc);
create index if not exists posts_user_idx on public.posts (user_id, created_at desc);

create table if not exists public.post_likes (
  post_id    uuid not null references public.posts(id) on delete cascade,
  user_id    uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);

create table if not exists public.post_comments (
  id         uuid primary key default gen_random_uuid(),
  post_id    uuid not null references public.posts(id) on delete cascade,
  user_id    uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  body       text not null check (char_length(body) between 1 and 500),
  created_at timestamptz not null default now()
);
create index if not exists post_comments_post_idx on public.post_comments (post_id, created_at);

-- ---------- lookups the app needs ------------------------------------------------------
-- Is this username free? Callable before the person has an account.
create or replace function public.username_available(name text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select lower(name) ~ '^[a-z0-9_]{3,20}$'
     and not exists (select 1 from public.profiles where username = lower(name));
$$;

-- Find people by the start of their username (3+ characters, max 10 results, never yourself).
create or replace function public.find_users(prefix text)
returns table (id uuid, username text, display_name text)
language sql
stable
security definer
set search_path = public
as $$
  select p.id, p.username, p.display_name
  from public.profiles p
  where char_length(coalesce(prefix, '')) >= 3
    and left(p.username, char_length(prefix)) = lower(prefix)
    and p.id <> auth.uid()
  order by p.username
  limit 10;
$$;

-- Permanently delete the signed-in person's account and everything they own.
create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = public, auth
as $$
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;
  delete from auth.users where id = auth.uid(); -- cascades to profile, workouts, friendships, posts, likes, comments
end;
$$;

-- ---------- row level security ------------------------------------------------------------
alter table public.profiles       enable row level security;
alter table public.workouts       enable row level security;
alter table public.friendships    enable row level security;
alter table public.posts          enable row level security;
alter table public.post_likes     enable row level security;
alter table public.post_comments  enable row level security;

-- profiles: any signed-in person can look up usernames and display names; you can only edit your own.
drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles for select to authenticated using (true);
drop policy if exists profiles_update on public.profiles;
create policy profiles_update on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

-- workouts: strictly private to the owner. No delete policy: deletions are synced as "deleted" flags.
drop policy if exists workouts_select on public.workouts;
create policy workouts_select on public.workouts for select to authenticated using (user_id = auth.uid());
drop policy if exists workouts_insert on public.workouts;
create policy workouts_insert on public.workouts for insert to authenticated with check (user_id = auth.uid());
drop policy if exists workouts_update on public.workouts;
create policy workouts_update on public.workouts for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- friendships: you can see requests you sent or received.
drop policy if exists friendships_select on public.friendships;
create policy friendships_select on public.friendships for select to authenticated
  using (auth.uid() in (requester, addressee));
-- You can only send a request as yourself, and it always starts as pending.
drop policy if exists friendships_insert on public.friendships;
create policy friendships_insert on public.friendships for insert to authenticated
  with check (requester = auth.uid() and status = 'pending');
-- Only the person who RECEIVED a request can accept it (and only the status column can change).
drop policy if exists friendships_update on public.friendships;
create policy friendships_update on public.friendships for update to authenticated
  using (addressee = auth.uid() and status = 'pending')
  with check (addressee = auth.uid() and status = 'accepted');
-- Either person can cancel, decline or remove.
drop policy if exists friendships_delete on public.friendships;
create policy friendships_delete on public.friendships for delete to authenticated
  using (auth.uid() in (requester, addressee));

-- posts: visible to the author and the author's accepted friends.
drop policy if exists posts_select on public.posts;
create policy posts_select on public.posts for select to authenticated
  using (user_id = auth.uid() or public.is_my_friend(user_id));
drop policy if exists posts_insert on public.posts;
create policy posts_insert on public.posts for insert to authenticated with check (user_id = auth.uid());
drop policy if exists posts_update on public.posts;
create policy posts_update on public.posts for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists posts_delete on public.posts;
create policy posts_delete on public.posts for delete to authenticated using (user_id = auth.uid());

-- likes: visible when the post is visible (the subquery runs through the posts policy above).
drop policy if exists post_likes_select on public.post_likes;
create policy post_likes_select on public.post_likes for select to authenticated
  using (exists (select 1 from public.posts p where p.id = post_likes.post_id));
drop policy if exists post_likes_insert on public.post_likes;
create policy post_likes_insert on public.post_likes for insert to authenticated
  with check (user_id = auth.uid() and exists (select 1 from public.posts p where p.id = post_likes.post_id));
drop policy if exists post_likes_delete on public.post_likes;
create policy post_likes_delete on public.post_likes for delete to authenticated using (user_id = auth.uid());

-- comments: visible when the post is visible. The author, or the post's owner, can delete a comment.
drop policy if exists post_comments_select on public.post_comments;
create policy post_comments_select on public.post_comments for select to authenticated
  using (exists (select 1 from public.posts p where p.id = post_comments.post_id));
drop policy if exists post_comments_insert on public.post_comments;
create policy post_comments_insert on public.post_comments for insert to authenticated
  with check (user_id = auth.uid() and exists (select 1 from public.posts p where p.id = post_comments.post_id));
drop policy if exists post_comments_delete on public.post_comments;
create policy post_comments_delete on public.post_comments for delete to authenticated
  using (user_id = auth.uid()
         or exists (select 1 from public.posts p where p.id = post_comments.post_id and p.user_id = auth.uid()));

-- ---------- privileges (belt and braces on top of RLS) -------------------------------------
revoke all on public.profiles, public.workouts, public.friendships, public.posts,
              public.post_likes, public.post_comments from anon, authenticated;

grant select on public.profiles to authenticated;
grant update (username, display_name) on public.profiles to authenticated;

grant select, insert, update on public.workouts to authenticated;

grant select, insert, delete on public.friendships to authenticated;
grant update (status) on public.friendships to authenticated;

grant select, insert, delete on public.posts to authenticated;
grant update (caption) on public.posts to authenticated;

grant select, insert, delete on public.post_likes to authenticated;
grant select, insert, delete on public.post_comments to authenticated;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
revoke all on function public.find_users(text) from public, anon;
grant execute on function public.find_users(text) to authenticated;
revoke all on function public.is_my_friend(uuid) from public, anon;
grant execute on function public.is_my_friend(uuid) to authenticated;
grant execute on function public.username_available(text) to anon, authenticated;
