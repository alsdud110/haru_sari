-- 성장 속도 조정과 받기 버튼이 있는 선물 (2026-12-10 정함)
-- 여러 번 실행해도 안전하게 썼다. 20261201000000_xmas_season.sql 다음에 실행한다.
--
-- ★ 이 앱 버전(광고 20코인·새 레벨 곡선·보상 알림 팝업)이 스토어에 출시되는 날 실행한다.
--   먼저 실행하면 예전 앱은 화면에 잠깐 예전 숫자(+10코인, 예전 레벨 진행)를 보였다가 서버 지갑으로 맞춰진다.
--
-- 1) 광고 보상: 한 번에 10 → 20코인 (하루 5번 그대로). lib/data/rewards.dart AdRules.coins 와 같다.
-- 2) 레벨 곡선: 다음 레벨까지 `레벨 × 50` → `20 + 레벨 × 25`. lib/data/rewards.dart RewardRules.xpToNext 와 같다.
--    기존 사용자는 누적 경험치(total_xp)로 레벨을 다시 계산한다. 새 곡선이 모든 구간에서 더 싸서 내려가는 사람은 없다.
--    레벨은 바로 바뀌고, 오른 레벨마다 레벨업 코인 20은 선물(아래 3)로 보낸다 → 팝업에서 [받기]를 눌러야 들어온다.
-- 3) 선물 reward_notices: 서버가 선물을 만들어 두면, 앱을 켤 때 팝업이 뜨고 [받기]를 누르면 그때 코인이 들어온다.
--    만들 때는 지갑에 넣지 않는다. claim_reward_notice 가 한 번만 지급한다 (두 번 눌러도, 두 기기에서 눌러도 한 번).
--    안 누르면 다음에 켤 때 다시 뜬다. 예전 앱에는 팝업이 없으므로 업데이트한 뒤에 받는다.
--    같은 kind 는 한 사람에 한 번만 생긴다 → 같은 선물을 두 번 줄 수 없다.
--    나중에 이벤트 선물을 줄 때도 쓴다 (맨 아래 예시).
-- 4) 크리스마스 선물: 이미 가입한 사람 전원 + 이벤트 기간(~2027-01-10 한국 시각)에 새로 가입하는 사람.
--    reward_settings.xmas_gift_coins 만큼 (처음 100). 한 사람에 한 번 (kind 'xmas_gift_2026').
--    신규 가입 선물(welcome_coins)도 만들어 두었지만 처음엔 꺼 둔다 (0). 켜려면:
--      update public.reward_settings set welcome_coins = 100;
--    익명 계정은 둘 다 받지 않는다 (공개 키로 계정을 찍어낼 수 있다. 초대 보상과 같은 이유).
--    ★ 크리스마스 선물 양은 이 파일을 실행하기 전에 아래 reward_settings 의 기본값(100)을 고친다.
--      실행한 뒤 기존 사용자에게 만들어진 선물의 양은 바뀌지 않는다 (기간 중 새 가입자 몫만 update 로 바꿀 수 있다).

-- ───────── 3) 선물 (받기 버튼) ─────────

create table if not exists public.reward_notices (
  id         bigint generated always as identity primary key,
  user_id    uuid not null references auth.users (id) on delete cascade,
  kind       text not null,
  title      text not null,
  body       text not null,
  coins      int not null default 0 check (coins >= 0),
  created_at timestamptz not null default now(),
  claimed_at timestamptz, -- [받기]를 누른 때. null 이면 아직 안 받음
  unique (user_id, kind)
);

alter table public.reward_notices enable row level security;

-- 읽기만. 만들기는 _grant_notice, 받기는 claim_reward_notice 로만.
drop policy if exists "read own reward notices" on public.reward_notices;
create policy "read own reward notices" on public.reward_notices
  for select to authenticated using (user_id = (select auth.uid()));

-- 선물을 만들어 둔다 (지갑에는 아직 넣지 않는다). 같은 kind 가 이미 있으면 아무것도 하지 않고 false.
-- (SQL 편집기에서 이벤트 선물을 보낼 때도 이 함수를 쓴다)
create or replace function public._grant_notice(p_user uuid, p_kind text, p_title text, p_body text, p_coins int)
returns boolean language plpgsql security definer set search_path = '' as $$
declare
  new_id bigint;
begin
  if p_coins < 0 then raise exception 'bad coins'; end if;
  insert into public.reward_notices (user_id, kind, title, body, coins)
    values (p_user, p_kind, p_title, p_body, p_coins)
    on conflict (user_id, kind) do nothing
    returning id into new_id;
  return new_id is not null;
end $$;

revoke all on function public._grant_notice(uuid, text, text, text, int) from public, anon, authenticated;

