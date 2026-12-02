-- 크리스마스 한정 판매와 출석 보상 (앱: lib/data/season.dart, lib/data/catalog.dart 의 xmasItems)
-- 여러 번 실행해도 안전하게 썼다. 1.1.6 이 출시되기 전에 실행해도 된다 (예전 앱은 크리스마스 아이템을 모른다).
--
-- 판매: 2026-12-10 00:00 ~ 2027-01-10 23:59 (한국 시간).
--   오프라인에서 마감 직전에 산 기록이 늦게 올라올 수 있어 서버는 하루 더(1/11 23:59 까지) 받는다.
--   기기 시계를 돌려 기간 밖에 산 것은 거절한다 → 앱은 그 구매를 되돌린다 (sync.dart 'buy').
-- 출석: 기간 중 하루 한 번 20코인. 날짜(앱의 오늘)는 서버 날짜와 하루까지만 다를 수 있다 (광고 보상과 같은 규칙).

-- ───────── 크리스마스 아이템 목록 ─────────
create or replace function public.is_xmas_item(p_item_id text)
returns boolean language sql immutable set search_path = '' as $$
  select split_part(p_item_id, '~', 1) in (
    'decor_xmas_tree', 'decor_gifts', 'decor_snowman', 'fireplace',
    'bed_xmas', 'sofa_xmas', 'table_xmas', 'lamp_candle',
    'plant_poinsettia', 'rug_snow', 'wreath_xmas', 'garland_xmas',
    'stocking_xmas', 'window_snow', 'wall_xmas', 'wall_snow',
    'floor_xmas', 'decor_reindeer', 'decor_sleigh', 'frame_rudolph',
    'rug_rudolph', 'outfit_santa', 'outfit_xmas_dress', 'outfit_xmas_knit',
    'acc_santa_hat', 'acc_band_antler', 'acc_pin_holly', 'acc_ear_bell',
    'outfit_rudolph_hoodie', 'outfit_xmas_cardigan', 'outfit_snow_puffer', 'outfit_tartan_skirt',
    'outfit_tartan_pants', 'outfit_candy_pajama', 'outfit_snowman', 'outfit_elf',
    'acc_elf_hat', 'acc_earmuff', 'outfit_reindeer', 'acc_band_rudolph',
    'acc_rudolph_beanie', 'acc_ear_rudolph'
  );
$$;

-- ───────── 아이템 사기: 크리스마스 아이템은 기간 안에만 ─────────
-- 20261112000000_init.sql 의 buy_item 과 같고, 기간 검사만 더했다.
create or replace function public.buy_item(p_item_id text, p_price int, p_min_level int)
returns table (ok boolean, reason text, level int, xp int, total_xp int, coins int)
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  w public.wallets;
begin
  if uid is null then raise exception 'not signed in'; end if;
  if p_price < 0 then raise exception 'bad price'; end if;

  select * into w from public.wallets where user_id = uid for update;
  if exists (select 1 from public.purchases where user_id = uid and item_id = p_item_id) then
    return query select false, 'already_owned', w.level, w.xp, w.total_xp, w.coins; return;
  end if;
  if public.is_xmas_item(p_item_id)
     and (now() < timestamptz '2026-12-10 00:00+09' or now() >= timestamptz '2027-01-12 00:00+09') then
    return query select false, 'not_for_sale', w.level, w.xp, w.total_xp, w.coins; return;
  end if;
  if w.level < p_min_level then
    return query select false, 'level_too_low', w.level, w.xp, w.total_xp, w.coins; return;
  end if;
  if w.coins < p_price then
    return query select false, 'not_enough_coins', w.level, w.xp, w.total_xp, w.coins; return;
  end if;

  insert into public.purchases (user_id, item_id, price) values (uid, p_item_id, p_price);
  update public.wallets set coins = wallets.coins - p_price, updated_at = now()
   where user_id = uid returning * into w;
  return query select true, null::text, w.level, w.xp, w.total_xp, w.coins;
end $$;

revoke all on function public.buy_item(text, int, int) from public, anon;
grant execute on function public.buy_item(text, int, int) to authenticated;

-- ───────── 크리스마스 출석 보상 ─────────
create table if not exists public.xmas_bonus (
  user_id    uuid not null references auth.users (id) on delete cascade,
  day        date not null,
  created_at timestamptz not null default now(),
  primary key (user_id, day)
);

alter table public.xmas_bonus enable row level security;

-- 읽기만. 쓰기는 아래 security definer 함수로만.
drop policy if exists "read own xmas bonus" on public.xmas_bonus;
create policy "read own xmas bonus" on public.xmas_bonus
  for select to authenticated using (user_id = (select auth.uid()));

-- 반환: 지갑. 이미 받은 날이면 코인 없이 지갑만.
create or replace function public.claim_xmas_bonus(p_day date)
returns table (level int, xp int, total_xp int, coins int)
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  today date := (now() at time zone 'utc')::date;
  w public.wallets;
begin
  if uid is null then raise exception 'not signed in'; end if;
  if p_day > today + 1 or p_day < today - 1 then raise exception 'day out of range'; end if;
  if p_day < date '2026-12-10' or p_day > date '2027-01-10' then raise exception 'not in season'; end if;

  select * into w from public.wallets where user_id = uid for update;
  if not found then
    insert into public.wallets (user_id) values (uid) returning * into w;
  end if;

  insert into public.xmas_bonus (user_id, day) values (uid, p_day) on conflict do nothing;
  if found then
    update public.wallets set coins = wallets.coins + 20, updated_at = now()
     where user_id = uid returning * into w;
  end if;
  return query select w.level, w.xp, w.total_xp, w.coins;
end $$;

revoke all on function public.claim_xmas_bonus(date) from public, anon;
grant execute on function public.claim_xmas_bonus(date) to authenticated;
