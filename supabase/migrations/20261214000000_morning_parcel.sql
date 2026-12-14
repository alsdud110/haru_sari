-- 아침 택배 (하루 한 번, 문 앞에 상자 하나)
--
-- 규칙
--  - 하루 한 상자. 며칠 안 와도 쌓이지 않는다 (놓친 날을 세지 않는다: "끊겨도 잃지 않는다").
--  - 가입한 날(한국 날짜)에는 오지 않는다. 첫 상자는 다음 날부터.
--  - 첫 상자는 아직 없는 아이템이 꼭 들어 있다. 그다음부터는 아이템 30% / 코인 70% (reward_settings).
--  - 아이템: parcel_items 중 내 레벨에서 살 수 있고 아직 없는 것. 고를 것이 없으면 코인으로 대신.
--  - 아이템은 purchases 에 price 0 으로 넣는다 (앱의 보유 판정을 그대로 쓴다).
--  - 앱은 기기 날짜로 새벽 5시가 지나야 상자를 보여 준다. 서버는 날짜만 확인한다.
--
-- 앱에서 쓰는 것: open_parcel(p_day)   (lib/data/supabase_remote.dart)
-- 다시 실행해도 된다.

-- ───────── 설정 (SQL 편집기에서 바로 바꿀 수 있다) ─────────

alter table public.reward_settings
  add column if not exists parcel_item_pct       int not null default 30 check (parcel_item_pct between 0 and 100),
  add column if not exists parcel_coin_min       int not null default 10 check (parcel_coin_min >= 0),
  add column if not exists parcel_coin_max       int not null default 25 check (parcel_coin_max >= 0),
  add column if not exists parcel_fallback_coins int not null default 30 check (parcel_fallback_coins >= 0);

insert into public.reward_settings (id) values (1) on conflict do nothing;

-- ───────── 받은 기록 ─────────

create table if not exists public.parcels (
  user_id   uuid not null references auth.users (id) on delete cascade,
  day       date not null,
  kind      text not null check (kind in ('coins', 'item')),
  item_id   text,
  coins     int  not null default 0 check (coins >= 0),
  opened_at timestamptz not null default now(),
  primary key (user_id, day),
  check ((kind = 'item') = (item_id is not null))
);

alter table public.parcels enable row level security;

-- 읽기만. 만들기는 open_parcel 로만.
drop policy if exists "read own parcels" on public.parcels;
create policy "read own parcels" on public.parcels
  for select to authenticated using (user_id = (select auth.uid()));

-- ───────── 상자에 들어갈 수 있는 아이템 ─────────
-- 서버에 상점 카탈로그가 없어서(buy_item 은 앱 값을 받는다) 택배용 목록만 따로 둔다.
-- 앱 lib/data/catalog.dart 의 가격 1~60, 크리스마스 한정 제외 아이템 (test/parcel_test.dart 가 맞는지 확인한다).
-- 빼려면: update public.parcel_items set enabled = false where item_id = '...';

create table if not exists public.parcel_items (
  item_id   text primary key,
  min_level int not null default 1 check (min_level >= 1),
  weight    int not null default 1 check (weight > 0),
  enabled   boolean not null default true
);

alter table public.parcel_items enable row level security; -- 정책 없음: 앱에서는 못 읽고 open_parcel 만 읽는다

