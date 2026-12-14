import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sari/data/catalog.dart';
import 'package:haru_sari/data/models.dart';
import 'package:haru_sari/data/parcel.dart';
import 'package:haru_sari/data/reminders.dart';
import 'package:haru_sari/data/store.dart';
import 'package:haru_sari/data/sync.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'store_test.dart' show FakeReminders;
import 'sync_test.dart' show FakeServer, manifest;

void main() {
  group('ParcelRules.viewOf', () {
    ParcelView view(DateTime now, {String? opened, List<String> days = const ['2026-12-01'], String? held}) =>
        ParcelRules.viewOf(now: now, todayKey: dateKey(now), parcelDay: opened, days: days, heldDay: held);

    test('기존 사용자: 새벽 5시가 지나면 상자가 와 있다', () {
      expect(view(DateTime(2026, 12, 14, 4, 59)), ParcelView.none);
      expect(view(DateTime(2026, 12, 14, 5)), ParcelView.ready);
      expect(view(DateTime(2026, 12, 14, 23)), ParcelView.ready);
    });

    test('오늘 열었으면 내일 아침까지 없다. 며칠 안 와도 상자는 하나만 기다린다', () {
      expect(view(DateTime(2026, 12, 14, 9), opened: '2026-12-14'), ParcelView.opened);
      expect(view(DateTime(2026, 12, 15, 9), opened: '2026-12-14'), ParcelView.ready);
      expect(view(DateTime(2026, 12, 20, 9), opened: '2026-12-14'), ParcelView.ready);
    });

    test('가입한 날(기록이 오늘 것뿐이거나 없음)에는 예고만', () {
      expect(view(DateTime(2026, 12, 14, 9), days: const []), ParcelView.firstDay);
      expect(view(DateTime(2026, 12, 14, 9), days: const ['2026-12-14']), ParcelView.firstDay);
      expect(view(DateTime(2026, 12, 14, 3), days: const ['2026-12-14']), ParcelView.firstDay);
    });

    test('서버가 아직 이르다고 한 날은 예고로 돌아간다', () {
      expect(view(DateTime(2026, 12, 14, 9), held: '2026-12-14'), ParcelView.firstDay);
      expect(view(DateTime(2026, 12, 15, 9), held: '2026-12-14'), ParcelView.ready);
    });
  });

  group('parcel_items (마이그레이션) ↔ 앱 카탈로그', () {
    final sql = File('supabase/migrations/20261214000000_morning_parcel.sql').readAsStringSync();
    final rows = {
      for (final m in RegExp(r"^\s*\('([a-z0-9_]+)', (\d+)\),?$", multiLine: true).allMatches(sql))
        m.group(1)!: int.parse(m.group(2)!),
    };

    test('목록의 아이템은 모두 카탈로그에 있고, 가격 1~60, 크리스마스 한정이 아니며, 레벨이 같다', () {
      expect(rows, isNotEmpty);
      for (final MapEntry(key: id, value: level) in rows.entries) {
        final item = itemById(id);
        expect(item, isNotNull, reason: id);
        expect(item!.price, inInclusiveRange(1, 60), reason: id);
        expect(isXmasItem(item), isFalse, reason: id);
        expect(level, item.level, reason: id);
      }
    });

    test('카탈로그의 가격 1~60 일반 아이템이 빠짐없이 들어 있다 (상점에 새 아이템을 넣으면 SQL도 고친다)', () {
      final want = {
        for (final i in shopCatalog)
          if (i.price > 0 && i.price <= 60 && !isXmasItem(i)) i.id,
      };
      expect(rows.keys.toSet(), want);
    });
  });

  group('상자 열기 (동기화)', () {
    var now = DateTime(2026, 12, 13, 9);

    ({AppState s, SyncEngine sync}) device(FakeServer server, {FakeReminders? reminders}) {
      final kv = MemoryKeyValue();
      final s = AppState(kv, clock: () => now, manifest: manifest, reminders: reminders ?? FakeReminders());
      final sync = SyncEngine(s, server, kv, clock: () => now);
      s.sync = sync;
      return (s: s, sync: sync);
    }

    /// 어제 가입해서 오늘 아침을 맞은 사용자
    Future<({AppState s, SyncEngine sync})> yesterdayUser(FakeServer server, {FakeReminders? reminders}) async {
      now = DateTime(2026, 12, 13, 9);
      final d = device(server, reminders: reminders);
      await d.sync.start();
      d.s.finishOnboarding(name: '민', minimi: const Minimi(), picked: [Routine(id: 'a', name: 'a', emoji: '✨')]);
      d.s.todayLog; // 가입한 날 기록
      expect(d.s.parcelView, ParcelView.firstDay);
      now = DateTime(2026, 12, 14, 7);
      return d;
    }

    test('코인 상자: 지갑이 서버 값으로 맞고, 오늘은 더 없다', () async {
      final server = FakeServer()..parcelCoins = 18;
      final d = await yesterdayUser(server);
      expect(d.s.parcelView, ParcelView.ready);

      final r = await d.sync.openParcel(d.s.todayKey);
      expect(r.status, ParcelStatus.opened);
      expect(r.coins, 18);
      expect(d.s.profile.coins, server.coins);
      expect(d.s.profile.parcelDay, '2026-12-14');
      expect(d.s.parcelView, ParcelView.opened);

      // 다시 열어도 한 번만
      final again = await d.sync.openParcel(d.s.todayKey);
      expect(again.status, ParcelStatus.again);
      expect(server.coins, 18);

      // 다음 날 아침 다시 온다
      now = DateTime(2026, 12, 15, 6);
      expect(d.s.parcelView, ParcelView.ready);
    });

    test('아이템 상자: 보관함에 들어오고, 놓기는 고를 수 있다', () async {
      final server = FakeServer()..parcelItem = 'plant_small';
      final d = await yesterdayUser(server);
      final r = await d.sync.openParcel(d.s.todayKey);
      expect(r.itemId, 'plant_small');
      expect(d.s.profile.owned, contains('plant_small'));
      expect(d.s.profile.acquired['plant_small'], '2026-12-14');
      final item = itemById('plant_small')!;
      expect(d.s.isInUse(item), isFalse);
      expect(d.s.use(item), isTrue);
      expect(d.s.isInUse(item), isTrue);
    });

    test('서버가 아직 이르다고 하면 상자를 열지 않고 예고로 돌아간다', () async {
      final server = FakeServer()..joinedDay = '2026-12-14';
      final d = await yesterdayUser(server);
      final r = await d.sync.openParcel(d.s.todayKey);
      expect(r.status, ParcelStatus.tooEarly);
      expect(d.s.profile.parcelDay, isNull);
      expect(d.s.parcelView, ParcelView.firstDay);
    });

    test('오프라인이면 예외, 상자는 그대로 남는다', () async {
      final server = FakeServer();
      final d = await yesterdayUser(server);
      server.offline = true;
      await expectLater(d.sync.openParcel(d.s.todayKey), throwsA(anything));
      expect(d.s.parcelView, ParcelView.ready);
    });

    test('택배 알림을 켰으면 연 뒤 알림을 다시 건다 (오늘 것은 건너뛰게)', () async {
      final rem = FakeReminders();
      final server = FakeServer();
      final d = await yesterdayUser(server, reminders: rem);
      d.s.updateAlarms(d.s.profile.alarms..parcel = true);
      await d.s.syncReminders();
      expect(rem.lastParcelOpenedToday, isFalse);
      await d.sync.openParcel(d.s.todayKey);
      await d.s.syncReminders();
      expect(rem.lastParcelOpenedToday, isTrue);
      expect(rem.lastSettings?.parcel, isTrue);
    });
  });

  group('아침 택배 알림 시각', () {
    tzdata.initializeTimeZones();
    final seoul = tz.getLocation('Asia/Seoul');
    tz.TZDateTime at(int d, int h) => tz.TZDateTime(seoul, 2026, 12, d, h);

    test('아직 안 열었으면 다음 8시, 매일 반복', () {
      final s = parcelSlot(at(14, 6), openedToday: false);
      expect(s.at, at(14, 8));
      expect(s.daily, isTrue);
    });

    test('8시 전에 이미 열었으면 오늘은 건너뛰고 내일 8시 한 번', () {
      final s = parcelSlot(at(14, 6), openedToday: true);
      expect(s.at, at(15, 8));
      expect(s.daily, isFalse);
    });

    test('8시가 지났으면 내일 8시부터 매일', () {
      final s = parcelSlot(at(14, 9), openedToday: true);
      expect(s.at, at(15, 8));
      expect(s.daily, isTrue);
    });
  });

  test('알림 설정 저장: 택배 알림은 켰을 때만 남고, 예전 값은 꺼짐으로 읽는다', () {
    expect(AlarmSettings.fromJson(const {}).parcel, isFalse);
    final on = AlarmSettings(parcel: true);
    expect(AlarmSettings.fromJson(on.toJson()).parcel, isTrue);
    expect(AlarmSettings().toJson().containsKey('parcel'), isFalse);
    final p = Profile()..parcelDay = '2026-12-14';
    expect(Profile.fromJson(p.toJson()).parcelDay, '2026-12-14');
  });
}
