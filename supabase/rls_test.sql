-- =====================================================================
-- Privacy self-test for schema.sql. GENERATED FILE.
-- Run in the Supabase SQL Editor AFTER schema.sql. It creates four throwaway people,
-- tries to break the privacy rules as each of them, and rolls everything back at the end.
-- If any rule is broken you get an error that starts with FAIL. If you see
-- ALL PRIVACY TESTS PASSED in the result, the rules held.
-- =====================================================================
begin;
reset role;
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000a1', 'alice_t@example.test', '{"username":"alice_t","display_name":"Alice"}'),
  ('00000000-0000-0000-0000-0000000000b2', 'bob_t@example.test',   '{"username":"bob_t","display_name":"Bob"}'),
  ('00000000-0000-0000-0000-0000000000c3', 'carol_t@example.test', '{"username":"carol_t"}'),
  ('00000000-0000-0000-0000-0000000000d4', 'dave_t@example.test',  '{"username":"dave_t"}');
-- A and B are accepted friends. D has a PENDING request to A. C is a stranger.
insert into public.friendships (requester, addressee, status) values ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000b2', 'accepted'), ('00000000-0000-0000-0000-0000000000d4', '00000000-0000-0000-0000-0000000000a1', 'pending');
insert into public.posts (id, user_id, workout_id, caption, snapshot) values
  ('00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000a1', 'w1', 'leg day', '{"date":"2026-12-01","split":"Legs","exercises":[]}');
insert into public.workouts (user_id, id, data, updated_at) values ('00000000-0000-0000-0000-0000000000a1', 'w1', '{"secret":"alice private log"}', 100);
-- sign-up created profiles with the requested usernames
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.profiles where username in ('alice_t','bob_t','carol_t','dave_t')$q$ into n;
  if n <> 4 then raise exception 'FAIL [profiles created by trigger]: expected 4, got %', n; end if;
end $t$;

-- ===== Friends can see a post, strangers and pending requests cannot =====
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b2","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000b2', true);
set local role authenticated;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.posts$q$ into n;
  if n <> 1 then raise exception 'FAIL [friend B sees Alice post]: expected 1, got %', n; end if;
end $t$;
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c3","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000c3', true);
set local role authenticated;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.posts$q$ into n;
  if n <> 0 then raise exception 'FAIL [stranger C sees nothing]: expected 0, got %', n; end if;
end $t$;
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d4","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000d4', true);
set local role authenticated;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.posts$q$ into n;
  if n <> 0 then raise exception 'FAIL [pending D sees nothing]: expected 0, got %', n; end if;
end $t$;
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a1', true);
set local role authenticated;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.posts$q$ into n;
  if n <> 1 then raise exception 'FAIL [author sees own post]: expected 1, got %', n; end if;
end $t$;
reset role;
set local role anon;
do $t$ declare ok boolean := false; begin
  begin execute $q$select * from public.posts$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [signed-out visitor cannot read posts]: this should have been blocked'; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$select * from public.profiles$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [signed-out visitor cannot read profiles]: this should have been blocked'; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$select * from public.workouts$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [signed-out visitor cannot read workouts]: this should have been blocked'; end if;
end $t$;

-- ===== The raw workout log is private, even from friends =====
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a1', true);
set local role authenticated;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.workouts$q$ into n;
  if n <> 1 then raise exception 'FAIL [A sees own workouts]: expected 1, got %', n; end if;
end $t$;
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b2","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000b2', true);
set local role authenticated;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.workouts$q$ into n;
  if n <> 0 then raise exception 'FAIL [friend B cannot see A workouts]: expected 0, got %', n; end if;
end $t$;
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c3","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000c3', true);
set local role authenticated;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.workouts$q$ into n;
  if n <> 0 then raise exception 'FAIL [stranger C cannot see A workouts]: expected 0, got %', n; end if;
