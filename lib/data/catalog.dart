import 'models.dart';

/// 방의 자리. 자리마다 가구를 하나씩 놓는다.
enum RoomSlot {
  wallpaper('벽지'),
  window('창문'),
  wallDecor('벽 장식'),
  rug('러그'),
  bed('침대'),
  desk('책상'),
  chair('의자'),
  lamp('조명'),
  shelf('선반'),
  plant('식물'),
  sofa('소파'),
  table('테이블'),
  storage('수납'),
  decor('소품'),
  floor('바닥');

  const RoomSlot(this.label);
  final String label;
}

/// 상점 아이템 종류.
enum ItemKind { furniture, outfit, accessory }

/// 상점·보관함에서 쓰는 분류.
enum ShopCategory {
  // 한정 아이템 모음 (가구·미니미 상점 모두 맨 앞 탭). 아이템의 분류로는 쓰지 않는다
  xmas('크리스마스'),
  // 가구 분류는 RoomSlot과 이름이 같아야 한다 (ShopItem.category가 이름으로 찾는다)
  bed('침대'),
  desk('책상'),
  chair('의자'),
  sofa('소파'),
  table('테이블'),
  storage('수납'),
  shelf('선반'),
  lamp('조명'),
  plant('식물'),
  wallDecor('벽 장식'),
  decor('소품'),
  rug('러그'),
  window('창문'),
  wallpaper('벽지'),
  floor('바닥'),
  // 미니미 상점 분류 (ShopItem.group)
  top('상의'),
  bottom('하의'),
  set('원피스·세트'),
  pin('머리핀'),
  headband('머리띠'),
  hat('모자'),
  glasses('안경'),
  sunglasses('선글라스'),
  earring('귀고리'),
  all('전체');

  /// 미니미 상점(옷·액세서리) 분류인지
  bool get isMinimi => index >= ShopCategory.top.index && this != ShopCategory.all;

  const ShopCategory(this.label);
  final String label;
}

/// 바닥에 놓는 가구의 색. 순서는 PixelPalette.ramps 앞 다섯 개와 같다 (registry.dart 가 그 색으로 바꿔 칠한다).
enum ItemColor {
  coral('코랄'),
  sage('세이지'),
  butter('버터'),
  sky('하늘'),
  lavender('라벤더');

  const ItemColor(this.label);
  final String label;
}

/// 색을 고른 가구의 id는 '원래id~색이름'이다.
String baseIdOf(String id) => placedIdOf(id).split('~').first;

/// 방에 같은 가구를 여러 개 놓을 때 두 번째부터 배치 키에 붙는 꼬리 ('chair_wood@2', 'bed~sage@3').
/// 보유·그림·이름은 꼬리를 뗀 id로 찾는다. 구매는 한 번이고, 놓는 개수만 늘어난다.
const copySep = '@';

/// 배치 키 → 가구 id (꼬리 '@n'을 뗀다)
String placedIdOf(String key) => key.split(copySep).first;

/// 상점 아이템 하나 (가구·의상·액세서리).
/// [variant]는 그림 그릴 때 쓰는 모양 번호다.
/// 나중에 그림 에셋이 생기면 [assetPath]를 채우면 된다.
class ShopItem {
  const ShopItem({
    required this.id,
    required this.name,
    required this.price,
    required this.level,
    required this.variant,
    this.kind = ItemKind.furniture,
    this.slot,
    this.assetPath,
    this.color,
    this.accent,
    this.group,
  });
  final String id;
  final String name;
  final ItemKind kind;

  /// 가구일 때만
  final RoomSlot? slot;
  final int price;
  final int level;
  final int variant;
  final String? assetPath;

  /// 고른 색. null이면 원래 색
  final ItemColor? color;

  /// 원래 색이 어느 색인지 정해 둔 가구 (무늬 가구·벽 장식·벽지·바닥). 색을 고르면 이 색이 고른 색으로 바뀐다.
  /// null이면 그림에서 가장 많이 쓰인 색을 찾아 바꾼다 (registry.dart 의 recolorRamp).
  final ItemColor? accent;

  /// 옷·액세서리의 미니미 상점 분류 (상의·하의·머리핀…). 가구는 null
  final ShopCategory? group;

  /// 하의는 상의와 따로 입고, 원피스·세트는 위아래를 함께 입는다
  bool get isBottom => group == ShopCategory.bottom;
  bool get isSet => group == ShopCategory.set;

  /// 고를 수 있는 색마다의 id (원래 색 포함). [accent]가 없으면 원래 id뿐이다.
  List<String> get colorIds => [
    baseIdOf(id),
    if (accent != null)
      for (final c in ItemColor.values)
        if (c != accent) '${baseIdOf(id)}~${c.name}',
  ];

  /// 같은 가구의 다른 색 (null이면 원래 색). 색마다 따로 사고 따로 가진다.
  ShopItem withColor(ItemColor? c) {
    final b = color == null ? this : itemById(baseIdOf(id))!;
    if (c == null) return b;
    return ShopItem(
      id: '${b.id}~${c.name}',
      name: '${b.name} (${c.label})',
      price: b.price,
      level: b.level,
      variant: b.variant,
      kind: b.kind,
      slot: b.slot,
      assetPath: b.assetPath,
      color: c,
      accent: b.accent,
    );
  }

  bool get isFurniture => kind == ItemKind.furniture;

  /// 귀고리는 다른 액세서리(안경·모자 등)와 함께 찰 수 있다
  bool get isEarring => id.startsWith('acc_ear_');

  ShopCategory get category => group ?? ShopCategory.values.byName(slot!.name);

