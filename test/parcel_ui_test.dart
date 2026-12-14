import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sari/app.dart';
import 'package:haru_sari/data/models.dart';
import 'package:haru_sari/data/parcel.dart';
import 'package:haru_sari/data/store.dart';
import 'package:haru_sari/data/sync.dart';
import 'package:haru_sari/theme/tokens.dart' show buildTheme;
import 'package:haru_sari/ui/parcel.dart';

import 'store_test.dart' show FakeReminders;
import 'sync_test.dart' show FakeServer, manifest;

/// 아침 택배 화면: 오늘 탭 한 줄 → 여는 팝업 → 결과. 가입한 날은 예고 한 줄만.
void main() {
  late DateTime now;

  Future<AppState> pump(WidgetTester tester, FakeServer server, {required bool joinedToday }) async {
    final kv = MemoryKeyValue();
    now = DateTime(2026, 12, 13, 9);
    final s = AppState(kv, clock: () => now, manifest: manifest, reminders: FakeReminders());
    s.sync = SyncEngine(s, server, kv, clock: () => now);
    s.finishOnboarding(name: '민', minimi: const Minimi(), picked: [Routine(id: 'a', name: 'a', emoji: '✨')]);
    s.todayLog;
    if (!joinedToday) now = DateTime(2026, 12, 14, 7);
    await tester.pumpWidget(
      AppScope(
        state: s,
        child: MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(body: Center(child: ParcelEntry())),
        ),
      ),
    );
    return s;
  }

  Future<void> wait(WidgetTester tester, Duration d) async {
    for (var t = Duration.zero; t < d; t += const Duration(milliseconds: 100)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('상자가 왔으면 한 줄이 보이고, 누르면 열어서 코인을 보여 준다', (tester) async {
    final server = FakeServer()..parcelCoins = 20;
    final s = await pump(tester, server, joinedToday: false);
    expect(find.byKey(const Key('parcel-entry')), findsOneWidget);

    await tester.tap(find.byKey(const Key('parcel-entry')));
    await wait(tester, const Duration(seconds: 2));
    expect(find.byKey(const Key('parcel-result')), findsOneWidget);
    expect(find.text('+20 코인'), findsOneWidget);
    expect(s.profile.coins, 20);

    await tester.tap(find.byKey(const Key('parcel-ok')));
    await wait(tester, const Duration(seconds: 1));
    expect(find.byKey(const Key('parcel-dialog')), findsNothing);
    expect(find.byKey(const Key('parcel-entry')), findsNothing, reason: '오늘 상자는 열었다');
  });

  testWidgets('아이템이 나오면 [지금 놓기]로 방에 들인다', (tester) async {
    final server = FakeServer()..parcelItem = 'plant_small';
    final s = await pump(tester, server, joinedToday: false);
    await tester.tap(find.byKey(const Key('parcel-entry')));
    await wait(tester, const Duration(seconds: 2));
    expect(find.textContaining('작은 화분'), findsOneWidget);
    await tester.tap(find.byKey(const Key('parcel-use')));
    await wait(tester, const Duration(seconds: 2));
    expect(s.isInUse(s.itemById('plant_small')!), isTrue);
  });

  testWidgets('서버에 닿지 않으면 팝업을 닫고 상자는 남는다', (tester) async {
    final server = FakeServer();
    final s = await pump(tester, server, joinedToday: false);
    server.offline = true;
    await tester.tap(find.byKey(const Key('parcel-entry')));
    await wait(tester, const Duration(seconds: 2));
    expect(find.byKey(const Key('parcel-dialog')), findsNothing);
    expect(s.parcelView, ParcelView.ready);
    await wait(tester, const Duration(seconds: 3)); // 스낵바가 사라질 때까지
  });

  testWidgets('가입한 날: 팝업 없이 "내일 아침, 첫 택배가 와요" 한 줄만', (tester) async {
    final s = await pump(tester, FakeServer(), joinedToday: true);
    expect(find.byKey(const Key('parcel-first-day')), findsOneWidget);
    expect(find.byKey(const Key('parcel-entry')), findsNothing);
    await wait(tester, const Duration(seconds: 3));
    expect(find.byType(AlertDialog), findsNothing);
    expect(s.parcelView, ParcelView.firstDay);
  });
}