end $t$;
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b2","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000b2', true);
set local role authenticated;
do $t$ declare ok boolean := false; begin
  begin execute $q$insert into public.workouts (user_id, id, data, updated_at) values ('00000000-0000-0000-0000-0000000000a1', 'evil', '{}', 1)$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [B cannot write a workout as A]: this should have been blocked'; end if;
end $t$;
do $t$ declare n bigint := -1; begin
  begin execute $q$update public.workouts set data = '{"hacked":true}' where user_id = '00000000-0000-0000-0000-0000000000a1'$q$; get diagnostics n = row_count; exception when others then n := 0; end;
  if n <> 0 then raise exception 'FAIL [B cannot edit A workout]: changed % rows, expected 0', n; end if;
end $t$;
do $t$ declare n bigint := -1; begin
  begin execute $q$delete from public.workouts where user_id = '00000000-0000-0000-0000-0000000000a1'$q$; get diagnostics n = row_count; exception when others then n := 0; end;
  if n <> 0 then raise exception 'FAIL [B cannot delete A workout]: changed % rows, expected 0', n; end if;
end $t$;
do $t$ begin
  begin execute $q$insert into public.workouts (user_id, id, data, updated_at) values ('00000000-0000-0000-0000-0000000000b2', 'b1', '{"x":1}', 50)$q$; exception when others then raise exception 'FAIL [B can write own workout]: this should have worked, got: %', sqlerrm; end;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$delete from public.workouts where id = 'b1'$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [workouts cannot be hard deleted even by the owner]: this should have been blocked'; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$insert into public.workouts (user_id, id, data, updated_at) values ('00000000-0000-0000-0000-0000000000b2', 'bad id!', '{}', 1)$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [bad workout id rejected]: this should have been blocked'; end if;
end $t$;

-- ===== Last-write-wins: an old write can never overwrite newer data =====
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a1', true);
set local role authenticated;
do $t$ begin
  begin execute $q$insert into public.workouts (user_id, id, data, updated_at) values ('00000000-0000-0000-0000-0000000000a1', 'w1', '{"v":"new"}', 200) on conflict (user_id, id) do update set data = excluded.data, updated_at = excluded.updated_at, deleted = excluded.deleted$q$; exception when others then raise exception 'FAIL [A newer write accepted]: this should have worked, got: %', sqlerrm; end;
end $t$;
do $t$ begin
  begin execute $q$insert into public.workouts (user_id, id, data, updated_at) values ('00000000-0000-0000-0000-0000000000a1', 'w1', '{"v":"OLD"}', 150) on conflict (user_id, id) do update set data = excluded.data, updated_at = excluded.updated_at, deleted = excluded.deleted$q$; exception when others then raise exception 'FAIL [A stale write does not error]: this should have worked, got: %', sqlerrm; end;
end $t$;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.workouts where id = 'w1' and data->>'v' = 'new' and updated_at = 200$q$ into n;
  if n <> 1 then raise exception 'FAIL [stale write was ignored]: expected 1, got %', n; end if;
end $t$;

-- ===== Likes and comments follow post visibility =====
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b2","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000b2', true);
set local role authenticated;
do $t$ begin
  begin execute $q$insert into public.post_likes (post_id, user_id) values ('00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000b2')$q$; exception when others then raise exception 'FAIL [friend B can like]: this should have worked, got: %', sqlerrm; end;
end $t$;
do $t$ begin
  begin execute $q$insert into public.post_comments (id, post_id, user_id, body) values ('00000000-0000-0000-0000-00000000c001', '00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000b2', 'nice lift')$q$; exception when others then raise exception 'FAIL [friend B can comment]: this should have worked, got: %', sqlerrm; end;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$insert into public.post_likes (post_id, user_id) values ('00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000a1')$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [B cannot like as someone else]: this should have been blocked'; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$insert into public.post_comments (post_id, user_id, body) values ('00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000a1', 'fake')$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [B cannot comment as someone else]: this should have been blocked'; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$insert into public.post_comments (post_id, user_id, body) values ('00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000b2', '')$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [empty comment rejected]: this should have been blocked'; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$insert into public.post_comments (post_id, user_id, body) values ('00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000b2', repeat('x', 501))$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [501 character comment rejected]: this should have been blocked'; end if;