insert into public.parcel_items (item_id, min_level) values
  ('rug_round', 1),
  ('plant_small', 1),
  ('desk_wood', 1),
  ('chair_wood', 2),
  ('window_curtain', 1),
  ('bed_single', 1),
  ('frame_sun', 1),
  ('shelf_book', 1),
  ('rug_stripe', 3),
  ('wall_sage', 1),
  ('desk_white', 6),
  ('wall_sky', 6),
  ('desk_dark', 9),
  ('chair_stool', 1),
  ('chair_white', 4),
  ('chair_bean', 10),
  ('sofa_single', 1),
  ('table_side', 1),
  ('table_coffee', 4),
  ('nightstand', 2),
  ('shelf_cube', 3),
  ('plant_cactus', 2),
  ('plant_flower', 5),
  ('plant_tree', 10),
  ('lamp_mood', 1),
  ('lamp_floor', 7),
  ('decor_books', 1),
  ('decor_bear', 3),
  ('decor_fishbowl', 4),
  ('decor_mirror', 6),
  ('rug_sage', 1),
  ('rug_checker', 4),
  ('rug_runner', 3),
  ('rug_pink', 6),
  ('rug_navy', 8),
  ('rug_picnic', 9),
  ('frame_sea', 2),
  ('clock_round', 5),
  ('frame_flower', 3),
  ('mirror_round', 9),
  ('poster_night', 8),
  ('window_round', 4),
  ('window_blind', 6),
  ('window_night', 10),
  ('shelf_plant', 4),
  ('wall_pink', 1),
  ('wall_butter', 2),
  ('wall_grey', 3),
  ('wall_lavender', 7),
  ('floor_light', 1),
  ('floor_carpet_grey', 3),
  ('floor_walnut', 2),
  ('floor_checker', 7),
  ('floor_tile_sky', 8),
  ('floor_carpet_pink', 6),
  ('floor_tile_sage', 9),
  ('desk_dot', 2),
  ('desk_check', 4),
  ('desk_stripe', 7),
  ('chair_dot', 3),
  ('chair_check', 7),
  ('chair_stripe', 8),
  ('sofa_single_check', 2),
  ('table_dot', 2),
  ('table_stripe', 5),
  ('box_check', 1),
  ('cabinet_dot', 4),
  ('shelf_dot', 2),
  ('shelf_check', 6),
  ('shelf_stripe', 8),
  ('lamp_check', 2),
  ('lamp_stripe', 5),
  ('lamp_dot', 8),
  ('plant_dot', 3),
  ('plant_stripe', 6),
  ('plant_check', 8),
  ('frame_dot', 3),
  ('frame_check', 6),
  ('tapestry_stripe', 10),
  ('rug_dot', 2),
  ('rug_diamond', 5),
  ('rug_gingham', 8),
  ('window_dot', 2),
  ('window_check', 5),
  ('window_stripe', 8),
  ('wall_dot', 3),
  ('wall_check', 4),
  ('wall_stripe_wide', 5),
  ('floor_dot', 2),
  ('floor_stripe', 4),
  ('floor_check', 9),
  ('desk_heart', 3),
  ('desk_floral', 8),
  ('desk_hstripe', 5),
  ('chair_heart', 5),
  ('chair_floral', 9),
  ('chair_hstripe', 6),
  ('table_heart', 3),
  ('table_hstripe', 6),
  ('box_heart', 2),
  ('cabinet_floral', 5),
  ('shelf_heart', 5),
  ('shelf_floral', 7),
  ('shelf_hstripe', 10),
  ('lamp_heart', 3),
  ('lamp_hstripe', 6),
  ('lamp_floral', 10),
  ('plant_heart', 4),
  ('plant_floral', 7),
  ('plant_hstripe', 9),
  ('frame_heart', 4),
  ('frame_floral', 7),
  ('frame_hstripe', 8),
  ('rug_heart', 5),
  ('rug_floral', 6),
  ('rug_hstripe', 7),
  ('window_heart', 3),
  ('window_floral', 7),
  ('window_hstripe', 9),
  ('wall_heart', 4),
  ('wall_hstripe', 6),
  ('floor_hstripe', 4),
  ('floor_heart', 5),
  ('floor_floral', 7),
  ('outfit_knit', 1),
  ('outfit_blouse', 1),
  ('outfit_sweatshirt', 2),
  ('outfit_check_shirt', 2),
  ('outfit_stripe', 3),
  ('outfit_cardigan', 3),
  ('outfit_denim_jacket', 4),
  ('outfit_sailor', 5),
  ('outfit_vest', 5),
  ('outfit_turtleneck', 6),
  ('outfit_floral_blouse', 7),
  ('outfit_hoodie', 7),
  ('outfit_varsity', 8),
  ('outfit_jeans', 1),
  ('outfit_denim_shorts', 2),
  ('outfit_cargo', 3),
  ('outfit_tennis_skirt', 3),
  ('outfit_check_pants', 4),
  ('outfit_floral_long', 6),
  ('outfit_leather_mini', 7),
  ('outfit_dress_floral', 3),
  ('outfit_overall', 5),
  ('outfit_dress_sailor', 5),
  ('outfit_raincoat', 6),
  ('outfit_pajama', 9),
  ('acc_pin_heart', 1),
  ('acc_starpin', 1),
  ('acc_pin_flower', 2),
  ('acc_ribbon', 2),
  ('acc_pin_pearl', 4),
  ('acc_band_ribbon', 2),
  ('acc_band_pearl', 4),
  ('acc_band_cat', 5),
  ('acc_band_bunny', 6),
  ('acc_band_flower', 8),
  ('acc_headphone', 9),
  ('acc_cap', 3),
  ('acc_beanie', 4),
  ('acc_beret', 5),
  ('acc_bucket', 6),
  ('acc_straw', 7),
  ('acc_glasses_pink', 3),
  ('acc_glasses_horn', 4),
  ('acc_glasses', 5),
  ('acc_glasses_gold', 6),
  ('acc_glasses_rimless', 7),
  ('acc_sunglasses_round', 5),
  ('acc_sunglasses_star', 8),
  ('acc_sunglasses', 9),
  ('acc_sunglasses_heart', 10),
  ('acc_ear_pearl', 2),
  ('acc_ear_hoop', 3),
  ('acc_ear_cherry', 4),
  ('acc_ear_ribbon', 5),
  ('acc_ear_heart', 6),
  ('acc_ear_star', 7),
  ('acc_ear_drop', 8)
