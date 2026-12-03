import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:haru_sari/app.dart';
import 'package:haru_sari/data/auth.dart';
import 'package:haru_sari/data/models.dart';
import 'package:haru_sari/data/reminders.dart';
import 'package:haru_sari/data/store.dart';
import 'package:haru_sari/ui/ambience.dart';
import 'package:haru_sari/ui/room/room_painter.dart' show MinimiView;
import 'package:haru_sari/ui/widgets.dart' show ProgressRing;

import 'room/manifest_test.dart' show loadManifest;

void main() {
  test('하루의 때: 6시 아침, 11시 낮, 17시 저녁, 20시부터 새벽 6시 전까지 밤', () {
    DayPhase at(int h) => DayPhase.of(DateTime(2026, 12, 10, h));
    expect(
      [at(5), at(6), at(10), at(11), at(16), at(17), at(19), at(20), at(0)],
      [
        DayPhase.night,
        DayPhase.morning,
        DayPhase.morning,
        DayPhase.day,
        DayPhase.day,
        DayPhase.evening,
        DayPhase.evening,
        DayPhase.night,
        DayPhase.night,
      ],
    );
  });

  testWidgets('오늘 화면의 미니미는 달성률 링 바로 위 가운데에 선다', (t) async {
    await initializeDateFormatting('ko_KR');
    DateTime clock() => DateTime(2026, 11, 11, 9);
    final kv = MemoryKeyValue();
    final auth = DeviceAuthService(kv);
    await auth.signIn(SocialProvider.kakao);
    final manifest = loadManifest();
    AppState(PrefixedKeyValue(kv, userPrefix(auth.current!.uid)), clock: clock, manifest: manifest).finishOnboarding(
      name: '하루',
      minimi: const Minimi(),
      picked: [Routine(id: 'a', name: '일어나기', emoji: '✨')],
    );
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(HaruSariApp(kv: kv, auth: auth, reminders: NoReminders(), clock: clock, manifest: manifest));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('하루의 오늘'), findsOneWidget);
    final buddy = t.getCenter(find.byType(MinimiView).first);
    final ring = t.getCenter(find.byType(ProgressRing));
    expect((buddy.dx - ring.dx).abs(), lessThan(1));
    expect(buddy.dy, lessThan(ring.dy));
    await t.pumpWidget(const SizedBox()); // 미니미 시계를 멈춘다
  });
}