end $t$;
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c3","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000c3', true);
set local role authenticated;
do $t$ declare ok boolean := false; begin
  begin execute $q$insert into public.post_likes (post_id, user_id) values ('00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000c3')$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [stranger C cannot like]: this should have been blocked'; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$insert into public.post_comments (post_id, user_id, body) values ('00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000c3', 'hi')$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [stranger C cannot comment]: this should have been blocked'; end if;
end $t$;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.post_likes$q$ into n;
  if n <> 0 then raise exception 'FAIL [stranger C sees no likes]: expected 0, got %', n; end if;
end $t$;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.post_comments$q$ into n;
  if n <> 0 then raise exception 'FAIL [stranger C sees no comments]: expected 0, got %', n; end if;
end $t$;
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a1', true);
set local role authenticated;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.post_likes$q$ into n;
  if n <> 1 then raise exception 'FAIL [author sees the like]: expected 1, got %', n; end if;
end $t$;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.post_comments$q$ into n;
  if n <> 1 then raise exception 'FAIL [author sees the comment]: expected 1, got %', n; end if;
end $t$;
do $t$ begin
  begin execute $q$delete from public.post_comments where id = '00000000-0000-0000-0000-00000000c001'$q$; exception when others then raise exception 'FAIL [post owner can remove a comment on their post]: this should have worked, got: %', sqlerrm; end;
end $t$;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.post_comments$q$ into n;
  if n <> 0 then raise exception 'FAIL [comment gone]: expected 0, got %', n; end if;
end $t$;

-- ===== Only the author controls a post =====
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b2","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000b2', true);
set local role authenticated;
do $t$ declare n bigint := -1; begin
  begin execute $q$delete from public.posts where id = '00000000-0000-0000-0000-00000000f001'$q$; get diagnostics n = row_count; exception when others then n := 0; end;
  if n <> 0 then raise exception 'FAIL [friend B cannot delete the post]: changed % rows, expected 0', n; end if;
end $t$;
do $t$ declare n bigint := -1; begin
  begin execute $q$update public.posts set caption = 'hacked' where id = '00000000-0000-0000-0000-00000000f001'$q$; get diagnostics n = row_count; exception when others then n := 0; end;
  if n <> 0 then raise exception 'FAIL [friend B cannot edit the caption]: changed % rows, expected 0', n; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$insert into public.posts (user_id, snapshot) values ('00000000-0000-0000-0000-0000000000a1', '{}')$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [B cannot post as A]: this should have been blocked'; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$update public.posts set snapshot = '{}' where id = '00000000-0000-0000-0000-00000000f001'$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [B cannot change a post snapshot (column not editable)]: this should have been blocked'; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$insert into public.posts (user_id, snapshot, caption) values ('00000000-0000-0000-0000-0000000000b2', '{}', repeat('x', 501))$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [post caption over 500 characters rejected]: this should have been blocked'; end if;
end $t$;

-- ===== Friend requests =====
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c3","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000c3', true);
set local role authenticated;
do $t$ declare ok boolean := false; begin
  begin execute $q$insert into public.friendships (requester, addressee) values ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000c3')$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [C cannot send a request as A]: this should have been blocked'; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$insert into public.friendships (requester, addressee, status) values ('00000000-0000-0000-0000-0000000000c3', '00000000-0000-0000-0000-0000000000a1', 'accepted')$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [C cannot create an already-accepted friendship]: this should have been blocked'; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$insert into public.friendships (requester, addressee) values ('00000000-0000-0000-0000-0000000000c3', '00000000-0000-0000-0000-0000000000c3')$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [C cannot befriend self]: this should have been blocked'; end if;
