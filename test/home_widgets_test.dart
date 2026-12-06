import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sari/data/home_widgets.dart';
import 'package:haru_sari/data/models.dart';
import 'package:haru_sari/data/store.dart';

void main() {
  test('위젯 값: 날짜·남은 개수·다 했을 때 문구', () {
    final now = DateTime(2026, 11, 11, 9); // 수요일
    final s = AppState(MemoryKeyValue(), clock: () => now, initialName: '민');
    Routine r(String id, {Set<int>? days}) => Routine(id: id, name: id, emoji: '✨', weekdays: days);
    s.finishOnboarding(minimi: const Minimi(), picked: [r('a'), r('b'), r('weekend', days: {6, 7})]);

    var w = HomeWidgets.snapshot(s);
    expect(w['date'], '2026-11-11');
    expect((w['done'], w['total'], w['name']), (0, 2, '민'));
    expect(w['line'], '오늘도 작은 것부터 시작해요');
    expect(DateTime.fromMillisecondsSinceEpoch(w['xmasStart']! as int, isUtc: true), DateTime.utc(2026, 12, 9, 15));
    expect(DateTime.fromMillisecondsSinceEpoch(w['xmasEnd']! as int, isUtc: true), DateTime.utc(2027, 1, 10, 15));

    s.toggle('a');
    w = HomeWidgets.snapshot(s);
    expect((w['done'], w['line']), (1, '1개 남았어요'));

    s.toggle('b');
    expect(HomeWidgets.snapshot(s)['line'], '오늘 하루 다 살아냈어요!');
  });
}
