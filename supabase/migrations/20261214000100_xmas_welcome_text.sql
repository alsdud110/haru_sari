-- 크리스마스 기간 신규 가입자용 선물 문구
--
-- 기존 사용자에게 간 선물("한 해 동안 하루하루 살아내느라 고생 많았어요")은 오늘 처음 온 사람에게 어색하다.
-- 가입할 때 만드는 선물만 환영 문구로 바꾼다. 코인 양(reward_settings.xmas_gift_coins)과 kind('xmas_gift_2026')는 그대로라
-- 한 사람에게 두 번 가지 않는다. 이미 만들어진 선물의 문구는 바꾸지 않는다 (아래 '선택' 참고).
-- 다시 실행해도 된다.

-- 신규 가입자용 크리스마스 선물 하나
create or replace function public._grant_xmas_welcome_gift(p_user uuid, p_coins int)
returns boolean language sql security definer set search_path = '' as $$
  select public._grant_notice(
    p_user,
    'xmas_gift_2026',
    '🎄 하루살이에 온 걸 환영해요!',
    E'크리스마스 선물로 코인을 준비했어요.\n크리스마스 한정 아이템을 들이는 데 보태 쓰세요!\n(1월 10일까지만 팔아요)',
    p_coins
  );
$$;

revoke all on function public._grant_xmas_welcome_gift(uuid, int) from public, anon, authenticated;

-- 새로 가입할 때: 이벤트 기간이면 환영 문구의 크리스마스 선물, 신규 가입 선물이 켜져 있으면 그것도
-- (20261210000000_growth.sql 의 같은 함수에서 크리스마스 선물 부분만 바꿨다. 트리거는 그대로 이 함수를 부른다)
create or replace function public.grant_welcome_gift()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  st public.reward_settings;
begin
  if coalesce(new.is_anonymous, false) then return new; end if;
  select * into st from public.reward_settings where id = 1;
  if coalesce(st.xmas_gift_coins, 0) > 0 and now() < timestamptz '2027-01-10 15:00:00+00' then
    perform public._grant_xmas_welcome_gift(new.id, st.xmas_gift_coins);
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

-- ───────── 선택: 이미 가입한 신규 사용자의 아직 안 받은 선물 문구도 바꾸기 ─────────
-- 크리스마스 기간(12/10 0시 KST) 이후 가입했고 아직 [받기]를 누르지 않은 사람만. 코인 양은 그대로.
-- 필요하면 주석을 풀고 실행한다.
--
-- update public.reward_notices n
--    set title = '🎄 하루살이에 온 걸 환영해요!',
--        body  = E'크리스마스 선물로 코인을 준비했어요.\n크리스마스 한정 아이템을 들이는 데 보태 쓰세요!\n(1월 10일까지만 팔아요)'
--   from auth.users u
--  where n.user_id = u.id
--    and n.kind = 'xmas_gift_2026'
--    and n.claimed_at is null
--    and u.created_at >= timestamptz '2026-12-09 15:00:00+00';