  /// 카드에 쓰는 짧은 분류 이름
  String get typeLabel => group?.label ?? slot!.label;
}

const _f = ItemKind.furniture;
const _coral = ItemColor.coral, _sage = ItemColor.sage, _butter = ItemColor.butter, _sky = ItemColor.sky;
const _lavender = ItemColor.lavender;

/// 미니미 상점 옷·액세서리. [variant]는 그림 에셋이 없을 때 쓰는 기존 그림 번호 (없으면 기본 차림)
ShopItem _wear(String id, String name, ShopCategory group, int price, int level, [int variant = 0]) =>
    ShopItem(id: id, name: name, kind: ItemKind.outfit, group: group, price: price, level: level, variant: variant);
ShopItem _acc(String id, String name, ShopCategory group, int price, int level, [int variant = 0]) =>
    ShopItem(id: id, name: name, kind: ItemKind.accessory, group: group, price: price, level: level, variant: variant);

/// 무늬 가구 한 줄 (땡땡이·체크·줄무늬). [accent]가 원래 색이고, 다른 색으로도 살 수 있다.
ShopItem _pat(String id, String name, RoomSlot slot, int price, int level, ItemColor accent) =>
    ShopItem(id: id, name: name, kind: _f, slot: slot, price: price, level: level, variant: 0, accent: accent);