end $t$;
do $t$ begin
  begin execute $q$insert into public.friendships (requester, addressee) values ('00000000-0000-0000-0000-0000000000c3', '00000000-0000-0000-0000-0000000000a1')$q$; exception when others then raise exception 'FAIL [C can send a pending request to A]: this should have worked, got: %', sqlerrm; end;
end $t$;
do $t$ declare n bigint := -1; begin
  begin execute $q$update public.friendships set status = 'accepted' where requester = '00000000-0000-0000-0000-0000000000c3'$q$; get diagnostics n = row_count; exception when others then n := 0; end;
  if n <> 0 then raise exception 'FAIL [C cannot accept their own request]: changed % rows, expected 0', n; end if;
end $t$;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.posts$q$ into n;
  if n <> 0 then raise exception 'FAIL [C still cannot see the post while pending]: expected 0, got %', n; end if;
end $t$;
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a1', true);
set local role authenticated;
do $t$ declare ok boolean := false; begin
  begin execute $q$insert into public.friendships (requester, addressee) values ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000c3')$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [A cannot send a duplicate in the opposite direction]: this should have been blocked'; end if;
end $t$;
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b2","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000b2', true);
set local role authenticated;
do $t$ declare n bigint := -1; begin
  begin execute $q$update public.friendships set status = 'accepted' where requester = '00000000-0000-0000-0000-0000000000c3'$q$; get diagnostics n = row_count; exception when others then n := 0; end;
  if n <> 0 then raise exception 'FAIL [B cannot accept a request that is not addressed to them]: changed % rows, expected 0', n; end if;
end $t$;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.friendships where requester = '00000000-0000-0000-0000-0000000000c3'$q$ into n;
  if n <> 0 then raise exception 'FAIL [B cannot even see C request to A]: expected 0, got %', n; end if;
end $t$;
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a1', true);
set local role authenticated;
do $t$ begin
  begin execute $q$update public.friendships set status = 'accepted' where requester = '00000000-0000-0000-0000-0000000000c3' and addressee = '00000000-0000-0000-0000-0000000000a1'$q$; exception when others then raise exception 'FAIL [A accepts the request from C]: this should have worked, got: %', sqlerrm; end;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$update public.friendships set requester = '00000000-0000-0000-0000-0000000000b2' where requester = '00000000-0000-0000-0000-0000000000c3'$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [accepting cannot rewrite who the request is from]: this should have been blocked'; end if;
end $t$;
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c3","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000c3', true);
set local role authenticated;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.posts$q$ into n;
  if n <> 1 then raise exception 'FAIL [after acceptance C sees the post]: expected 1, got %', n; end if;
end $t$;
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a1', true);
set local role authenticated;
do $t$ begin
  begin execute $q$delete from public.friendships where requester = '00000000-0000-0000-0000-0000000000c3' and addressee = '00000000-0000-0000-0000-0000000000a1'$q$; exception when others then raise exception 'FAIL [A removes the friendship]: this should have worked, got: %', sqlerrm; end;
end $t$;
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c3","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000c3', true);
set local role authenticated;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.posts$q$ into n;
  if n <> 0 then raise exception 'FAIL [after removal C no longer sees the post]: expected 0, got %', n; end if;
end $t$;

-- ===== Profiles =====
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b2","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000b2', true);
set local role authenticated;
do $t$ declare n bigint := -1; begin
  begin execute $q$update public.profiles set display_name = 'hacked' where id = '00000000-0000-0000-0000-0000000000a1'$q$; get diagnostics n = row_count; exception when others then n := 0; end;
  if n <> 0 then raise exception 'FAIL [B cannot edit A profile]: changed % rows, expected 0', n; end if;
