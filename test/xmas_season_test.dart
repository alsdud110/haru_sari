import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sari/data/catalog.dart';
import 'package:haru_sari/data/models.dart';
import 'package:haru_sari/data/season.dart';
import 'package:haru_sari/data/store.dart';

import 'room/manifest_test.dart' show loadManifest;

final manifest = loadManifest();

/// 한국 시간 → UTC
DateTime kst(int y, int m, int d, [int h = 0, int min = 0]) => DateTime.utc(y, m, d, h - 9, min);

void main() {
  group('판매 기간 (한국 시간)', () {
    test('12/10 00:00 에 열리고 1/10 23:59 까지, 1/11 00:00 에 닫힌다', () {
      expect(XmasSeason.isOn(kst(2026, 12, 9, 23, 59)), isFalse);
      expect(XmasSeason.isOn(kst(2026, 12, 10)), isTrue);
      expect(XmasSeason.isOn(kst(2027, 1, 10, 23, 59)), isTrue);
      expect(XmasSeason.isOn(kst(2027, 1, 11)), isFalse);
    });

    test('남은 날과 마감 알림 (3일 전부터)', () {
      expect(XmasSeason.daysLeft(kst(2026, 12, 10)), 31);
      expect(XmasSeason.dDay(kst(2027, 1, 7, 8)), 'D-3');
      expect(XmasSeason.isLastCall(kst(2027, 1, 6, 23)), isFalse);
      expect(XmasSeason.isLastCall(kst(2027, 1, 7)), isTrue);
      expect(XmasSeason.dDay(kst(2027, 1, 10, 22)), '오늘 마감');
    });
  });

  test('한정템 레벨은 1~5 (레벨 5면 전부 산다), 방·미니미 21종씩', () {
    expect(xmasItems.map((i) => i.level).toSet(), {1, 2, 3, 4, 5});
    expect(xmasItems.where((i) => i.isFurniture).length, 21);
    expect(xmasItems.where((i) => !i.isFurniture).length, 21);
  });

  test('서버 SQL 의 크리스마스 목록이 카탈로그와 같다', () {
    final sql = File('supabase/migrations/20261201000000_xmas_season.sql').readAsStringSync();
    final body = sql.substring(sql.indexOf('in ('), sql.indexOf(');', sql.indexOf('in (')));
    final ids = RegExp(r"'([a-z_]+)'").allMatches(body).map((m) => m[1]).toSet();
    expect(ids, xmasItems.map((i) => i.id).toSet());
    expect(sql, contains("'2026-12-10 00:00+09'"));
    expect(sql, contains('coins + ${XmasSeason.bonusCoins}'));
  });

  group('상점과 출석', () {
    late DateTime now;
    late AppState s;
    final tree = itemById('decor_xmas_tree')!; // Lv5, 120

    setUp(() {
      now = kst(2026, 12, 9, 12);
      s = AppState(MemoryKeyValue(), clock: () => now, manifest: manifest);
      s.finishOnboarding(
        minimi: const Minimi(),
        picked: [Routine(id: 'a', name: 'a', emoji: '✨'), Routine(id: 'b', name: 'b', emoji: '✨')],
      );
      s.profile
        ..level = 5
        ..coins = 500;
    });

    test('기간 밖에는 살 수 없고, 기간 안에는 산다. 산 것은 기간이 끝나도 남는다', () {
      expect(s.buy(tree), BuyResult.notForSale);
      now = kst(2026, 12, 10, 9);
      expect(s.buy(tree), isNot(BuyResult.notForSale));
      expect(s.profile.owned, contains(tree.id));
      now = kst(2027, 1, 11, 9);
      expect(s.canBuy(tree), BuyResult.alreadyOwned);
      expect(s.canBuy(itemById('fireplace')!), BuyResult.notForSale);
      expect(s.canBuy(itemById('rug_round')!), isNot(BuyResult.notForSale)); // 일반 아이템은 그대로
    });

    test('출석: 기간 중 루틴을 하나라도 체크한 날 하루 한 번 20코인', () {
      s.toggle('a');
      expect(s.takeXmasBonus(), isFalse, reason: '기간 전');
      now = kst(2026, 12, 10, 9);
      final before = s.profile.coins;
      s.toggle('b');
      expect(s.takeXmasBonus(), isTrue);
      expect(s.takeXmasBonus(), isFalse, reason: '한 번만 꺼낸다');
      s.toggle('b'); // 풀었다가
      s.toggle('b'); // 다시 체크해도
      expect(s.takeXmasBonus(), isFalse);
      expect(s.profile.coins - before, greaterThanOrEqualTo(XmasSeason.bonusCoins));
      expect(s.profile.xmasDays, {s.todayKey});
      now = kst(2026, 12, 11, 9);
      s.toggle('a');
      expect(s.takeXmasBonus(), isTrue);
      expect(s.profile.xmasDays.length, 2);
    });

    test('기간 중 가입: 가입한 날은 안내 없음(선물 팝업만), 시작 안내는 끝까지 안 뜨고 마감 알림만 뜬다', () {
      var t = kst(2026, 12, 16, 15);
      final n = AppState(MemoryKeyValue(), clock: () => t, manifest: manifest)
        ..finishOnboarding(minimi: const Minimi(), picked: [Routine(id: 'a', name: 'a', emoji: '✨')]);
      expect(n.isSignupDay, isTrue);
      expect(n.xmasNotice, isNull);
      t = kst(2026, 12, 17, 9);
      expect(n.isSignupDay, isFalse);
      expect(n.xmasNotice, isNull);
      t = kst(2027, 1, 7, 9);
      expect(n.xmasNotice, 'xmas_last');
    });

    test('안내: 시작 안내 한 번, 마감 3일 전부터 마감 알림 한 번', () {
      s.markNotice('xmas_soon3');
      expect(s.xmasNotice, isNull);
      now = kst(2026, 12, 10, 9);
      expect(s.xmasNotice, 'xmas_open');
      s.markNotice('xmas_open');
      expect(s.xmasNotice, isNull);
      now = kst(2027, 1, 7, 9);
      expect(s.xmasNotice, 'xmas_last');
      s.markNotice('xmas_last');
      expect(s.xmasNotice, isNull);
      now = kst(2027, 1, 11);
      expect(s.xmasNotice, isNull);
    });

    test('사전 알림: 12/3 에 7일 전, 12/5 에 5일 전, 12/7 에 3일 전 한 번씩. 늦게 켜면 3일 전 것만', () {
      now = kst(2026, 12, 2, 23);
      expect(s.xmasNotice, isNull);
      now = kst(2026, 12, 3, 9);
      expect(s.xmasNotice, 'xmas_soon7');
      expect(XmasSeason.daysToStart(now), 7);
      s.markNotice('xmas_soon7');
      now = kst(2026, 12, 4, 23);
      expect(s.xmasNotice, isNull);
      now = kst(2026, 12, 5, 9);
      expect(s.xmasNotice, 'xmas_soon5');
      expect(XmasSeason.daysToStart(now), 5);
      s.markNotice('xmas_soon5');
      now = kst(2026, 12, 6, 9);
      expect(s.xmasNotice, isNull);
      now = kst(2026, 12, 7, 9);
      expect(s.xmasNotice, 'xmas_soon3');
      s.markNotice('xmas_soon3');
      now = kst(2026, 12, 9, 23, 59);
      expect(s.xmasNotice, isNull);
      now = kst(2026, 12, 10, 9);
      expect(s.xmasNotice, 'xmas_open');

      var lateNow = kst(2026, 12, 8, 9);
      final late = AppState(MemoryKeyValue(), clock: () => lateNow, manifest: manifest)
        ..finishOnboarding(minimi: const Minimi(), picked: [Routine(id: 'a', name: 'a', emoji: '✨')]);
      expect(late.xmasNotice, isNull, reason: '가입한 날은 띄우지 않는다');
      lateNow = kst(2026, 12, 9, 9);
      expect(late.xmasNotice, 'xmas_soon3');
      late.markNotice('xmas_soon3');
      expect(late.xmasNotice, isNull);
    });

    test('기간 막바지에 처음 켜면 마감 알림만 뜬다', () {
      now = kst(2027, 1, 9, 9);
      expect(s.xmasNotice, 'xmas_last');
      s.markNotice('xmas_last');
      expect(s.xmasNotice, isNull);
    });

    test('본 안내와 출석한 날은 저장된다', () async {
      final kv = MemoryKeyValue();
      now = kst(2026, 12, 10, 9);
      final a = AppState(kv, clock: () => now, manifest: manifest)
        ..finishOnboarding(minimi: const Minimi(), picked: [Routine(id: 'a', name: 'a', emoji: '✨')]);
      a.toggle('a');
      a.markNotice('xmas_open');
      await Future<void>.delayed(Duration.zero);
      final b = AppState(kv, clock: () => now, manifest: manifest);
      expect(b.profile.xmasDays, {a.todayKey});
      expect(b.profile.notices, {'xmas_open'});
    });
  });
}
