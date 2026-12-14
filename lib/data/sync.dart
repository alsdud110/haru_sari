import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'friends.dart';
import 'store.dart';

/// 서버의 레벨·경험치·코인. 서버 값이 기준이다.
class Wallet {
  const Wallet({required this.level, required this.xp, required this.totalXp, required this.coins});
  final int level;
  final int xp;
  final int totalXp;
  final int coins;

  factory Wallet.fromRow(Map<String, dynamic> r) =>
      Wallet(level: r['level'] as int, xp: r['xp'] as int, totalXp: r['total_xp'] as int, coins: r['coins'] as int);
}

/// 서버에서 내려받은 한 사용자의 전부.
class RemoteSnapshot {
  const RemoteSnapshot({
    required this.state,
    required this.stateAt,
    required this.logs,
    required this.wallet,
    required this.purchases,
    required this.hasGrants,
  });

  /// user_state 의 nickname·onboarded·routines·profile (없으면 null)
  final Map<String, dynamic>? state;
  final DateTime? stateAt;

  /// 날짜 → (기록 JSON, 서버 저장 시각)
  final Map<String, ({Map<String, dynamic> data, DateTime at})> logs;
  final Wallet? wallet;
  final Set<String> purchases;

  /// 보상 지급 내역이 하나라도 있는지 (첫 동기화에서 기존 기록을 올릴지 판단)
  final bool hasGrants;
}

class BuyReply {
  const BuyReply({required this.ok, this.reason, required this.wallet});
  final bool ok;
  final String? reason;
  final Wallet wallet;
}

/// 광고 보상 요청의 답. [used]는 그날 서버가 지급한 횟수(이번 것 포함).
class AdReply {
  const AdReply({required this.ok, required this.used, required this.wallet});
  final bool ok;
  final int used;
  final Wallet wallet;
}

/// 초대 보상 요청의 답. [gained] 는 이번에 받은 코인, [wallet] 은 서버 지갑.
class InviteClaim {
  const InviteClaim({required this.result, this.gained = 0, this.wallet});
  final ClaimResult result;
  final int gained;
  final Wallet? wallet;
}

/// 서버가 만들어 둔 선물 하나 (크리스마스 선물, 레벨 다시 계산, 신규 가입 선물 등). 글은 서버가 정한다.
/// [받기]를 눌러야 [coins] 가 지갑에 들어온다.
class RewardNotice {
  const RewardNotice({required this.id, required this.title, required this.body, required this.coins});
  final int id;
  final String title;
  final String body;
  final int coins;

  factory RewardNotice.fromRow(Map<String, dynamic> r) => RewardNotice(
    id: (r['id'] as num).toInt(),
    title: r['title'] as String? ?? '',
    body: r['body'] as String? ?? '',
    coins: (r['coins'] as num?)?.toInt() ?? 0,
  );
}

/// 아침 택배 열기 결과 (supabase/migrations/20261214000000_morning_parcel.sql open_parcel).
enum ParcelStatus {
  /// 이번에 열었다
  opened,

  /// 그날 상자는 이미 열었다 (다른 기기 등). 그때 내용을 다시 돌려준다
  again,

  /// 가입한 날이라 아직 오지 않았다
  tooEarly,
}

class ParcelReply {
  const ParcelReply({required this.status, this.itemId, this.coins = 0, required this.wallet});
  final ParcelStatus status;

  /// 들어 있던 아이템 (코인 상자면 null)
  final String? itemId;

  /// 들어 있던 코인 (아이템 상자면 0)
  final int coins;
  final Wallet wallet;

  factory ParcelReply.fromRow(Map<String, dynamic> r) => ParcelReply(
    status: switch (r['status']) {
      'opened' => ParcelStatus.opened,
      'again' => ParcelStatus.again,
      'too_early' => ParcelStatus.tooEarly,
      final s => throw RemoteRejected('unknown parcel status: $s'),
    },
    itemId: r['item_id'] as String?,
    coins: (r['gained_coins'] as num?)?.toInt() ?? 0,
    wallet: Wallet.fromRow(r),
  );
}

