import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sari/app.dart';
import 'package:haru_sari/data/store.dart';
import 'package:haru_sari/data/sync.dart';
import 'package:haru_sari/theme/tokens.dart' show buildTheme;
import 'package:haru_sari/ui/reward_notice.dart';

import 'sync_test.dart' show FakeServer;

/// 서버가 만들어 둔 선물 (supabase/migrations/20261210000000_growth.sql):
/// 켜면 팝업, [받기]를 눌러야 코인이 들어오고, 안 받으면 다음에 다시 뜬다.
void main() {
  const xmas = RewardNotice(id: 1, title: '크리스마스 선물이 도착했어요!', body: '보태 쓰세요', coins: 100);
  const relevel = RewardNotice(id: 2, title: '레벨이 올랐어요!', body: 'Lv 3 → Lv 5', coins: 40);

  Future<AppState> open(WidgetTester tester, FakeServer server) async {
    final kv = MemoryKeyValue();
    final s = AppState(kv, clock: () => DateTime(2026, 12, 10, 9));
    s.sync = SyncEngine(s, server, kv, clock: () => DateTime(2026, 12, 10, 9));
    await tester.pumpWidget(
      AppScope(
        state: s,
        child: MaterialApp(theme: buildTheme(), home: const RewardNoticePrompt(child: Scaffold(body: SizedBox()))),
      ),
    );
    return s;
  }

  Future<void> wait(WidgetTester tester, Duration d) async {
    for (var t = Duration.zero; t < d; t += const Duration(milliseconds: 100)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('[받기]를 눌러야 코인이 들어오고, 받은 선물은 다시 뜨지 않는다', (tester) async {
    final server = FakeServer()..notices.addAll(const [xmas, relevel]);
    final s = await open(tester, server);
    await wait(tester, const Duration(seconds: 2));
    expect(find.text('크리스마스 선물이 도착했어요!'), findsOneWidget);
    expect((server.coins, s.profile.coins), (0, 0), reason: '팝업만으로는 들어오지 않는다');

    await tester.tap(find.byKey(const Key('reward-notice-take')));
    await wait(tester, const Duration(seconds: 1));
    expect((server.coins, s.profile.coins), (100, 100));
    expect(find.text('레벨이 올랐어요!'), findsOneWidget);

    await tester.tap(find.byKey(const Key('reward-notice-take')));
    await wait(tester, const Duration(seconds: 2));
    expect((server.coins, s.profile.coins), (140, 140));
    expect(find.byKey(const Key('reward-notice')), findsNothing);
    expect(server.claimedNotices, [1, 2]);
  });

  testWidgets('[나중에]로 닫으면 코인이 들어오지 않고, 다음에 켤 때 다시 뜬다', (tester) async {
    final server = FakeServer()..notices.add(xmas);
    final s = await open(tester, server);
    await wait(tester, const Duration(seconds: 2));
    await tester.tap(find.byKey(const Key('reward-notice-later')));
    await wait(tester, const Duration(seconds: 1));
    expect((server.coins, s.profile.coins), (0, 0));
    expect(server.claimedNotices, isEmpty);
  });

  test('같은 선물을 두 번 받을 수 없다 (서버가 한 번만 넣는다)', () async {
    final server = FakeServer()..notices.add(xmas);
    await server.claimRewardNotice(1);
    await server.claimRewardNotice(1);
    expect(server.coins, 100);
    expect(() => server.claimRewardNotice(99), throwsA(isA<RemoteRejected>()));
  });

  testWidgets('받는 순간 서버에 닿지 않으면 안내하고, 선물은 남는다', (tester) async {
    final server = FakeServer()..notices.add(xmas);
    final s = await open(tester, server);
    await wait(tester, const Duration(seconds: 2));
    server.offline = true;
    await tester.tap(find.byKey(const Key('reward-notice-take')));
    await wait(tester, const Duration(milliseconds: 500));
    expect(find.byKey(const Key('reward-notice')), findsNothing);
    expect(find.textContaining('지금은 받을 수 없어요'), findsOneWidget);
    expect(s.profile.coins, 0);
    expect(server.claimedNotices, isEmpty);
    await wait(tester, const Duration(seconds: 3)); // 스낵바가 내려간다
  });

  testWidgets('선물이 없으면 아무것도 띄우지 않는다', (tester) async {
    await open(tester, FakeServer());
    await wait(tester, const Duration(seconds: 4));
    expect(find.byKey(const Key('reward-notice')), findsNothing);
  });
}