-- 아직 안 받은 선물 (오래된 것부터, 한 번에 5개까지)
create or replace function public.pending_reward_notices()
returns table (id bigint, title text, body text, coins int)
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not signed in'; end if;
  return query
    select n.id, n.title, n.body, n.coins from public.reward_notices n
     where n.user_id = uid and n.claimed_at is null
     order by n.id
     limit 5;
end $$;

-- [받기]: 내 선물이고 아직 안 받았으면 코인을 지갑에 넣는다. 이미 받았으면 넣지 않는다.
-- 어느 쪽이든 지금 지갑을 돌려준다 (앱은 그 값으로 맞춘다). 내 선물이 아니면 거절.
create or replace function public.claim_reward_notice(p_id bigint)
returns table (level int, xp int, total_xp int, coins int)
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  n public.reward_notices;
  w public.wallets;
begin
  if uid is null then raise exception 'not signed in'; end if;
  select * into n from public.reward_notices r where r.id = p_id and r.user_id = uid for update;
  if not found then raise exception 'no such gift'; end if;
  if n.claimed_at is null then
    update public.reward_notices r set claimed_at = now() where r.id = p_id;
    insert into public.wallets (user_id, coins) values (uid, n.coins)
      on conflict (user_id) do update set coins = wallets.coins + n.coins, updated_at = now();
  end if;
  select * into w from public.wallets x where x.user_id = uid;
  return query select w.level, w.xp, w.total_xp, w.coins;
end $$;

revoke all on function public.pending_reward_notices() from public, anon;
revoke all on function public.claim_reward_notice(bigint) from public, anon;
grant execute on function public.pending_reward_notices() to authenticated;
grant execute on function public.claim_reward_notice(bigint) to authenticated;

-- ───────── 1) 광고 보상 20코인 ─────────
-- 20261113000000_ad_rewards.sql 의 함수에서 지급액만 바꿨다.

create or replace function public.claim_ad_reward(p_day date)
returns table (ok boolean, used int, level int, xp int, total_xp int, coins int)
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  today date := (now() at time zone 'utc')::date;
  n int;
  w public.wallets;
begin
  if uid is null then raise exception 'not signed in'; end if;
  if p_day > today + 1 or p_day < today - 1 then raise exception 'day out of range'; end if;

  select * into w from public.wallets where user_id = uid for update;
  if not found then
    insert into public.wallets (user_id) values (uid) returning * into w;
  end if;

  select ad_rewards.used into n from public.ad_rewards where user_id = uid and day = p_day;
  n := coalesce(n, 0);
  if n >= 5 then
    return query select false, n, w.level, w.xp, w.total_xp, w.coins;
    return;
  end if;

  insert into public.ad_rewards (user_id, day, used) values (uid, p_day, 1)
    on conflict (user_id, day) do update set used = ad_rewards.used + 1, updated_at = now();
  update public.wallets set coins = wallets.coins + 20, updated_at = now()
   where user_id = uid returning * into w;
  return query select true, n + 1, w.level, w.xp, w.total_xp, w.coins;
end $$;

revoke all on function public.claim_ad_reward(date) from public, anon;
grant execute on function public.claim_ad_reward(date) to authenticated;

-- ───────── 2) 레벨 곡선 20 + 레벨 × 25 ─────────
-- 20261112000000_init.sql 의 함수에서 곡선만 바꿨다.

create or replace function public._add_xp(p_user uuid, p_xp int, p_coins int)
returns public.wallets language plpgsql security definer set search_path = '' as $$
declare
  w public.wallets;
  ups int := 0;
begin
  select * into w from public.wallets where user_id = p_user for update;
  if not found then
    insert into public.wallets (user_id) values (p_user) returning * into w;
  end if;
  w.xp := w.xp + p_xp;
  w.total_xp := w.total_xp + p_xp;
  while w.xp >= 20 + w.level * 25 loop
    w.xp := w.xp - (20 + w.level * 25);
    w.level := w.level + 1;
    ups := ups + 1;
  end loop;
  w.coins := w.coins + p_coins + ups * 20;
  update public.wallets
     set level = w.level, xp = w.xp, total_xp = w.total_xp, coins = w.coins, updated_at = now()
   where user_id = p_user
  returning * into w;
  return w;
end $$;

revoke all on function public._add_xp(uuid, int, int) from public, anon, authenticated;

-- 기존 사용자 레벨 다시 계산. 누적 경험치로 레벨·남은 경험치를 새 곡선으로 구한다 (다시 실행해도 같은 결과).
-- 레벨이 오른 사람에게만 오른 만큼의 레벨업 코인을 선물로 한 번 만든다 ([받기]를 눌러야 들어온다. _grant_notice 가 두 번 만들지 않는다).
do $$
declare
  r record;
  lv int;
  rest int;