/// 서버가 요청을 받았지만 처리하지 못했다 (함수가 없거나 값이 맞지 않음). 다시 보내도 같으므로 버린다.
/// 연결이 끊긴 것과는 다르다 — 그때는 다른 예외가 나고, 요청을 남겨 두었다가 다시 보낸다.
class RemoteRejected implements Exception {
  const RemoteRejected(this.message);
  final String message;
  @override
  String toString() => 'RemoteRejected: $message';
}

/// 서버 접근. 실제는 SupabaseRemote, 테스트는 가짜를 쓴다.
abstract class Remote {
  Future<RemoteSnapshot> pull();
  Future<void> pushState({
    required String nickname,
    required bool onboarded,
    required List<dynamic> routines,
    required Map<String, dynamic> profile,
    required DateTime at,
  });
  Future<void> pushLogs(Map<String, ({Map<String, dynamic> data, DateTime at})> logs);
  Future<({int gainedXp, int gainedCoins, Wallet wallet})> claim(String day, int done, int total);
  Future<BuyReply> buy(String itemId, int price, int minLevel);

  /// 광고를 끝까지 본 보상. 하루 횟수를 넘으면 ok=false 로 지갑만 돌려준다.
  Future<AdReply> adReward(String day);

  /// 크리스마스 출석 보상 (supabase/migrations/20261201000000_xmas_season.sql). 하루 한 번, 기간 밖이면 거절한다.
  /// 이미 받았으면 지갑만 돌려준다.
  Future<Wallet> xmasBonus(String day);

  /// 아직 안 받은 선물 (supabase/migrations/20261210000000_growth.sql). 팝업으로 보여 준다.
  Future<List<RewardNotice>> rewardNotices();

  /// 선물 [받기]. 서버가 한 번만 코인을 넣고(이미 받았으면 넣지 않음) 지금 지갑을 돌려준다.
  /// 내 선물이 아니거나 없으면 [RemoteRejected].
  Future<Wallet> claimRewardNotice(int id);

  /// 아침 택배 열기 ([day] 는 기기 날짜). 하루 한 번만 지급하고, 같은 날 다시 부르면 그때 내용을 돌려준다.
  /// 날짜가 범위를 벗어나면 [RemoteRejected].
  Future<ParcelReply> openParcel(String day);

  /// 내 방이 방문 공개 상태인지.
  Future<bool> roomPublic();

  /// 방문 공개를 켜거나 끈다. 끄면 방문 경로가 사라지고, 다시 켜면 새로 만들어진다.
  Future<void> setRoomPublic(bool on);

  // ───── 나의 루틴 공유 (friends.dart). 방 공개처럼 동기화를 거치지 않고 바로 묻는다. ─────

  /// 공유를 만들거나 스냅숏을 갱신한다. 지금 초대 코드를 돌려준다.
  /// 서버가 값을 거절하면 [RemoteRejected].
  Future<String> saveRoutineShare({
    required String nickname,
    required SharedLook look,
    required List<SharedRoutine> routines,
  });

  /// 공유를 멈춘다. 코드가 사라진다 (친구는 남는다).
  Future<void> stopRoutineShare();

  /// 지금 공유 중이면 코드와 공유한 루틴 id. 아니면 null.
  Future<MyShare?> myRoutineShare();

  /// 코드로 구경. [code] 는 [InviteCode.parse] 를 거친 값.
  Future<ShareLookup> lookupShare(String code);

  /// 친구 추가. 서로 친구가 된다 (상대 목록에도 내가 생긴다).
  Future<FollowResult> follow(String code);

  /// 친구 끊기. 양쪽 다 끊긴다.
  Future<void> unfollow(String owner);

  /// 내 친구들의 공유 루틴. 공유하지 않는 친구는 루틴 없이 나온다.
  Future<List<FriendShare>> friendRoutines();

  /// 친구 루틴 알림 켜기/끄기 (한 사람당 [maxFriendAlarms]개).
  Future<AlarmResult> setFriendAlarm(String owner, String routineId, bool on);