final shopCatalog = <ShopItem>[
  // 가구
  ShopItem(id: 'rug_round', name: '동그란 러그', kind: _f, slot: RoomSlot.rug, price: 20, level: 1, variant: 0),
  ShopItem(
    id: 'plant_small',
    name: '작은 화분',
    kind: _f,
    slot: RoomSlot.plant,
    price: 15,
    level: 1,
    variant: 0,
    assetPath: 'assets/pixel/furniture/decorations/plant_small_r0.png',
  ),
  ShopItem(id: 'desk_wood', name: '원목 책상', kind: _f, slot: RoomSlot.desk, price: 40, level: 1, variant: 0),
  ShopItem(id: 'chair_wood', name: '원목 의자', kind: _f, slot: RoomSlot.chair, price: 25, level: 2, variant: 0),
  ShopItem(id: 'window_curtain', name: '커튼 달린 창', kind: _f, slot: RoomSlot.window, price: 35, level: 1, variant: 0),
  ShopItem(id: 'bed_single', name: '포근한 침대', kind: _f, slot: RoomSlot.bed, price: 60, level: 1, variant: 0),
  ShopItem(id: 'bed_double', name: '체크 더블 침대', kind: _f, slot: RoomSlot.bed, price: 100, level: 9, variant: 2),
  ShopItem(id: 'frame_sun', name: '노을 액자', kind: _f, slot: RoomSlot.wallDecor, price: 20, level: 1, variant: 0),
  ShopItem(id: 'shelf_book', name: '책 선반', kind: _f, slot: RoomSlot.shelf, price: 35, level: 1, variant: 0),
  ShopItem(id: 'rug_stripe', name: '줄무늬 러그', kind: _f, slot: RoomSlot.rug, price: 30, level: 3, variant: 1),
  ShopItem(id: 'wall_sage', name: '세이지 벽지', kind: _f, slot: RoomSlot.wallpaper, price: 50, level: 1, variant: 1),
  ShopItem(id: 'desk_white', name: '화이트 책상', kind: _f, slot: RoomSlot.desk, price: 55, level: 6, variant: 1),
  ShopItem(id: 'bed_quilt', name: '퀼트 침대', kind: _f, slot: RoomSlot.bed, price: 80, level: 5, variant: 1),
  ShopItem(id: 'wall_sky', name: '하늘 벽지', kind: _f, slot: RoomSlot.wallpaper, price: 60, level: 6, variant: 2),
  // 가구·소품·벽·바닥 2차 (그림은 모두 코드로 그린 대체 그림)
  ShopItem(id: 'bed_pink', name: '딸기 침대', kind: _f, slot: RoomSlot.bed, price: 85, level: 6, variant: 3),
  ShopItem(id: 'bed_lavender', name: '라벤더 침대', kind: _f, slot: RoomSlot.bed, price: 90, level: 8, variant: 5),
  ShopItem(id: 'bed_navy', name: '밤하늘 더블 침대', kind: _f, slot: RoomSlot.bed, price: 130, level: 10, variant: 4),
  ShopItem(id: 'desk_dark', name: '월넛 책상', kind: _f, slot: RoomSlot.desk, price: 60, level: 9, variant: 2),
  ShopItem(id: 'desk_vanity', name: '화장대', kind: _f, slot: RoomSlot.desk, price: 75, level: 10, variant: 0),
  ShopItem(id: 'chair_stool', name: '스툴', kind: _f, slot: RoomSlot.chair, price: 20, level: 1, variant: 0),
  ShopItem(id: 'chair_white', name: '화이트 의자', kind: _f, slot: RoomSlot.chair, price: 30, level: 4, variant: 1),
  ShopItem(id: 'chair_bean', name: '빈백', kind: _f, slot: RoomSlot.chair, price: 45, level: 10, variant: 0),
  ShopItem(id: 'sofa_single', name: '1인 소파', kind: _f, slot: RoomSlot.sofa, price: 55, level: 1, variant: 0),
  ShopItem(id: 'sofa_cream', name: '크림 소파', kind: _f, slot: RoomSlot.sofa, price: 90, level: 3, variant: 0),
  ShopItem(id: 'sofa_sage', name: '세이지 소파', kind: _f, slot: RoomSlot.sofa, price: 95, level: 5, variant: 0),
  ShopItem(id: 'sofa_pink', name: '핑크 소파', kind: _f, slot: RoomSlot.sofa, price: 100, level: 9, variant: 0),
  ShopItem(id: 'table_side', name: '사이드 테이블', kind: _f, slot: RoomSlot.table, price: 30, level: 1, variant: 0),
  ShopItem(id: 'table_coffee', name: '커피 테이블', kind: _f, slot: RoomSlot.table, price: 45, level: 4, variant: 0),
  ShopItem(id: 'table_dining', name: '식탁', kind: _f, slot: RoomSlot.table, price: 85, level: 8, variant: 0),
  ShopItem(id: 'nightstand', name: '협탁', kind: _f, slot: RoomSlot.storage, price: 35, level: 2, variant: 0),
  ShopItem(id: 'shelf_cube', name: '큐브 수납장', kind: _f, slot: RoomSlot.storage, price: 45, level: 3, variant: 0),
  ShopItem(id: 'drawer_wood', name: '원목 서랍장', kind: _f, slot: RoomSlot.storage, price: 65, level: 5, variant: 0),
  ShopItem(id: 'bookcase_tall', name: '책장', kind: _f, slot: RoomSlot.storage, price: 80, level: 7, variant: 0),
  ShopItem(id: 'wardrobe_white', name: '옷장', kind: _f, slot: RoomSlot.storage, price: 100, level: 8, variant: 0),
  ShopItem(id: 'tv_stand', name: 'TV와 거실장', kind: _f, slot: RoomSlot.storage, price: 110, level: 10, variant: 0),
  ShopItem(id: 'fridge_mint', name: '미니 냉장고', kind: _f, slot: RoomSlot.storage, price: 90, level: 7, variant: 0),
  ShopItem(id: 'plant_cactus', name: '선인장', kind: _f, slot: RoomSlot.plant, price: 20, level: 2, variant: 0),
  ShopItem(id: 'plant_flower', name: '꽃 화분', kind: _f, slot: RoomSlot.plant, price: 25, level: 5, variant: 0),
  ShopItem(id: 'plant_tree', name: '올리브 나무', kind: _f, slot: RoomSlot.plant, price: 55, level: 10, variant: 0),
  ShopItem(id: 'lamp_mood', name: '무드등', kind: _f, slot: RoomSlot.lamp, price: 30, level: 1, variant: 0),
  ShopItem(id: 'lamp_floor', name: '장스탠드', kind: _f, slot: RoomSlot.lamp, price: 50, level: 7, variant: 0),
  ShopItem(id: 'decor_books', name: '책 더미', kind: _f, slot: RoomSlot.decor, price: 15, level: 1, variant: 0),
  ShopItem(id: 'decor_bear', name: '곰 인형', kind: _f, slot: RoomSlot.decor, price: 35, level: 3, variant: 0),
  ShopItem(id: 'decor_fishbowl', name: '어항', kind: _f, slot: RoomSlot.decor, price: 50, level: 4, variant: 0),
  ShopItem(id: 'decor_mirror', name: '전신 거울', kind: _f, slot: RoomSlot.decor, price: 55, level: 6, variant: 0),
  ShopItem(id: 'decor_cattower', name: '캣타워', kind: _f, slot: RoomSlot.decor, price: 90, level: 9, variant: 0),
  ShopItem(id: 'decor_xmas', name: '크리스마스 트리', kind: _f, slot: RoomSlot.decor, price: 80, level: 8, variant: 0),
  ShopItem(id: 'rug_sage', name: '세이지 러그', kind: _f, slot: RoomSlot.rug, price: 25, level: 1, variant: 0),
  ShopItem(id: 'rug_checker', name: '체크 러그', kind: _f, slot: RoomSlot.rug, price: 35, level: 4, variant: 0),
  ShopItem(id: 'rug_runner', name: '복도 러그', kind: _f, slot: RoomSlot.rug, price: 30, level: 3, variant: 0),
  ShopItem(id: 'rug_pink', name: '핑크 러그', kind: _f, slot: RoomSlot.rug, price: 35, level: 6, variant: 0),
  ShopItem(id: 'rug_navy', name: '네이비 러그', kind: _f, slot: RoomSlot.rug, price: 45, level: 8, variant: 0),
  ShopItem(id: 'rug_picnic', name: '피크닉 매트', kind: _f, slot: RoomSlot.rug, price: 50, level: 9, variant: 0),
  ShopItem(id: 'rug_big', name: '큰 원형 러그', kind: _f, slot: RoomSlot.rug, price: 70, level: 10, variant: 0),
  ShopItem(id: 'frame_sea', name: '바다 액자', kind: _f, slot: RoomSlot.wallDecor, price: 25, level: 2, variant: 1),
  ShopItem(id: 'clock_round', name: '벽시계', kind: _f, slot: RoomSlot.wallDecor, price: 30, level: 5, variant: 3),
  ShopItem(id: 'frame_flower', name: '꽃 액자', kind: _f, slot: RoomSlot.wallDecor, price: 25, level: 3, variant: 2),
  ShopItem(id: 'mirror_round', name: '둥근 거울', kind: _f, slot: RoomSlot.wallDecor, price: 40, level: 9, variant: 4),
  ShopItem(id: 'poster_night', name: '밤하늘 포스터', kind: _f, slot: RoomSlot.wallDecor, price: 35, level: 8, variant: 5),
  ShopItem(id: 'window_round', name: '둥근 창', kind: _f, slot: RoomSlot.window, price: 45, level: 4, variant: 1),
  ShopItem(id: 'window_blind', name: '블라인드 창', kind: _f, slot: RoomSlot.window, price: 50, level: 6, variant: 2),
  ShopItem(id: 'window_night', name: '밤 창문', kind: _f, slot: RoomSlot.window, price: 60, level: 10, variant: 3),
  ShopItem(id: 'shelf_plant', name: '화분 선반', kind: _f, slot: RoomSlot.shelf, price: 40, level: 4, variant: 1),
  ShopItem(id: 'wall_pink', name: '핑크 벽지', kind: _f, slot: RoomSlot.wallpaper, price: 50, level: 1, variant: 0),
  ShopItem(id: 'wall_butter', name: '버터 벽지', kind: _f, slot: RoomSlot.wallpaper, price: 50, level: 2, variant: 0),
  ShopItem(id: 'wall_grey', name: '그레이 벽지', kind: _f, slot: RoomSlot.wallpaper, price: 55, level: 3, variant: 0),
  ShopItem(id: 'wall_stripe', name: '줄무늬 벽지', kind: _f, slot: RoomSlot.wallpaper, price: 65, level: 8, variant: 0),
  ShopItem(id: 'wall_lavender', name: '라벤더 벽지', kind: _f, slot: RoomSlot.wallpaper, price: 60, level: 7, variant: 0),
  ShopItem(
    id: 'wall_panel_sage',
    name: '세이지 패널 벽',
    kind: _f,
    slot: RoomSlot.wallpaper,
    price: 75,
    level: 9,
    variant: 0,
  ),
  ShopItem(id: 'wall_panel_wood', name: '원목 패널 벽', kind: _f, slot: RoomSlot.wallpaper, price: 75, level: 10, variant: 0),
  ShopItem(id: 'wall_night', name: '밤하늘 벽지', kind: _f, slot: RoomSlot.wallpaper, price: 80, level: 10, variant: 0),
  ShopItem(id: 'floor_light', name: '밝은 원목 바닥', kind: _f, slot: RoomSlot.floor, price: 40, level: 1, variant: 0),
  ShopItem(id: 'floor_carpet_grey', name: '그레이 카펫', kind: _f, slot: RoomSlot.floor, price: 55, level: 3, variant: 0),
  ShopItem(id: 'floor_walnut', name: '월넛 바닥', kind: _f, slot: RoomSlot.floor, price: 50, level: 2, variant: 0),
  ShopItem(id: 'floor_checker', name: '체크 타일', kind: _f, slot: RoomSlot.floor, price: 60, level: 7, variant: 0),
  ShopItem(id: 'floor_tile_sky', name: '하늘 타일', kind: _f, slot: RoomSlot.floor, price: 60, level: 8, variant: 0),
  ShopItem(id: 'floor_carpet_pink', name: '핑크 카펫', kind: _f, slot: RoomSlot.floor, price: 55, level: 6, variant: 0),
  ShopItem(id: 'floor_tile_sage', name: '민트 타일', kind: _f, slot: RoomSlot.floor, price: 60, level: 9, variant: 0),
  ShopItem(id: 'floor_tile_terra', name: '테라코타 타일', kind: _f, slot: RoomSlot.floor, price: 65, level: 10, variant: 0),
  // 무늬 가구 3차 (땡땡이·체크·줄무늬). 모두 색을 골라 살 수 있다.
  _pat('bed_dot', '별사탕 침대', RoomSlot.bed, 70, 2, _coral),
  _pat('bed_check', '나들이 침대', RoomSlot.bed, 75, 2, _sage),
  _pat('bed_stripe', '마린 침대', RoomSlot.bed, 75, 3, _sky),
  _pat('bed_dot_double', '눈 내리는 더블 침대', RoomSlot.bed, 120, 9, _butter),
  _pat('desk_dot', '비눗방울 책상', RoomSlot.desk, 50, 2, _sky),
  _pat('desk_check', '모눈종이 책상', RoomSlot.desk, 55, 4, _sage),
  _pat('desk_stripe', '색연필 책상', RoomSlot.desk, 55, 7, _butter),
  _pat('chair_dot', '콩알 의자', RoomSlot.chair, 30, 3, _coral),
  _pat('chair_check', '와플 의자', RoomSlot.chair, 35, 7, _sage),
  _pat('chair_stripe', '캔디 의자', RoomSlot.chair, 35, 8, _sky),
  _pat('sofa_single_check', '담요 1인 소파', RoomSlot.sofa, 60, 2, _sage),
  _pat('sofa_dot', '팝콘 소파', RoomSlot.sofa, 95, 4, _coral),
  _pat('sofa_check', '목도리 소파', RoomSlot.sofa, 100, 6, _sky),
  _pat('sofa_stripe', '파라솔 소파', RoomSlot.sofa, 100, 8, _butter),
  _pat('table_dot', '단추 테이블', RoomSlot.table, 35, 2, _sky),
  _pat('table_stripe', '막대사탕 커피 테이블', RoomSlot.table, 50, 5, _butter),
  _pat('table_check', '소풍 식탁', RoomSlot.table, 90, 9, _coral),
  _pat('box_check', '도시락 수납 상자', RoomSlot.storage, 30, 1, _coral),
  _pat('cabinet_dot', '구슬 수납장', RoomSlot.storage, 55, 4, _sky),
  _pat('drawer_sage', '단정한 서랍장', RoomSlot.storage, 70, 6, _sage),
  _pat('wardrobe_stripe', '셔츠 옷장', RoomSlot.storage, 105, 9, _butter),
  _pat('shelf_dot', '무당벌레 바구니 선반', RoomSlot.shelf, 40, 2, _coral),
  _pat('shelf_check', '시장 바구니 선반', RoomSlot.shelf, 45, 6, _sage),
  _pat('shelf_stripe', '얼룩말 바구니 선반', RoomSlot.shelf, 45, 8, _sky),
  _pat('lamp_check', '오두막 무드등', RoomSlot.lamp, 35, 2, _sage),
  _pat('lamp_stripe', '등대 스탠드', RoomSlot.lamp, 45, 5, _sky),
  _pat('lamp_dot', '반딧불 장스탠드', RoomSlot.lamp, 55, 8, _coral),
  _pat('plant_dot', '물방울 화분', RoomSlot.plant, 25, 3, _coral),
  _pat('plant_stripe', '소다 꽃 화분', RoomSlot.plant, 30, 6, _butter),
  _pat('plant_check', '텃밭 화분 나무', RoomSlot.plant, 50, 8, _sky),
  _pat('frame_dot', '비 오는 날 액자', RoomSlot.wallDecor, 25, 3, _coral),
  _pat('frame_check', '체스판 액자', RoomSlot.wallDecor, 30, 6, _sage),
  _pat('tapestry_stripe', '바람결 패브릭 포스터', RoomSlot.wallDecor, 40, 10, _sky),
  _pat('rug_dot', '조약돌 러그', RoomSlot.rug, 30, 2, _sage),
  _pat('rug_diamond', '보석 러그', RoomSlot.rug, 35, 5, _butter),
  _pat('rug_gingham', '식탁보 러그', RoomSlot.rug, 45, 8, _sky),
  _pat('rug_dot_round', '쿠키 원형 러그', RoomSlot.rug, 65, 10, _coral),
  _pat('window_dot', '소나기 커튼 창', RoomSlot.window, 40, 2, _coral),
  _pat('window_check', '시골집 커튼 창', RoomSlot.window, 45, 5, _sage),
  _pat('window_stripe', '극장 커튼 창', RoomSlot.window, 50, 8, _butter),
  _pat('wall_dot', '은하수 벽지', RoomSlot.wallpaper, 55, 3, _coral),
  _pat('wall_check', '카페 벽지', RoomSlot.wallpaper, 60, 4, _sage),
  _pat('wall_stripe_wide', '서커스 벽지', RoomSlot.wallpaper, 60, 5, _sky),
  _pat('wall_diamond', '카니발 벽지', RoomSlot.wallpaper, 70, 9, _butter),
  _pat('floor_dot', '징검다리 장판', RoomSlot.floor, 50, 2, _coral),
  _pat('floor_stripe', '기찻길 장판', RoomSlot.floor, 55, 4, _sage),
  _pat('floor_check', '바둑판 장판', RoomSlot.floor, 60, 9, _sky),
  // 무늬 가구 4차 (하트·꽃무늬·가로 줄무늬). 꽃무늬 id는 '_floral' (꽃 액자·꽃 화분과 겹치지 않게).
  _pat('bed_heart', '두근두근 침대', RoomSlot.bed, 80, 4, _coral),
  _pat('bed_floral', '꽃밭 침대', RoomSlot.bed, 85, 7, _lavender),
  _pat('bed_hstripe', '수평선 침대', RoomSlot.bed, 80, 6, _sky),
  _pat('desk_heart', '러브레터 책상', RoomSlot.desk, 55, 3, _coral),
  _pat('desk_floral', '꽃편지 책상', RoomSlot.desk, 60, 8, _lavender),
  _pat('desk_hstripe', '공책 책상', RoomSlot.desk, 55, 5, _sky),
  _pat('chair_heart', '설렘 의자', RoomSlot.chair, 35, 5, _coral),
  _pat('chair_floral', '들꽃 의자', RoomSlot.chair, 40, 9, _lavender),
  _pat('chair_hstripe', '꿀벌 의자', RoomSlot.chair, 35, 6, _sky),
  _pat('sofa_heart', '고백 소파', RoomSlot.sofa, 100, 5, _coral),
  _pat('sofa_floral', '봄나들이 소파', RoomSlot.sofa, 105, 10, _lavender),
  _pat('sofa_hstripe', '티라미수 소파', RoomSlot.sofa, 100, 7, _sky),
  _pat('table_heart', '발렌타인 테이블', RoomSlot.table, 40, 3, _coral),
  _pat('table_hstripe', '크레이프 커피 테이블', RoomSlot.table, 50, 6, _sky),
  _pat('table_floral', '꽃놀이 식탁', RoomSlot.table, 95, 10, _lavender),
  _pat('box_heart', '마음 수납 상자', RoomSlot.storage, 35, 2, _coral),
  _pat('cabinet_floral', '정원 수납장', RoomSlot.storage, 60, 5, _lavender),
  _pat('wardrobe_hstripe', '스웨터 옷장', RoomSlot.storage, 105, 10, _sky),
  _pat('shelf_heart', '콩닥콩닥 바구니 선반', RoomSlot.shelf, 45, 5, _coral),
  _pat('shelf_floral', '꽃바구니 선반', RoomSlot.shelf, 45, 7, _lavender),
  _pat('shelf_hstripe', '층층 바구니 선반', RoomSlot.shelf, 45, 10, _sky),
  _pat('lamp_heart', '하트뿅 무드등', RoomSlot.lamp, 35, 3, _coral),
  _pat('lamp_hstripe', '무지개떡 스탠드', RoomSlot.lamp, 45, 6, _sky),
  _pat('lamp_floral', '꽃등 장스탠드', RoomSlot.lamp, 60, 10, _lavender),
  _pat('plant_heart', '사랑초 화분', RoomSlot.plant, 25, 4, _coral),
  _pat('plant_floral', '봄소식 꽃 화분', RoomSlot.plant, 35, 7, _lavender),
  _pat('plant_hstripe', '테라스 화분 나무', RoomSlot.plant, 50, 9, _sky),
  _pat('frame_heart', '첫사랑 액자', RoomSlot.wallDecor, 30, 4, _coral),
  _pat('frame_floral', '꽃다발 액자', RoomSlot.wallDecor, 30, 7, _lavender),
  _pat('frame_hstripe', '지평선 액자', RoomSlot.wallDecor, 30, 8, _sky),
  _pat('rug_heart', '달콤한 러그', RoomSlot.rug, 35, 5, _coral),
  _pat('rug_floral', '화단 원형 러그', RoomSlot.rug, 40, 6, _lavender),
  _pat('rug_hstripe', '물결 러그', RoomSlot.rug, 40, 7, _sky),
  _pat('window_heart', '첫 데이트 커튼 창', RoomSlot.window, 45, 3, _coral),
  _pat('window_floral', '봄바람 커튼 창', RoomSlot.window, 50, 7, _lavender),
  _pat('window_hstripe', '바닷가 커튼 창', RoomSlot.window, 50, 9, _sage),
  _pat('wall_heart', '사랑방 벽지', RoomSlot.wallpaper, 60, 4, _coral),
  _pat('wall_hstripe', '잔물결 벽지', RoomSlot.wallpaper, 60, 6, _sky),
  _pat('wall_floral', '꽃길 벽지', RoomSlot.wallpaper, 65, 8, _lavender),
  _pat('floor_hstripe', '횡단보도 장판', RoomSlot.floor, 55, 4, _sky),
  _pat('floor_heart', '설레는 걸음 장판', RoomSlot.floor, 55, 5, _coral),
  _pat('floor_floral', '꽃잎 장판', RoomSlot.floor, 60, 7, _lavender),
  // 미니미 상점: 의상 (상의·하의·원피스·세트)
  _wear('outfit_knit', '크림 니트', ShopCategory.top, 30, 1, 1),
  _wear('outfit_blouse', '하얀 블라우스', ShopCategory.top, 25, 1),
  _wear('outfit_sweatshirt', '하트 맨투맨', ShopCategory.top, 35, 2),
  _wear('outfit_check_shirt', '빨간 체크 셔츠', ShopCategory.top, 35, 2),
  _wear('outfit_stripe', '줄무늬 셔츠', ShopCategory.top, 40, 3, 2),
  _wear('outfit_cardigan', '버터 가디건', ShopCategory.top, 40, 3),
  _wear('outfit_denim_jacket', '데님 재킷', ShopCategory.top, 45, 4),
  _wear('outfit_sailor', '세일러 블라우스', ShopCategory.top, 45, 5),
  _wear('outfit_vest', '니트 조끼', ShopCategory.top, 45, 5),
  _wear('outfit_turtleneck', '브라운 터틀넥', ShopCategory.top, 50, 6),
  _wear('outfit_floral_blouse', '꽃무늬 블라우스', ShopCategory.top, 55, 7),
  _wear('outfit_hoodie', '포근한 후드티', ShopCategory.top, 55, 7, 4),
  _wear('outfit_varsity', '야구 점퍼', ShopCategory.top, 60, 8),
  _wear('outfit_puffer', '버터 패딩', ShopCategory.top, 70, 10),
  _wear('outfit_jeans', '진청 청바지', ShopCategory.bottom, 25, 1),
  _wear('outfit_denim_shorts', '데님 반바지', ShopCategory.bottom, 30, 2),
  _wear('outfit_cargo', '카고 바지', ShopCategory.bottom, 35, 3),
  _wear('outfit_tennis_skirt', '테니스 스커트', ShopCategory.bottom, 35, 3),
  _wear('outfit_check_pants', '체크 바지', ShopCategory.bottom, 40, 4),
  _wear('outfit_floral_long', '꽃무늬 롱스커트', ShopCategory.bottom, 50, 6),
  _wear('outfit_leather_mini', '가죽 미니스커트', ShopCategory.bottom, 50, 7),
  _wear('outfit_dress_floral', '꽃무늬 원피스', ShopCategory.set, 50, 3),
  _wear('outfit_overall', '멜빵 바지', ShopCategory.set, 50, 5, 3),
  _wear('outfit_dress_sailor', '세일러 원피스', ShopCategory.set, 55, 5),
  _wear('outfit_raincoat', '노랑 우비', ShopCategory.set, 60, 6),
  _wear('outfit_pajama', '별무늬 잠옷', ShopCategory.set, 60, 9, 5),
  _wear('outfit_hanbok', '노랑 저고리 한복', ShopCategory.set, 80, 8),
  _wear('outfit_suit', '차콜 정장', ShopCategory.set, 80, 9),
  // 미니미 상점: 액세서리
  _acc('acc_pin_heart', '하트 머리핀', ShopCategory.pin, 15, 1),
  _acc('acc_starpin', '별 머리핀', ShopCategory.pin, 20, 1, 1),
  _acc('acc_pin_flower', '꽃 머리핀', ShopCategory.pin, 20, 2),
  _acc('acc_ribbon', '리본', ShopCategory.pin, 30, 2, 2),
  _acc('acc_pin_pearl', '진주 머리핀', ShopCategory.pin, 30, 4),
  _acc('acc_band_ribbon', '리본 머리띠', ShopCategory.headband, 30, 2),
  _acc('acc_band_pearl', '진주 머리띠', ShopCategory.headband, 40, 4),
  _acc('acc_band_cat', '고양이 귀 머리띠', ShopCategory.headband, 45, 5),
  _acc('acc_band_bunny', '토끼 귀 머리띠', ShopCategory.headband, 50, 6),
  _acc('acc_band_flower', '꽃 화관', ShopCategory.headband, 55, 8),
  _acc('acc_headphone', '헤드폰', ShopCategory.headband, 55, 9, 5),
  _acc('acc_cap', '야구 모자', ShopCategory.hat, 35, 3),
  _acc('acc_beanie', '니트 비니', ShopCategory.hat, 35, 4, 3),
  _acc('acc_beret', '빨간 베레모', ShopCategory.hat, 45, 5),
  _acc('acc_bucket', '버킷햇', ShopCategory.hat, 50, 6),
  _acc('acc_straw', '밀짚모자', ShopCategory.hat, 55, 7),
  // 안경 (기존 그림에서는 모두 동그란 안경으로 보인다)
  _acc('acc_glasses_pink', '핑크 뿔테 안경', ShopCategory.glasses, 35, 3, 4),
  _acc('acc_glasses_horn', '뿔테 안경', ShopCategory.glasses, 35, 4, 4),
  _acc('acc_glasses', '동그란 안경', ShopCategory.glasses, 35, 5, 4),
  _acc('acc_glasses_gold', '금테 안경', ShopCategory.glasses, 45, 6, 4),
  _acc('acc_glasses_rimless', '무테 안경', ShopCategory.glasses, 40, 7, 4),
  _acc('acc_sunglasses_round', '동그란 선글라스', ShopCategory.sunglasses, 45, 5, 4),
  _acc('acc_sunglasses_star', '별 선글라스', ShopCategory.sunglasses, 55, 8, 4),
  _acc('acc_sunglasses', '선글라스', ShopCategory.sunglasses, 50, 9, 4),
  _acc('acc_sunglasses_heart', '하트 선글라스', ShopCategory.sunglasses, 60, 10, 4),
  // 귀고리 (기존 그림에는 없다)
  _acc('acc_ear_pearl', '진주 귀고리', ShopCategory.earring, 25, 2),
  _acc('acc_ear_hoop', '링 귀고리', ShopCategory.earring, 30, 3),
  _acc('acc_ear_cherry', '체리 귀고리', ShopCategory.earring, 35, 4),
  _acc('acc_ear_ribbon', '리본 귀고리', ShopCategory.earring, 40, 5),
  _acc('acc_ear_heart', '하트 귀고리', ShopCategory.earring, 35, 6),
  _acc('acc_ear_star', '별 귀고리', ShopCategory.earring, 40, 7),
  _acc('acc_ear_drop', '물방울 귀고리', ShopCategory.earring, 45, 8),
  ...xmasItems,
];