begin
  for r in select * from public.wallets for update loop
    lv := 1;
    rest := r.total_xp;
    while rest >= 20 + lv * 25 loop
      rest := rest - (20 + lv * 25);
      lv := lv + 1;
    end loop;
    if lv < r.level then
      continue; -- 새 곡선에서 내려가는 일은 없지만, 혹시 있어도 레벨을 깎지 않는다
    end if;
    if lv > r.level then
      perform public._grant_notice(
        r.user_id,
        'relevel_2026_12',
        '레벨이 올랐어요!',
        format(E'레벨 기준이 더 쉬워져서\n지금까지 모은 경험치로 다시 계산했어요.\nLv %s → Lv %s\n오른 레벨만큼 코인을 받아 가세요!', r.level, lv),
        (lv - r.level) * 20
      );
    end if;
    update public.wallets set level = lv, xp = rest, updated_at = now()
     where user_id = r.user_id and (level, xp) is distinct from (lv, rest);
  end loop;
end $$;

-- ───────── 4) 크리스마스 선물 (+ 꺼 둔 신규 가입 선물) ─────────

create table if not exists public.reward_settings (
  id              int primary key default 1 check (id = 1),
  welcome_coins   int not null default 0 check (welcome_coins >= 0),
  xmas_gift_coins int not null default 100 check (xmas_gift_coins >= 0)
);

alter table public.reward_settings enable row level security; -- 정책 없음: 앱에서는 못 읽고, 트리거(security definer)만 읽는다

alter table public.reward_settings
  add column if not exists xmas_gift_coins int not null default 100 check (xmas_gift_coins >= 0);

insert into public.reward_settings (id) values (1) on conflict do nothing;

-- 크리스마스 선물 하나 (kind 가 같으면 두 번 가지 않는다)
create or replace function public._grant_xmas_gift(p_user uuid, p_coins int)
returns boolean language sql security definer set search_path = '' as $$
  select public._grant_notice(
    p_user,
    'xmas_gift_2026',
    '🎄 크리스마스 선물이 도착했어요!',
    E'한 해 동안 하루하루 살아내느라 고생 많았어요.\n크리스마스 한정 아이템을 들이는 데 보태 쓰세요!\n(1월 10일까지만 팔아요)',
    p_coins
  );
$$;

revoke all on function public._grant_xmas_gift(uuid, int) from public, anon, authenticated;

-- 이미 가입한 사람 전원에게 선물을 만들어 둔다 ([받기]를 눌러야 들어온다. 다시 실행해도 한 번만 생긴다)
do $$
declare
  amount int;
begin
  select xmas_gift_coins into amount from public.reward_settings where id = 1;
  if coalesce(amount, 0) > 0 and now() < timestamptz '2027-01-10 15:00:00+00' then
    perform public._grant_xmas_gift(u.id, amount)
       from auth.users u
      where not coalesce(u.is_anonymous, false);
  end if;
end $$;

-- 새로 가입할 때: 이벤트 기간이면 크리스마스 선물, 신규 가입 선물이 켜져 있으면 그것도
create or replace function public.grant_welcome_gift()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  st public.reward_settings;
begin
  if coalesce(new.is_anonymous, false) then return new; end if;
  select * into st from public.reward_settings where id = 1;
  if coalesce(st.xmas_gift_coins, 0) > 0 and now() < timestamptz '2027-01-10 15:00:00+00' then
    perform public._grant_xmas_gift(new.id, st.xmas_gift_coins);
  end if;
  if coalesce(st.welcome_coins, 0) > 0 then
    perform public._grant_notice(
      new.id,
      'welcome',
      '하루살이에 온 걸 환영해요!',
      E'첫 가구를 들이는 데 보태 쓰라고\n코인을 준비해 뒀어요.\n루틴을 체크하며 하루를 살아내면\n코인과 경험치가 더 쌓여요.',
      st.welcome_coins
    );
  end if;
  return new;
exception when others then
  -- 선물 때문에 가입이 막히면 안 된다
  raise warning 'welcome gift failed: %', sqlerrm;
  return new;
end $$;

revoke all on function public.grant_welcome_gift() from public, anon, authenticated;

drop trigger if exists on_auth_user_welcome on auth.users;
create trigger on_auth_user_welcome
  after insert on auth.users
  for each row execute function public.grant_welcome_gift();

-- ───────── 이벤트 선물 예시 (필요할 때 SQL 편집기에서) ─────────
-- kind 를 이벤트마다 새로 정하면 한 사람에 한 번만 생긴다. 앱을 켜면 팝업이 뜨고 [받기]를 누르면 들어온다.
--
-- select public._grant_notice(user_id, 'event_2027_newyear', '새해 선물이 도착했어요!',
--          E'올해도 하루하루 잘 살아 봐요.', 100)
--   from public.wallets;