on conflict (item_id) do update set min_level = excluded.min_level;

-- ───────── 상자 열기 ─────────
-- status: 'opened' 이번에 열었다 / 'again' 그날 상자는 이미 열었다(그때 내용을 다시 돌려준다) / 'too_early' 가입한 날이라 아직 없다.
-- 어느 쪽이든 지금 지갑을 돌려준다 (앱은 그 값으로 맞춘다).

create or replace function public.open_parcel(p_day date)
returns table (status text, kind text, item_id text, gained_coins int, level int, xp int, total_xp int, coins int)
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  today date := (now() at time zone 'utc')::date;
  w public.wallets;
  p public.parcels;
  st public.reward_settings;
  joined date;
  is_first boolean;
  want_item boolean;
  pick text;
  add_coins int;
begin
  if uid is null then raise exception 'not signed in'; end if;
  if p_day is null or p_day < today - 1 or p_day > today + 1 then raise exception 'bad day'; end if;

  -- 한 사람의 요청을 줄 세운다 (두 번 눌러도 상자는 하나)
  insert into public.wallets (user_id) values (uid) on conflict (user_id) do nothing;
  select * into w from public.wallets x where x.user_id = uid for update;

  select * into p from public.parcels x where x.user_id = uid and x.day = p_day;
  if found then
    return query select 'again'::text, p.kind, p.item_id, p.coins, w.level, w.xp, w.total_xp, w.coins;
    return;
  end if;

  -- 지난 날짜로 거슬러 받지 않는다
  if exists (select 1 from public.parcels x where x.user_id = uid and x.day > p_day) then
    raise exception 'stale day';
  end if;

  select (u.created_at at time zone 'Asia/Seoul')::date into joined from auth.users u where u.id = uid;
  if joined is not null and p_day <= joined then
    return query select 'too_early'::text, null::text, null::text, 0, w.level, w.xp, w.total_xp, w.coins;
    return;
  end if;

  select * into st from public.reward_settings s where s.id = 1;
  is_first := not exists (select 1 from public.parcels x where x.user_id = uid);
  want_item := is_first or random() * 100 < coalesce(st.parcel_item_pct, 30);

  if want_item then
    -- 가중치 뽑기 (-ln(u)/weight 가 가장 작은 것)
    select i.item_id into pick
      from public.parcel_items i
     where i.enabled
       and i.min_level <= w.level
       and not exists (select 1 from public.purchases b where b.user_id = uid and b.item_id = i.item_id)
     order by -ln(1 - random()) / i.weight
     limit 1;
  end if;

  if pick is not null then
    insert into public.purchases (user_id, item_id, price) values (uid, pick, 0);
    insert into public.parcels (user_id, day, kind, item_id, coins) values (uid, p_day, 'item', pick, 0);
    return query select 'opened'::text, 'item'::text, pick, 0, w.level, w.xp, w.total_xp, w.coins;
    return;
  end if;

  if want_item then
    add_coins := coalesce(st.parcel_fallback_coins, 30); -- 아이템을 주려 했는데 고를 것이 없다
  else
    add_coins := coalesce(st.parcel_coin_min, 10)
      + floor(random() * (greatest(coalesce(st.parcel_coin_max, 25) - coalesce(st.parcel_coin_min, 10), 0) + 1))::int;
  end if;

  update public.wallets x set coins = x.coins + add_coins, updated_at = now() where x.user_id = uid returning * into w;
  insert into public.parcels (user_id, day, kind, item_id, coins) values (uid, p_day, 'coins', null, add_coins);
  return query select 'opened'::text, 'coins'::text, null::text, add_coins, w.level, w.xp, w.total_xp, w.coins;
end $$;

revoke all on function public.open_parcel(date) from public, anon;
grant execute on function public.open_parcel(date) to authenticated;

-- ───────── 확인용 (SQL 편집기) ─────────
-- 날짜별 택배 연 사람 수:
--   select day, count(*) as opened, count(*) filter (where kind = 'item') as items from public.parcels group by day order by day desc;
