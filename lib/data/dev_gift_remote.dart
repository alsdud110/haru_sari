import 'supabase_remote.dart';
import 'sync.dart';

/// 개발 빌드 전용 서버 대역 (출시 빌드에는 없음). 에뮬레이터에서 새 기능을 서버 SQL 없이 확인한다.
///
/// - `--dart-define=DEV_GIFTS=true`: 선물 팝업을 가짜 선물로 띄운다.
/// - `--dart-define=DEV_RICH=true`: Lv.10 · 1000코인으로 시작하고, 구매·방 변경·기록은 이 기기에만 둔다
///   (운영 서버에 올리지 않는다). 앱을 다시 켜면 처음으로 돌아간다.
///
/// 지갑은 이 안에서만 센다. 처음 한 번 서버 지갑을 읽어 시작값으로 쓴다.
class DevGiftRemote extends SupabaseRemote {
  DevGiftRemote(super.uid, {this.gifts = false, this.rich = false});

  final bool gifts;
  final bool rich;

  static final _claimed = <int>{};
  static Wallet? _wallet;
  static final _bought = <String>{};

  static const _gifts = [
    RewardNotice(
      id: -1,
      title: '🎄 크리스마스 선물이 도착했어요!',
      body: '한 해 동안 하루하루 살아내느라 고생 많았어요.\n크리스마스 한정 아이템을 들이는 데 보태 쓰세요!\n(1월 10일까지만 팔아요)',
      coins: 100,
    ),
    RewardNotice(
      id: -2,
      title: '레벨이 올랐어요!',
      body: '레벨 기준이 더 쉬워져서\n지금까지 모은 경험치로 다시 계산했어요.\nLv 3 → Lv 5\n오른 레벨만큼 코인을 받아 가세요!',
      coins: 40,
    ),
  ];

  Future<Wallet> _start(Wallet? server) async {
    final w = server ?? const Wallet(level: 1, xp: 0, totalXp: 0, coins: 0);
    return _wallet ??= rich ? Wallet(level: w.level < 10 ? 10 : w.level, xp: 0, totalXp: w.totalXp, coins: w.coins + 1000) : w;
  }

  Wallet _add(int coins) {
    final w = _wallet!;
    return _wallet = Wallet(level: w.level, xp: w.xp, totalXp: w.totalXp, coins: w.coins + coins);
  }

  @override
  Future<RemoteSnapshot> pull() async {
    final s = await super.pull();
    final w = await _start(s.wallet);
    return RemoteSnapshot(
      state: s.state,
      stateAt: s.stateAt,
      logs: s.logs,
      wallet: w,
      purchases: {...s.purchases, ..._bought},
      hasGrants: s.hasGrants,
    );
  }

  @override
  Future<void> pushState({
    required String nickname,
    required bool onboarded,
    required List<dynamic> routines,
    required Map<String, dynamic> profile,
    required DateTime at,
  }) async {
    if (!rich) return super.pushState(nickname: nickname, onboarded: onboarded, routines: routines, profile: profile, at: at);
  }

  @override
  Future<void> pushLogs(Map<String, ({Map<String, dynamic> data, DateTime at})> logs) async {
    if (!rich) return super.pushLogs(logs);
  }

  @override
  Future<BuyReply> buy(String itemId, int price, int minLevel) async {
    if (!rich) return super.buy(itemId, price, minLevel);
    final w = await _start(null);
    if (_bought.contains(itemId)) return BuyReply(ok: true, wallet: w);
    if (w.level < minLevel) return BuyReply(ok: false, reason: 'level', wallet: w);
    if (w.coins < price) return BuyReply(ok: false, reason: 'coins', wallet: w);
    _bought.add(itemId);
    return BuyReply(ok: true, wallet: _add(-price));
  }

  // 루틴 보상·크리스마스 출석도 운영 서버에 올리지 않는다 (화면의 지갑은 이 안의 값으로 맞춰진다)
  @override
  Future<({int gainedXp, int gainedCoins, Wallet wallet})> claim(String day, int done, int total) async {
    if (!rich) return super.claim(day, done, total);
    return (gainedXp: 0, gainedCoins: 0, wallet: await _start(null));
  }

  @override
  Future<Wallet> xmasBonus(String day) async => rich ? await _start(null) : super.xmasBonus(day);

  static final _parcels = <String, ParcelReply>{};

  // 아침 택배: 운영 서버에 올리지 않고 이 안에서 연다. 첫 상자는 아직 없는 아이템, 그다음은 번갈아 코인/아이템.
  @override
  Future<ParcelReply> openParcel(String day) async {
    if (!rich) return super.openParcel(day);
    final w = await _start(null);
    final old = _parcels[day];
    if (old != null) return ParcelReply(status: ParcelStatus.again, itemId: old.itemId, coins: old.coins, wallet: w);
    const pool = ['plant_small', 'lamp_mood', 'decor_bear', 'rug_round'];
    final item = _parcels.length.isEven ? pool.where((id) => !_bought.contains(id)).firstOrNull : null;
    final ParcelReply r;
    if (item != null) {
      _bought.add(item);
      r = ParcelReply(status: ParcelStatus.opened, itemId: item, wallet: w);
    } else {
      r = ParcelReply(status: ParcelStatus.opened, coins: 15, wallet: _add(15));
    }
    return _parcels[day] = r;
  }

  @override
  Future<List<RewardNotice>> rewardNotices() async {
    if (!gifts) return super.rewardNotices();
    return [
      for (final g in _gifts)
        if (!_claimed.contains(g.id)) g,
    ];
  }

  @override
  Future<Wallet> claimRewardNotice(int id) async {
    if (!gifts) return super.claimRewardNotice(id);
    final g = _gifts.firstWhere((e) => e.id == id, orElse: () => throw const RemoteRejected('no such gift'));
    await _start((await super.pull()).wallet);
    return _claimed.add(id) ? _add(g.coins) : _wallet!;
  }
}
