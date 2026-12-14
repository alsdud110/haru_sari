import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sari/data/models.dart';
import 'package:haru_sari/data/store.dart';
import 'package:haru_sari/room/registry.dart' show MinimiFacing;
import 'package:haru_sari/ui/room/minimi_cheer.dart';

import 'manifest_test.dart' show loadManifest;

void main() {
  test('루틴을 끝낼 때만 미니미가 기뻐할 횟수가 는다 (해제·없는 루틴은 그대로)', () {
    final s = AppState(MemoryKeyValue(), clock: () => DateTime(2026, 12, 14, 9), manifest: loadManifest());
    s.finishOnboarding(minimi: s.profile.minimi, picked: [Routine(id: 'r1', name: '물 마시기', emoji: '💧')]);
    expect(s.cheers, 0);
    s.toggle('r1');
    expect(s.cheers, 1);
    s.toggle('r1'); // 해제
    expect(s.cheers, 1);
    s.toggle('nope');
    expect(s.cheers, 1);
    s.completeMany(['r1']);
    expect(s.cheers, 2);
    s.completeMany(['r1']); // 이미 끝낸 것
    expect(s.cheers, 2);
  });

  test('기뻐하는 모습 다섯 가지: 말풍선이 모두 다르고, 끝나면 제자리로 돌아온다', () {
    expect(Cheer.values.length, 5);
    expect(Cheer.values.map((c) => c.bubble).toSet().length, 5);
    for (final c in Cheer.values) {
      final (sway, up) = c.motion(1);
      expect(sway.abs(), lessThan(0.01), reason: c.name);
      expect(up.abs(), lessThan(0.01), reason: c.name);
      expect(c.facing(1) ?? MinimiFacing.front, MinimiFacing.front, reason: c.name);
    }
  });

  test('빙글: 오른쪽과 왼쪽을 한 번씩 본다', () {
    final seen = {for (var i = 0; i < 100; i++) Cheer.spin.facing(i / 100)};
    expect(seen, containsAll([MinimiFacing.front, MinimiFacing.sideRight, MinimiFacing.sideLeft]));
  });
}