  /// 지금 초대 코드를 넣으면 보상을 받을 수 있는지 (가입 48시간 안, 아직 안 받음).
  Future<bool> inviteEligible();

  /// 초대 보상 받기 ([InviteRules]).
  Future<InviteClaim> claimInvite(String code);
}

/// 기기 ↔ 서버 동기화.
///
/// - 앱은 늘 기기에 먼저 저장하고(오프라인에서도 동작), 바뀐 것을 서버에 올린다.
/// - 루틴·방·설정은 나중에 고친 쪽이 이긴다 (저장 시각 비교).
/// - 날짜별 기록은 날짜마다 나중에 고친 쪽이 이긴다.
/// - 레벨·경험치·코인은 서버가 기준이다. 보상 받기·사기는 서버 함수로 보내고,
///   서버가 돌려준 값으로 기기 값을 맞춘다. 보내지 못한 요청은 기기에 쌓아 두었다가 다시 보낸다.
class SyncEngine {
  SyncEngine(this._s, this._remote, this._kv, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final AppState _s;
  final Remote _remote;

  /// 동기화를 거치지 않고 바로 서버에 묻는 것(방 방문 공개)에 쓴다.
  Remote get remote => _remote;
  final KeyValue _kv;
  final DateTime Function() _clock;

  static const _kPending = 'sync/pending';
  static const _kStateAt = 'sync/stateAt';
  static const _kLogsAt = 'sync/logsAt';
  static const _kDirty = 'sync/dirty';

  /// 서버에서 처음 받아오는 중 (새 기기에서 첫 설정 화면을 잠깐 미룬다)
  final ValueNotifier<bool> pulling = ValueNotifier(false);

  bool _disposed = false;
  Future<void>? _running;
  bool _again = false;

  List<Map<String, dynamic>> get _pending =>
      ((jsonDecode(_kv.read(_kPending) ?? '[]') as List).cast<Map>()).map((e) => e.cast<String, dynamic>()).toList();
  void _setPending(List<Map<String, dynamic>> v) => _kv.write(_kPending, jsonEncode(v));

  DateTime? get _stateAt => DateTime.tryParse(_kv.read(_kStateAt) ?? '');
  Map<String, String> get _logsAt => ((jsonDecode(_kv.read(_kLogsAt) ?? '{}') as Map).cast<String, String>());

  /// 올려야 할 것: 'state' 와 날짜들
  Set<String> get _dirty => ((jsonDecode(_kv.read(_kDirty) ?? '[]') as List).cast<String>()).toSet();
  void _setDirty(Set<String> v) => _kv.write(_kDirty, jsonEncode(v.toList()));

  // ───────── 앱이 부르는 것 ─────────

  /// 로컬에서 무언가 바뀌었다. 상태와 [day] 기록을 올린다.
  void changed({String? day}) {
    final now = _clock().toUtc().toIso8601String();
    _kv.write(_kStateAt, now);
    final d = _dirty..add('state');
    if (day != null) {
      d.add(day);
      _kv.write(_kLogsAt, jsonEncode(_logsAt..[day] = now));
    }
    _setDirty(d);
    _kick();
  }

  void queueClaim(String day, int done, int total) {
    _setPending([
      ..._pending,
      {'op': 'claim', 'day': day, 'done': done, 'total': total},
    ]);
    _kick();
  }

  void queueBuy(String itemId, int price, int minLevel) {
    _setPending([
      ..._pending,
      {'op': 'buy', 'item': itemId, 'price': price, 'level': minLevel},
    ]);
    _kick();
  }

  void queueXmas(String day) {
    _setPending([
      ..._pending,
      {'op': 'xmas', 'day': day},
    ]);
    _kick();
  }

  void queueAd(String day) {
    _setPending([
      ..._pending,
      {'op': 'ad', 'day': day},
    ]);
    _kick();
  }

  /// 로그인·앱 시작 때: 서버에서 받아 합치고, 남은 것을 올린다.
  Future<void> start() async {
    pulling.value = true;
    try {
      final snap = await _remote.pull();
      if (_disposed) return;
      _merge(snap);
    } catch (e) {
      debugPrint('sync pull failed: $e');
    } finally {
      if (!_disposed) pulling.value = false;
    }
    await flush();
  }

  /// 쌓인 요청과 바뀐 것을 서버에 올린다. 실패하면 다음 기회에 다시 한다.
  Future<void> flush() {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _flush().whenComplete(() {
      _running = null;
      if (_again && !_disposed) {
        _again = false;
        flush();
      }
    });
  }

  void _kick() {
    if (!_disposed) flush();
  }

  /// 선물 [받기] (supabase/migrations/20261210000000_growth.sql claim_reward_notice).
  /// 바로 서버에 묻는다 (오프라인이면 예외 → 팝업이 다음에 다시 뜬다).
  /// 보낼 요청이 남아 있으면 그 요청을 보낸 뒤의 서버 지갑으로 맞춘다 (먼저 맞추면 아직 안 올린 코인이 사라져 보인다).
  Future<void> claimGift(int id) async {
    final w = await _remote.claimRewardNotice(id);
    if (_disposed) return;
    if (_pending.isEmpty) {
      _s.applyWallet(w);
    } else {
      _kick();
    }
  }

  /// 아침 택배 열기. 선물 [받기]처럼 바로 서버에 묻는다 (오프라인이면 예외 → 상자는 그대로 남는다).
  /// 지갑은 보낼 요청이 없을 때만 서버 값으로 맞춘다 ([claimGift] 와 같은 이유).
  Future<ParcelReply> openParcel(String day) async {
    final r = await _remote.openParcel(day);
    if (_disposed) return r;
    _s.applyParcel(r, day);
    if (_pending.isEmpty) {
      _s.applyWallet(r.wallet);
    } else {
      _kick();
    }
    return r;
  }

  void dispose() {
    _disposed = true;
    pulling.dispose();
  }

  // ───────── 내부 ─────────

  Future<void> _flush() async {
    try {
      // 1) 보상·구매 요청을 순서대로
      Wallet? last;
      while (!_disposed) {
        final ops = _pending;
        if (ops.isEmpty) break;
        final op = ops.first;
        switch (op['op']) {
          case 'claim':
            last = (await _remote.claim(op['day'] as String, op['done'] as int, op['total'] as int)).wallet;
          case 'buy':
            final r = await _remote.buy(op['item'] as String, op['price'] as int, op['level'] as int);
            last = r.wallet;
            // 다른 기기에서 코인을 먼저 써서 서버가 거절하면 이 기기의 구매를 되돌린다.
            // (첫 동기화로 다시 보내는 예전 구매는 되돌리지 않는다)
            if (!r.ok && r.reason != 'already_owned' && op['seed'] != true) _s.revertPurchase(op['item'] as String);
          case 'ad':
            // 다른 기기에서 이미 다 봤으면 서버가 거절한다 → 서버 지갑과 횟수로 맞춘다.
            try {
              final r = await _remote.adReward(op['day'] as String);
              last = r.wallet;
              _s.applyAdCount(op['day'] as String, r.used);
            } on RemoteRejected catch (e) {
              debugPrint('ad reward dropped: $e');
            }
          case 'xmas':
            // 다른 기기에서 이미 받았거나 기간 밖이면 서버 지갑으로 맞춘다 (거절된 요청은 버린다).
            try {
              last = await _remote.xmasBonus(op['day'] as String);
            } on RemoteRejected catch (e) {
              debugPrint('xmas bonus dropped: $e');
            }
        }
        _setPending(_pending..removeAt(0));
      }
      if (_disposed) return;
      if (last != null && _pending.isEmpty) _s.applyWallet(last);

      // 2) 바뀐 상태와 기록
      final dirty = _dirty;
      if (dirty.isEmpty) return;
      if (dirty.contains('state')) {
        await _remote.pushState(
          nickname: _s.profile.name,
          onboarded: _s.onboarded,
          routines: _s.routines.map((e) => e.toJson()).toList(),
          profile: profileForServer(_s.profile.toJson()),
          at: _stateAt ?? _clock().toUtc(),
        );
      }
      final days = dirty.where((d) => d != 'state' && _s.logs.containsKey(d)).toList();
      if (days.isNotEmpty) {
        final at = _logsAt;
        await _remote.pushLogs({
          for (final d in days) d: (data: _s.logs[d]!.toJson(), at: DateTime.tryParse(at[d] ?? '') ?? _clock().toUtc()),
        });
      }
      if (_disposed) return;
      _setDirty(_dirty..removeAll(dirty));
    } catch (e) {
      // 오프라인 등. 요청과 표시는 그대로 두고 다음에 다시 보낸다.
      debugPrint('sync flush failed: $e');
    }
  }

  /// 서버 지갑 값은 올리지 않는다 (서버 함수만 바꾼다).
  static Map<String, dynamic> profileForServer(Map<String, dynamic> p) =>
      Map.of(p)..removeWhere((k, _) => const {'xp', 'totalXp', 'level', 'coins'}.contains(k));

  void _merge(RemoteSnapshot snap) {
    final dirty = _dirty;
    final localAt = _stateAt;

    // 상태: 서버가 첫 설정을 마쳤고, 기기에 고친 적이 없거나 서버가 더 최근이면 서버를 따른다.
    final st = snap.state;
    final serverReady = st != null && st['onboarded'] == true;
    final takeServer =
        serverReady && (localAt == null || !_s.onboarded || (snap.stateAt != null && snap.stateAt!.isAfter(localAt)));
    if (takeServer) {
      _s.applyRemoteState(
        nickname: st['nickname'] as String? ?? '',
        routines: (st['routines'] as List?) ?? const [],
        profile: ((st['profile'] as Map?) ?? const {}).cast<String, dynamic>(),
      );
      if (snap.stateAt != null) _kv.write(_kStateAt, snap.stateAt!.toUtc().toIso8601String());
      dirty.remove('state');
    } else if (_s.onboarded) {
      dirty.add('state');
    }

    // 기록: 날짜마다 나중 것
    final at = _logsAt;
    final taken = <String, Map<String, dynamic>>{};
    snap.logs.forEach((day, v) {
      final mine = DateTime.tryParse(at[day] ?? '');
      if (!_s.logs.containsKey(day) || mine == null || v.at.isAfter(mine)) {
        taken[day] = v.data;
        at[day] = v.at.toUtc().toIso8601String();
        dirty.remove(day);
      }
    });
    for (final day in _s.logs.keys) {
      if (!snap.logs.containsKey(day) && !taken.containsKey(day)) dirty.add(day);
    }
    if (taken.isNotEmpty) _s.applyRemoteLogs(taken);
    _kv.write(_kLogsAt, jsonEncode(at));

    // 산 물건: 양쪽을 합친다
    _s.addOwned(snap.purchases);

    // 서버에 아직 보상·구매 기록이 없는데 이 기기에는 있으면 (동기화 전부터 쓰던 기기)
    // 기록을 다시 보내 서버 지갑을 만든다. 같은 날짜·같은 물건은 서버가 한 번만 받는다.
    // 같은 날은 보상을 먼저 받고 산 것으로 본다.
    final seed = <({String at, Map<String, dynamic> op})>[];
    if (!snap.hasGrants && snap.purchases.isEmpty && _pending.isEmpty) {
      for (final l in _s.logs.values.where((l) => l.rewarded)) {
        seed.add((
          at: '${l.date} 0',
          op: {'op': 'claim', 'day': l.date, 'done': l.done, 'total': l.total, 'seed': true},
        ));
      }
      for (final id in _s.profile.owned) {
        final item = _s.itemById(id);
        if (item == null) continue;
        seed.add((
          at: '${_s.profile.acquired[id] ?? '9999'} 1',
          op: {'op': 'buy', 'item': id, 'price': item.price, 'level': item.level, 'seed': true},
        ));
      }
      seed.sort((a, b) => a.at.compareTo(b.at));
    }
    if (seed.isNotEmpty) {
      _setPending([for (final s in seed) s.op]);
    } else if (snap.wallet != null && _pending.isEmpty) {
      _s.applyWallet(snap.wallet!);
    }
    _setDirty(dirty);
  }
}
