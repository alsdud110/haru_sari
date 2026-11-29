-- 친구는 서로 맺는다 (2026-11-29, 실기기에서 써 보고 바꿈).
-- 여러 번 실행해도 안전하게 썼다. 20261127000000_invite_rewards.sql 다음에 실행한다.
--
-- 바뀌는 것
--   - 코드로 친구를 추가하면 상대 친구 목록에도 내가 생긴다 (friend_follows 를 양쪽으로 넣는다).
--     상대가 이미 친구 10명이면 상대 쪽 줄은 넣지 않는다.
--   - 초대 보상을 받으면 초대한 사람과 바로 친구가 된다 (따로 "친구 추가"를 누르지 않아도).
--   - 친구 끊기는 양쪽 다 지운다 (unfriend).
--   - 공유를 멈춰도 친구는 남는다. 친구에게는 "공유한 루틴이 없어요"로 보인다.
--   - 공유하지 않는 친구도 목록에 나온다: 닉네임은 user_state 에서, 미니미는 기본 모습.
--   - 지금까지 한쪽만 맺어진 친구도 양쪽으로 채운다.

-- 두 사람을 친구로. a 쪽은 부른 함수가 상한을 이미 확인했다. b 쪽은 10명 미만일 때만.
-- b 는 잠그지 않는다: 서로 동시에 추가하면 교착이 나므로. 동시에 몰리면 b 가 10명을 조금 넘을 수 있다 (해는 없다).
create or replace function public._befriend(a uuid, b uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  insert into public.friend_follows (follower, owner) values (a, b) on conflict do nothing;
  if (select count(*) from public.friend_follows f where f.follower = b) < 10 then
    insert into public.friend_follows (follower, owner) values (b, a) on conflict do nothing;
  end if;
end $$;

revoke all on function public._befriend(uuid, uuid) from public, anon, authenticated;

-- 친구 추가: 이제 양쪽으로. reason: not_found / self / limit
create or replace function public.follow_share(p_code text)
returns table (ok boolean, reason text)
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  v_code text := public._normalize_share_code(p_code);
  v_owner uuid;
begin
  if uid is null then raise exception 'not signed in'; end if;
  if v_code is not null then
    select r.user_id into v_owner from public.routine_shares r where r.code = v_code;
  end if;
  if v_owner is null then return query select false, 'not_found'::text; return; end if;
  if v_owner = uid then return query select false, 'self'::text; return; end if;

  perform pg_advisory_xact_lock(hashtextextended(uid::text, 0));
  if not exists (select 1 from public.friend_follows f where f.follower = uid and f.owner = v_owner)
     and (select count(*) from public.friend_follows f where f.follower = uid) >= 10 then
    return query select false, 'limit'::text; return;
  end if;

  -- 이미 내 쪽은 친구여도 상대 쪽이 빠져 있으면 채운다
  perform public._befriend(uid, v_owner);
  return query select true, null::text;
end $$;

-- 친구 끊기: 양쪽 다 (알림 고른 것도 함께 지워진다)
create or replace function public.unfriend(p_friend uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not signed in'; end if;
  delete from public.friend_follows f
   where (f.follower = uid and f.owner = p_friend) or (f.follower = p_friend and f.owner = uid);
end $$;

-- 공유 멈추기: 코드만 지운다. 친구는 남는다.
create or replace function public.stop_routine_share()
returns void language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not signed in'; end if;
  delete from public.routine_shares where user_id = uid;
end $$;

-- 친구 목록: 공유하지 않는 친구도 나온다 (루틴 없음, 기본 미니미, 닉네임은 user_state).
drop function if exists public.my_friend_routines();
create function public.my_friend_routines()
returns table (owner uuid, nickname text, look jsonb, routines jsonb, updated_at timestamptz, alarm_ids jsonb)
language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not signed in'; end if;
  return query
    select f.owner,
           coalesce(s.nickname, left(btrim(coalesce(u.nickname, '')), 20)),
           coalesce(s.look, '{}'::jsonb),
           coalesce(s.routines, '[]'::jsonb),
           coalesce(s.updated_at, f.created_at),
           f.alarm_ids
      from public.friend_follows f
      left join public.routine_shares s on s.user_id = f.owner
      left join public.user_state u on u.user_id = f.owner
     where f.follower = uid
     order by f.created_at;
end $$;

-- 초대 보상: 받으면 초대한 사람과 바로 친구가 된다. 나머지는 20261127000000 과 같다.
create or replace function public.claim_invite(p_code text)
returns table (ok boolean, reason text, gained int, level int, xp int, total_xp int, coins int)
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  v_code text := public._normalize_share_code(p_code);
  v_inviter uuid;
  joined timestamptz;
  given int;
  w public.wallets;
begin
  if uid is null then raise exception 'not signed in'; end if;

  select * into w from public.wallets wl where wl.user_id = uid for update;
  if not found then
    insert into public.wallets (user_id) values (uid) returning * into w;
  end if;

  if v_code is not null then
    select r.user_id into v_inviter from public.routine_shares r where r.code = v_code;
  end if;
  if v_inviter is null then
    return query select false, 'not_found'::text, 0, w.level, w.xp, w.total_xp, w.coins; return;
  end if;
  if v_inviter = uid then
    return query select false, 'self'::text, 0, w.level, w.xp, w.total_xp, w.coins; return;
  end if;
  if exists (select 1 from public.invite_claims c where c.claimer = uid) then
    return query select false, 'claimed'::text, 0, w.level, w.xp, w.total_xp, w.coins; return;
  end if;
  select u.created_at into joined from auth.users u where u.id = uid;
  if joined is null or joined <= now() - interval '48 hours'
     or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    return query select false, 'not_new'::text, 0, w.level, w.xp, w.total_xp, w.coins; return;
  end if;

  begin
    insert into public.invite_claims (claimer, inviter) values (uid, v_inviter);
  exception when unique_violation then
    return query select false, 'claimed'::text, 0, w.level, w.xp, w.total_xp, w.coins; return;
  end;

  update public.wallets wl set coins = wl.coins + 30, updated_at = now() where wl.user_id = uid returning * into w;

  perform pg_advisory_xact_lock(hashtextextended(v_inviter::text, 2));
  select count(*) into given from public.invite_claims c where c.inviter = v_inviter;
  if given <= 10 then
    insert into public.wallets (user_id, coins) values (v_inviter, 30)
      on conflict (user_id) do update set coins = public.wallets.coins + 30, updated_at = now();
  end if;

  -- 새 계정이라 내 친구 수 상한은 걸리지 않는다. 그래도 지킨다.
  perform pg_advisory_xact_lock(hashtextextended(uid::text, 0));
  if (select count(*) from public.friend_follows f where f.follower = uid) < 10 then
    perform public._befriend(uid, v_inviter);
  end if;

  return query select true, null::text, 30, w.level, w.xp, w.total_xp, w.coins;
end $$;

revoke all on function public.follow_share(text) from public, anon;
revoke all on function public.unfriend(uuid) from public, anon;
revoke all on function public.stop_routine_share() from public, anon;
revoke all on function public.my_friend_routines() from public, anon;
revoke all on function public.claim_invite(text) from public, anon;
grant execute on function public.follow_share(text) to authenticated;
grant execute on function public.unfriend(uuid) to authenticated;
grant execute on function public.stop_routine_share() to authenticated;
grant execute on function public.my_friend_routines() to authenticated;
grant execute on function public.claim_invite(text) to authenticated;

-- 한쪽만 맺어진 친구를 채운다 (상대가 10명 미만일 때만, 먼저 맺은 순서대로).
insert into public.friend_follows (follower, owner, created_at)
select x.owner, x.follower, x.created_at
  from (
    select f.*, row_number() over (partition by f.owner order by f.created_at) as n
      from public.friend_follows f
     where not exists (select 1 from public.friend_follows g where g.follower = f.owner and g.owner = f.follower)
  ) x
 where x.n <= 10 - (select count(*) from public.friend_follows h where h.follower = x.owner)
on conflict do nothing;