/// 크리스마스 한정 (판매 기간은 season.dart 의 XmasSeason). 레벨은 값에 따라 1~5 — 레벨 5면 모두 살 수 있다.
final xmasItems = <ShopItem>[
  ShopItem(id: 'decor_xmas_tree', name: '반짝반짝 트리', kind: _f, slot: RoomSlot.decor, price: 120, level: 5, variant: 0),
  ShopItem(id: 'decor_gifts', name: '선물 꾸러미', kind: _f, slot: RoomSlot.decor, price: 40, level: 1, variant: 0),
  ShopItem(id: 'decor_snowman', name: '눈사람', kind: _f, slot: RoomSlot.decor, price: 60, level: 2, variant: 0),
  ShopItem(id: 'fireplace', name: '벽난로', kind: _f, slot: RoomSlot.storage, price: 140, level: 5, variant: 0),
  ShopItem(id: 'bed_xmas', name: '홀리데이 침대', kind: _f, slot: RoomSlot.bed, price: 100, level: 4, variant: 0),
  ShopItem(id: 'sofa_xmas', name: '첫눈 소파', kind: _f, slot: RoomSlot.sofa, price: 110, level: 4, variant: 0),
  ShopItem(id: 'table_xmas', name: '케이크 테이블', kind: _f, slot: RoomSlot.table, price: 50, level: 2, variant: 0),
  ShopItem(id: 'lamp_candle', name: '캔들 장식', kind: _f, slot: RoomSlot.lamp, price: 40, level: 1, variant: 0),
  ShopItem(id: 'plant_poinsettia', name: '포인세티아', kind: _f, slot: RoomSlot.plant, price: 35, level: 1, variant: 0),
  ShopItem(id: 'rug_snow', name: '눈꽃 러그', kind: _f, slot: RoomSlot.rug, price: 50, level: 2, variant: 0),
  ShopItem(id: 'wreath_xmas', name: '리스', kind: _f, slot: RoomSlot.wallDecor, price: 35, level: 1, variant: 0),
  ShopItem(id: 'garland_xmas', name: '전구 가랜드', kind: _f, slot: RoomSlot.wallDecor, price: 45, level: 2, variant: 0),
  ShopItem(id: 'stocking_xmas', name: '산타 양말', kind: _f, slot: RoomSlot.wallDecor, price: 30, level: 1, variant: 0),
  ShopItem(id: 'window_snow', name: '눈 오는 창', kind: _f, slot: RoomSlot.window, price: 60, level: 2, variant: 0),
  ShopItem(id: 'wall_xmas', name: '캔디케인 벽지', kind: _f, slot: RoomSlot.wallpaper, price: 70, level: 3, variant: 0),
  ShopItem(id: 'wall_snow', name: '눈 오는 밤 벽지', kind: _f, slot: RoomSlot.wallpaper, price: 80, level: 3, variant: 0),
  ShopItem(id: 'floor_xmas', name: '타탄 카펫', kind: _f, slot: RoomSlot.floor, price: 70, level: 3, variant: 0),
  // 루돌프
  ShopItem(id: 'decor_reindeer', name: '루돌프 인형', kind: _f, slot: RoomSlot.decor, price: 60, level: 2, variant: 0),
  ShopItem(id: 'decor_sleigh', name: '산타 썰매', kind: _f, slot: RoomSlot.decor, price: 130, level: 5, variant: 0),
  ShopItem(id: 'frame_rudolph', name: '루돌프 액자', kind: _f, slot: RoomSlot.wallDecor, price: 35, level: 1, variant: 0),
  ShopItem(id: 'rug_rudolph', name: '루돌프 러그', kind: _f, slot: RoomSlot.rug, price: 55, level: 2, variant: 0),
  _wear('outfit_santa', '산타 옷', ShopCategory.set, 90, 4),
  _wear('outfit_xmas_dress', '홀리 원피스', ShopCategory.set, 80, 3),
  _wear('outfit_xmas_knit', '눈꽃 니트', ShopCategory.top, 60, 2),
  _acc('acc_santa_hat', '산타 모자', ShopCategory.hat, 50, 2),
  _acc('acc_band_antler', '루돌프 머리띠', ShopCategory.headband, 50, 2),
  _acc('acc_pin_holly', '호랑가시 머리핀', ShopCategory.pin, 25, 1),
  _acc('acc_ear_bell', '방울 귀고리', ShopCategory.earring, 35, 1),
  _wear('outfit_rudolph_hoodie', '루돌프 후드티', ShopCategory.top, 60, 2),
  _wear('outfit_xmas_cardigan', '트리 가디건', ShopCategory.top, 55, 2),
  _wear('outfit_snow_puffer', '눈꽃 패딩', ShopCategory.top, 75, 3),
  _wear('outfit_tartan_skirt', '타탄 체크 스커트', ShopCategory.bottom, 45, 2),
  _wear('outfit_tartan_pants', '타탄 체크 바지', ShopCategory.bottom, 45, 2),
  _wear('outfit_candy_pajama', '캔디케인 잠옷', ShopCategory.set, 70, 3),
  _wear('outfit_snowman', '눈사람 옷', ShopCategory.set, 85, 4),
  _wear('outfit_elf', '요정 옷', ShopCategory.set, 85, 4),
  _acc('acc_elf_hat', '요정 모자', ShopCategory.hat, 45, 2),
  _acc('acc_earmuff', '털 귀마개', ShopCategory.headband, 45, 2),
  _wear('outfit_reindeer', '루돌프 옷', ShopCategory.set, 85, 4),
  _acc('acc_band_rudolph', '루돌프 변신 머리띠', ShopCategory.headband, 55, 2),
  _acc('acc_rudolph_beanie', '루돌프 비니', ShopCategory.hat, 50, 2),
  _acc('acc_ear_rudolph', '루돌프 귀고리', ShopCategory.earring, 35, 1),
];

