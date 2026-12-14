import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sari/data/catalog.dart';
import 'package:haru_sari/data/friends.dart';
import 'package:haru_sari/data/models.dart';
import 'package:haru_sari/data/rewards.dart';
import 'package:haru_sari/data/store.dart';
import 'package:haru_sari/data/sync.dart';

import 'room/manifest_test.dart' show loadManifest;

final manifest = loadManifest();

/// 서버 규칙(supabase/migrations/..._init.sql)을 흉내 낸 가짜 서버.
class FakeServer implements Remote {
  bool offline = false;
  Map<String, dynamic>? state;
  DateTime? stateAt;
  final Map<String, ({Map<String, dynamic> data, DateTime at})> logs = {};
  int level = 1, xp = 0, totalXp = 0, coins = 0;
  final Map<String, ({int xp, int coins, bool perfect})> grants = {};
  final Set<String> purchases = {};
  final List<String> calls = [];

  void _net() {
    if (offline) throw Exception('offline');
  }

  Wallet get wallet => Wallet(level: level, xp: xp, totalXp: totalXp, coins: coins);

  @override
  Future<RemoteSnapshot> pull() async {
    _net();
    return RemoteSnapshot(
      state: state,
      stateAt: stateAt,
      logs: Map.of(logs),
      wallet: wallet,
      purchases: Set.of(purchases),
      hasGrants: grants.isNotEmpty,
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
    _net();
    calls.add('state');
    state = {'nickname': nickname, 'onboarded': onboarded, 'routines': routines, 'profile': profile};
    stateAt = at;
  }

  @override
  Future<void> pushLogs(Map<String, ({Map<String, dynamic> data, DateTime at})> l) async {
    _net();
    calls.add('logs ${l.keys.join(',')}');
    logs.addAll(l);
  }

  void _addXp(int x, int c) {
    xp += x;
    totalXp += x;
    var ups = 0;
    while (xp >= RewardRules.xpToNext(level)) {
      xp -= RewardRules.xpToNext(level);
      level++;
      ups++;
    }
    coins += c + ups * 20;
  }

  @override
  Future<({int gainedXp, int gainedCoins, Wallet wallet})> claim(String day, int done, int total) async {
    _net();
    calls.add('claim $day');
    final g = grants[day];
    final perfect = done == total;
    var ax = 0, ac = 0;
    if (g == null) {
      if (done * 10 >= total * 7) {
        ax = 20 + (perfect ? 10 : 0);
        ac = 10 + (perfect ? 5 : 0);
        grants[day] = (xp: ax, coins: ac, perfect: perfect);
      }
    } else if (perfect && !g.perfect) {
      ax = 10;
      ac = 5;
      grants[day] = (xp: g.xp + ax, coins: g.coins + ac, perfect: true);
    }
    if (ax > 0) _addXp(ax, ac);
    return (gainedXp: ax, gainedCoins: ac, wallet: wallet);
  }

  @override
  Future<BuyReply> buy(String itemId, int price, int minLevel) async {
    _net();
    calls.add('buy $itemId');
    if (purchases.contains(itemId)) return BuyReply(ok: false, reason: 'already_owned', wallet: wallet);
    if (level < minLevel) return BuyReply(ok: false, reason: 'level_too_low', wallet: wallet);
    if (coins < price) return BuyReply(ok: false, reason: 'not_enough_coins', wallet: wallet);
    purchases.add(itemId);
    coins -= price;
    return BuyReply(ok: true, wallet: wallet);
  }

  bool roomIsPublic = false;

  @override
  Future<bool> roomPublic() async {
    _net();
    return roomIsPublic;
  }

  @override
  Future<void> setRoomPublic(bool on) async {
    _net();
    roomIsPublic = on;
  }

  /// 날짜 → 그날 광고 보상을 준 횟수 (claim_ad_reward 와 같은 규칙: 하루 5번, AdRules.coins)
  final Map<String, int> adUsed = {};

  /// 서버에 광고 보상 함수를 아직 올리지 않은 상태를 흉내 낸다
  bool adFunctionMissing = false;

  @override
  Future<AdReply> adReward(String day) async {
    _net();
    calls.add('ad $day');
    if (adFunctionMissing) throw const RemoteRejected('function not found');
    final n = adUsed[day] ?? 0;
    if (n >= 5) return AdReply(ok: false, used: n, wallet: wallet);
    adUsed[day] = n + 1;
    coins += AdRules.coins;
    return AdReply(ok: true, used: n + 1, wallet: wallet);
  }

  /// 서버가 만들어 둔 선물 (reward_notices 와 같은 규칙: [받기]를 눌러야 코인이 들어오고, 한 번만)
  final notices = <RewardNotice>[];
  final claimedNotices = <int>[];

  @override
  Future<List<RewardNotice>> rewardNotices() async {
    _net();
    return [for (final n in notices) if (!claimedNotices.contains(n.id)) n];
  }

  @override
  Future<Wallet> claimRewardNotice(int id) async {
    _net();
    calls.add('gift $id');
    final n = notices.where((e) => e.id == id).firstOrNull;
    if (n == null) throw const RemoteRejected('no such gift');
    if (!claimedNotices.contains(id)) {
      claimedNotices.add(id);
      coins += n.coins;
    }
    return wallet;
  }

  /// 아침 택배 (supabase/migrations/20261214000000_morning_parcel.sql 와 같은 규칙: 하루 한 상자, 같은 날 다시 열면 그때 내용)
  final parcels = <String, ({String? item, int coins})>{};

  /// 다음 상자에 넣을 것 (null 이면 코인 [parcelCoins])
  String? parcelItem;
  int parcelCoins = 15;

  /// 이 날짜까지는 가입한 날로 본다 ('too_early')
  String? joinedDay;

  @override
  Future<ParcelReply> openParcel(String day) async {
    _net();
    calls.add('parcel $day');
    final old = parcels[day];
    if (old != null) return ParcelReply(status: ParcelStatus.again, itemId: old.item, coins: old.coins, wallet: wallet);
    if (joinedDay != null && day.compareTo(joinedDay!) <= 0) {
      return ParcelReply(status: ParcelStatus.tooEarly, wallet: wallet);
    }
    final item = parcelItem;
    if (item != null) {
      purchases.add(item);
      parcels[day] = (item: item, coins: 0);
      return ParcelReply(status: ParcelStatus.opened, itemId: item, wallet: wallet);
    }
    coins += parcelCoins;
    parcels[day] = (item: null, coins: parcelCoins);
    return ParcelReply(status: ParcelStatus.opened, coins: parcelCoins, wallet: wallet);
  }

  /// 크리스마스 출석을 받은 날 (supabase/migrations/20261201000000_xmas_season.sql 와 같은 규칙: 하루 한 번)
  final xmasDays = <String>{};

  @override
  Future<Wallet> xmasBonus(String day) async {
    _net();
    calls.add('xmas $day');
    if (xmasDays.add(day)) coins += 20;
    return wallet;
  }

  // ───── 루틴 공유 (supabase/migrations/20261125000000_routine_shares.sql 와 같은 규칙) ─────

  /// 이 계정의 공유. null 이면 공유 안 함.
  String? shareCode;
  List<SharedRoutine> sharedRoutines = [];
  String sharedNickname = '';
  SharedLook sharedLook = const SharedLook();

  /// 다른 사람들의 공유: 코드 → (owner 가 채워진) 공유
  final Map<String, FriendShare> others = {};

  /// 내가 친구로 추가한 owner
  final Set<String> following = {};
  int lookupMisses = 0;

  @override
  Future<String> saveRoutineShare({
    required String nickname,
    required SharedLook look,
    required List<SharedRoutine> routines,
  }) async {
    _net();
    calls.add('share save ${routines.map((e) => e.id).join(',')}');
    if (routines.length > 30) throw const RemoteRejected('too many routines');
    shareCode ??= 'MYCQDE23';
    sharedNickname = nickname;
    sharedLook = look;
    sharedRoutines = List.of(routines);
    return shareCode!;
  }

  @override
  Future<void> stopRoutineShare() async {
    _net();
    calls.add('share stop');
    shareCode = null;
    sharedRoutines = [];
  }

  @override
  Future<MyShare?> myRoutineShare() async {
    _net();
    final c = shareCode;
    return c == null ? null : MyShare(code: c, routineIds: {for (final r in sharedRoutines) r.id});
  }

  @override
  Future<ShareLookup> lookupShare(String code) async {
    _net();
    if (lookupMisses >= 20) return ShareLookup.limited;
    if (code == shareCode) {
      return ShareLookup(
        LookupStatus.ok,
        share: FriendShare(nickname: sharedNickname, look: sharedLook, routines: sharedRoutines),
        isMe: true,
      );
    }
    final s = others[code];
    if (s == null) {
      lookupMisses++;
      return ShareLookup.notFound;
    }
    return ShareLookup(LookupStatus.ok, share: s, following: following.contains(s.owner));
  }

  @override
  Future<FollowResult> follow(String code) async {
    _net();
    if (code == shareCode) return FollowResult.self;
    final s = others[code];
    if (s == null) return FollowResult.notFound;
    if (following.contains(s.owner)) return FollowResult.ok;
    if (following.length >= maxFriends) return FollowResult.limit;
    following.add(s.owner!);
    return FollowResult.ok;
  }

  @override
  Future<void> unfollow(String owner) async {
    _net();
    following.remove(owner);
  }

  /// 가입 48시간 안인지 (invite_status 흉내). 기본은 아님 → 다른 화면 테스트에 보상 안내가 끼지 않게.
  bool newAccount = false;
  bool inviteClaimed = false;

  @override
  Future<bool> inviteEligible() async {
    _net();
    return newAccount && !inviteClaimed;
  }

  @override
  Future<InviteClaim> claimInvite(String code) async {
    _net();
    calls.add('invite $code');
    ClaimResult? fail;
    if (code == shareCode) {
      fail = ClaimResult.self;
    } else if (!others.containsKey(code)) {
      fail = ClaimResult.notFound;
    } else if (inviteClaimed) {
      fail = ClaimResult.claimed;
    } else if (!newAccount) {
      fail = ClaimResult.notNew;
    }
    if (fail != null) return InviteClaim(result: fail, wallet: wallet);
    inviteClaimed = true;
    following.add(others[code]!.owner!); // 보상을 받으면 초대한 사람과 친구가 된다
    coins += InviteRules.newFriendCoins;
    return InviteClaim(result: ClaimResult.ok, gained: InviteRules.newFriendCoins, wallet: wallet);
  }

  /// owner → 알림을 켠 루틴 id (set_friend_alarm 과 같은 규칙)
  final Map<String, Set<String>> alarmIds = {};

  @override
  Future<List<FriendShare>> friendRoutines() async {
    _net();
    return [
      for (final s in others.values)
        if (following.contains(s.owner))
          FriendShare(
            owner: s.owner,
            nickname: s.nickname,
            look: s.look,
            routines: s.routines,
            alarmIds: {...?alarmIds[s.owner]},
          ),
    ];
  }

  @override
  Future<AlarmResult> setFriendAlarm(String owner, String routineId, bool on) async {
    _net();
    if (!following.contains(owner)) return AlarmResult.notFriend;
    final ids = alarmIds.putIfAbsent(owner, () => {});
    if (on && !ids.contains(routineId)) {
      final total = alarmIds.values.fold<int>(0, (n, e) => n + e.length);
      if (total >= maxFriendAlarms) return AlarmResult.limit;
      ids.add(routineId);
    } else if (!on) {
      ids.remove(routineId);
    }
    return AlarmResult.ok;
  }
}

void main() {
  var now = DateTime(2026, 11, 11, 9);
  Routine r(String id) => Routine(id: id, name: id, emoji: '✨');

  /// 한 기기: 기기 저장소 + AppState + 동기화
  ({AppState s, SyncEngine sync, MemoryKeyValue kv}) device(FakeServer server, {MemoryKeyValue? kv}) {
    final store = kv ?? MemoryKeyValue();
    final s = AppState(store, clock: () => now, manifest: manifest);
    final sync = SyncEngine(s, server, store, clock: () => now);
    s.sync = sync;
    return (s: s, sync: sync, kv: store);
  }

  Future<void> settle(SyncEngine sync) async {
    await sync.flush();
    await sync.flush();
  }

  setUp(() => now = DateTime(2026, 11, 11, 9));

  test('다른 기기에서 로그인하면 루틴·기록·레벨·코인·산 물건·방이 그대로 이어진다', () async {
    final server = FakeServer();
    final a = device(server);
    await a.sync.start();
    a.s.finishOnboarding(name: '민', minimi: const Minimi(skin: 2), picked: [r('a'), r('b'), r('c')]);
    a.s.completeMany(['a', 'b', 'c']); // 100% → 30 XP, 15코인
    await settle(a.sync);
    expect(server.coins, 15);

    final rug = shopCatalog.firstWhere((i) => i.id == 'rug_round'); // 20코인
    server.coins += 100; // (다른 날 받은 셈)
    await a.sync.start();
    expect(a.s.profile.coins, 115);
    expect(a.s.buy(rug), isNot(BuyResult.notEnoughCoins));
    await settle(a.sync);
    expect(server.purchases, contains('rug_round'));
    expect(server.coins, 95);

    // 새 기기
    now = now.add(const Duration(minutes: 5));
    final b = device(server);
    expect(b.s.onboarded, isFalse);
    await b.sync.start();
    expect(b.s.onboarded, isTrue);
    expect(b.s.profile.name, '민');
    expect(b.s.profile.minimi.skin, 2);
    expect(b.s.routines.map((e) => e.id), ['a', 'b', 'c']);
    expect(b.s.todayLog.done, 3);
    expect(b.s.profile.coins, 95);
    expect(b.s.profile.totalXp, 30);
    expect(b.s.profile.owned, contains('rug_round'));
    expect(b.s.room.contains('rug_round'), isTrue);
  });

  test('두 기기에서 같은 날 보상을 받아도 서버는 한 번만 준다', () async {
    final server = FakeServer();
    final a = device(server);
    a.s.finishOnboarding(name: '민', minimi: const Minimi(), picked: [r('a'), r('b'), r('c')]);
    await a.sync.start();
    final b = device(server);
    await b.sync.start();

    a.s.completeMany(['a', 'b', 'c']);
    b.s.completeMany(['a', 'b', 'c']);
    await settle(a.sync);
    await settle(b.sync);
    expect(server.totalXp, RewardRules.baseXp + RewardRules.perfectBonusXp);
    expect(server.coins, RewardRules.baseCoins + RewardRules.perfectBonusCoins);
    expect(b.s.profile.coins, server.coins); // 기기 값도 서버에 맞춰진다
  });

  test('오프라인이면 쌓아 두었다가 연결되면 보낸다', () async {
    final server = FakeServer();
    final a = device(server);
    a.s.finishOnboarding(name: '민', minimi: const Minimi(), picked: [r('a'), r('b'), r('c')]);
    await a.sync.start();
    server.offline = true;
    a.s.completeMany(['a', 'b', 'c']);
    await settle(a.sync);
    expect(server.totalXp, 0);
    expect(a.s.profile.totalXp, 30); // 기기에서는 바로 보인다

    server.offline = false;
    await settle(a.sync);
    expect(server.totalXp, 30);
    expect(server.logs[dateKey(now)]!.data['completed'], hasLength(3));
  });

  test('다른 기기에서 코인을 먼저 써서 서버가 거절하면 구매를 되돌린다', () async {
    final server = FakeServer()..coins = 20;
    final a = device(server);
    a.s.finishOnboarding(name: '민', minimi: const Minimi(), picked: [r('a')]);
    await a.sync.start();
    expect(a.s.profile.coins, 20);
    server.coins = 0; // 다른 기기에서 다 씀
    final rug = shopCatalog.firstWhere((i) => i.id == 'rug_round');
    a.s.buy(rug);
    expect(a.s.profile.owned, contains('rug_round'));
    await settle(a.sync);
    expect(a.s.profile.owned, isNot(contains('rug_round')));
    expect(a.s.room.contains('rug_round'), isFalse);
    expect(a.s.profile.coins, 0);
  });

  test('광고 보상: 하루 5번까지 20코인씩 받고, 서버 지갑과 맞는다', () async {
    final server = FakeServer();
    final a = device(server);
    await a.sync.start();
    a.s.finishOnboarding(name: '민', minimi: const Minimi(), picked: [r('a')]);
    expect(a.s.adsLeftToday, 5);
    expect(a.s.grantAdReward(), isTrue);
    expect(a.s.grantAdReward(), isTrue);
    expect((a.s.adsLeftToday, a.s.profile.coins), (3, 40));
    for (var i = 0; i < 3; i++) {
      expect(a.s.grantAdReward(), isTrue);
    }
    expect(a.s.grantAdReward(), isFalse); // 여섯 번째는 주지 않는다
    expect((a.s.adsLeftToday, a.s.profile.coins), (0, 100));
    await settle(a.sync);
    expect(server.adUsed['2026-11-11'], 5);
    expect(server.coins, 100);
    expect(a.s.profile.coins, 100);

    // 다음 날에는 다시 5번
    now = now.add(const Duration(days: 1));
    expect(a.s.adsLeftToday, 5);
    expect(a.s.grantAdReward(), isTrue);
    await settle(a.sync);
    expect(server.coins, 120);
  });

  test('크리스마스 출석: 루틴 체크 한 번에 서버에도 하루 한 번 20코인', () async {
    final server = FakeServer();
    final a = device(server);
    await a.sync.start();
    now = DateTime(2026, 12, 15, 9);
    a.s.finishOnboarding(name: '민', minimi: const Minimi(), picked: [r('a'), r('b')]);
    a.s.toggle('a');
    a.s.toggle('b');
    await settle(a.sync);
    expect(server.calls.where((c) => c.startsWith('xmas')), ['xmas 2026-12-15']);
    expect(server.xmasDays, {'2026-12-15'});
    expect(a.s.profile.coins, server.coins);
  });

  test('광고 보상: 다른 기기에서 이미 다 봤으면 서버가 거절하고, 코인과 남은 횟수가 서버 값으로 돌아온다', () async {
    final server = FakeServer();
    final a = device(server), b = device(server);
    await a.sync.start();
    a.s.finishOnboarding(name: '민', minimi: const Minimi(), picked: [r('a')]);
    for (var i = 0; i < 5; i++) {
      a.s.grantAdReward();
    }
    await settle(a.sync);

    // 기기 B는 아직 모른다 (오프라인으로 한 번 봤다)
    server.offline = true;
    expect(b.s.adsLeftToday, 5);
    expect(b.s.grantAdReward(), isTrue);
    expect(b.s.profile.coins, 20);
    server.offline = false;
    await settle(b.sync);
    expect(server.coins, 100);
    expect(b.s.profile.coins, 100); // 서버 지갑으로
    expect(b.s.adsLeftToday, 0); // 서버가 센 횟수로
  });

  test('광고 보상: 서버에 함수가 아직 없어도 뒤에 쌓인 요청이 막히지 않는다', () async {
    final server = FakeServer()..adFunctionMissing = true;
    final a = device(server);
    await a.sync.start();
    a.s.finishOnboarding(name: '민', minimi: const Minimi(), picked: [r('a'), r('b')]);
    expect(a.s.grantAdReward(), isTrue);
    a.s.completeMany(['a', 'b']);
    await settle(a.sync);
    expect(server.calls, containsAllInOrder(['ad 2026-11-11', 'claim 2026-11-11']));
    expect(server.grants, hasLength(1)); // 하루 보상은 그대로 올라갔다
    expect(server.coins, 15);
  });

  test('동기화 전부터 쓰던 기기: 처음 연결하면 지난 보상과 구매를 서버로 옮긴다', () async {
    final server = FakeServer();
    final kv = MemoryKeyValue();
    // 동기화 없이 하루를 보낸 기기
    final old = AppState(kv, clock: () => now, manifest: manifest);
    old.finishOnboarding(name: '민', minimi: const Minimi(), picked: [r('a'), r('b')]);
    old.completeMany(['a', 'b']); // 30 XP, 15코인
    final rug = shopCatalog.firstWhere((i) => i.id == 'rug_round');
    now = now.add(const Duration(days: 1));
    old.completeMany(['a', 'b']); // +30 XP, +15코인, 레벨 2 보너스 +20 → 50코인
    expect(old.buy(rug), isNot(BuyResult.notEnoughCoins)); // 30코인 남음
    expect(old.profile.coins, 30);

    await Future<void>.delayed(Duration.zero); // 기기 저장이 끝나도록
    final a = device(server, kv: kv);
    await a.sync.start();
    await settle(a.sync);
    expect(server.grants.keys, hasLength(2));
    expect(server.purchases, contains('rug_round'));
    expect(server.coins, 30);
    expect(server.level, 2);
    expect(server.state!['onboarded'], isTrue);
    expect(server.logs, hasLength(2));
    expect(a.s.profile.coins, 30);
    expect(a.s.profile.owned, contains('rug_round'));
  });
}
