import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sari/ui/text_motion.dart';

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));

void main() {
  testWidgets('숫자 세기: 0에서 시작해 끝 값에서 멈춘다', (t) async {
    await t.pumpWidget(_app(CountUp(value: 20, from: 0, format: (n) => '+$n 코인')));
    expect(find.text('+0 코인'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.text('+20 코인'), findsOneWidget);
  });

  testWidgets('형광펜: 고른 낱말마다 한 번씩, 나머지 글은 그대로 읽힌다', (t) async {
    await t.pumpWidget(_app(const MarkerText('레벨 5만 되면 전부, 12월 10일까지', marks: ['레벨 5', '12월 10일'])));
    await t.pumpAndSettle();
    expect(find.byType(CustomPaint).evaluate().where((e) => (e.widget as CustomPaint).painter != null), hasLength(2));
    expect(find.bySemanticsLabel('레벨 5만 되면 전부, 12월 10일까지'), findsOneWidget);
  });

  testWidgets('타자기·글자 튀어오르기: 끝나면 원문 그대로 찾을 수 있다', (t) async {
    await t.pumpWidget(_app(const Column(children: [Typewriter('뭐라고 불러드릴까요?'), SplitLetters('레벨 업!')])));
    await t.pumpAndSettle();
    expect(find.text('뭐라고 불러드릴까요?'), findsOneWidget);
    expect(find.text('레벨 업!'), findsOneWidget);
  });

  testWidgets('문장 돌리기: 시간이 지나면 다음 문장, 끝나면 처음으로', (t) async {
    await t.pumpWidget(_app(WordRotator(lines: const ['하나', '둘'], every: const Duration(seconds: 1), builder: Text.new)));
    expect(find.text('하나'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(find.text('둘'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(find.text('하나'), findsOneWidget);
  });
}