final _xmasIds = {for (final i in xmasItems) i.id};

/// 크리스마스 한정 아이템인지 (색을 고른 것도 원래 id로 본다)
bool isXmasItem(ShopItem i) => _xmasIds.contains(baseIdOf(i.id));

/// 상점·보관함 분류 탭에 이 아이템이 보이는지. 크리스마스 탭은 원래 분류와 상관없이 한정 아이템을 모은다.
bool inCategory(ShopItem i, ShopCategory c) => switch (c) {
  ShopCategory.all => true,
  ShopCategory.xmas => isXmasItem(i),
  _ => i.category == c,
};

ShopItem? itemById(String? id) {
  if (id == null) return null;
  final parts = placedIdOf(id).split('~');
  for (final i in shopCatalog) {
    if (i.id != parts[0]) continue;
    if (parts.length == 1) return i;
    final c = ItemColor.values.asNameMap()[parts[1]];
    return c == null || !i.isFurniture ? null : i.withColor(c);
  }
  return null;
}

/// 첫 설정에서 고르는 루틴 템플릿.
class RoutineTemplate {
  const RoutineTemplate(this.name, this.emoji, this.minute, this.weekdays, this.category);
  final String name;
  final String emoji;
  final int? minute;
  final Set<int> weekdays;
  final String category;