end $t$;
do $t$ begin
  begin execute $q$update public.profiles set display_name = 'Bobby' where id = '00000000-0000-0000-0000-0000000000b2'$q$; exception when others then raise exception 'FAIL [B can edit own display name]: this should have worked, got: %', sqlerrm; end;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$update public.profiles set id = gen_random_uuid() where id = '00000000-0000-0000-0000-0000000000b2'$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [B cannot change a profile id]: this should have been blocked'; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$update public.profiles set username = 'No Spaces!' where id = '00000000-0000-0000-0000-0000000000b2'$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [bad username format rejected]: this should have been blocked'; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$update public.profiles set username = 'alice_t' where id = '00000000-0000-0000-0000-0000000000b2'$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [taken username rejected]: this should have been blocked'; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$delete from public.profiles where id = '00000000-0000-0000-0000-0000000000a1'$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [B cannot create or delete profiles directly]: this should have been blocked'; end if;
end $t$;

-- ===== Search and username checks =====
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b2","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000b2', true);
set local role authenticated;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.find_users('ali')$q$ into n;
  if n <> 1 then raise exception 'FAIL [find_users finds alice by prefix]: expected 1, got %', n; end if;
end $t$;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.find_users('bob')$q$ into n;
  if n <> 0 then raise exception 'FAIL [find_users excludes yourself]: expected 0, got %', n; end if;
end $t$;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.find_users('al')$q$ into n;
  if n <> 0 then raise exception 'FAIL [find_users needs 3+ characters]: expected 0, got %', n; end if;
end $t$;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.find_users('')$q$ into n;
  if n <> 0 then raise exception 'FAIL [find_users cannot dump everyone]: expected 0, got %', n; end if;
end $t$;
reset role;
set local role anon;
do $t$ declare n bigint; begin
  execute $q$select case when public.username_available('alice_t') then 1 else 0 end$q$ into n;
  if n <> 0 then raise exception 'FAIL [username taken]: expected 0, got %', n; end if;
end $t$;
do $t$ declare n bigint; begin
  execute $q$select case when public.username_available('brand_new') then 1 else 0 end$q$ into n;
  if n <> 1 then raise exception 'FAIL [username free]: expected 1, got %', n; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$select * from public.find_users('ali')$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [signed-out visitor cannot search people]: this should have been blocked'; end if;
end $t$;
do $t$ declare ok boolean := false; begin
  begin execute $q$select public.delete_my_account()$q$; exception when others then ok := true; end;
  if not ok then raise exception 'FAIL [signed-out visitor cannot delete accounts]: this should have been blocked'; end if;
end $t$;

-- ===== Account deletion removes everything that person owned =====
reset role;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d4","role":"authenticated"}', true), set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000d4', true);
set local role authenticated;
do $t$ begin
  begin execute $q$select public.delete_my_account()$q$; exception when others then raise exception 'FAIL [D deletes their account]: this should have worked, got: %', sqlerrm; end;
end $t$;
reset role;
do $t$ declare n bigint; begin
  execute $q$select count(*) from auth.users where id = '00000000-0000-0000-0000-0000000000d4'$q$ into n;
  if n <> 0 then raise exception 'FAIL [D auth user gone]: expected 0, got %', n; end if;
end $t$;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.profiles where id = '00000000-0000-0000-0000-0000000000d4'$q$ into n;
  if n <> 0 then raise exception 'FAIL [D profile gone]: expected 0, got %', n; end if;
end $t$;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.friendships where requester = '00000000-0000-0000-0000-0000000000d4' or addressee = '00000000-0000-0000-0000-0000000000d4'$q$ into n;
  if n <> 0 then raise exception 'FAIL [D friendships gone]: expected 0, got %', n; end if;
end $t$;
do $t$ declare n bigint; begin
  execute $q$select count(*) from public.profiles where id in ('00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000b2','00000000-0000-0000-0000-0000000000c3')$q$ into n;
  if n <> 3 then raise exception 'FAIL [other people untouched]: expected 3, got %', n; end if;
end $t$;
reset role;
rollback;
select 'ALL PRIVACY TESTS PASSED' as result;