  Routine toRoutine(String id) =>
      Routine(id: id, name: name, emoji: emoji, minuteOfDay: minute, weekdays: {...weekdays}, category: category);
}

const _weekdays = {1, 2, 3, 4, 5};
const _everyday = {1, 2, 3, 4, 5, 6, 7};

const routineTemplates = <RoutineTemplate>[
  RoutineTemplate('일어나기', '🌤️', 7 * 60, _everyday, '기상·수면'),
  RoutineTemplate('물 한 잔 마시기', '💧', 7 * 60 + 10, _everyday, '물·영양'),
  RoutineTemplate('출근 준비', '👔', 7 * 60 + 30, _weekdays, '씻기·단장'),
  RoutineTemplate('무사히 출근하기', '🚇', 8 * 60 + 20, _weekdays, '이동'),
  RoutineTemplate('점심 챙겨 먹기', '🍚', 12 * 60, _everyday, '식사'),
  RoutineTemplate('가볍게 운동하기', '🏃', 19 * 60, _everyday, '운동'),
  RoutineTemplate('집에 돌아오기', '🏠', 19 * 60 + 30, _weekdays, '이동'),
  RoutineTemplate('책 몇 장 읽기', '📖', 21 * 60 + 30, _everyday, '공부'),
  RoutineTemplate('씻고 쉬기', '🛁', 22 * 60, _everyday, '씻기·단장'),
];
