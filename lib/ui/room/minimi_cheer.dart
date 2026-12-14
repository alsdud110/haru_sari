// 미니미가 기뻐하는 모습 (내 방·오늘 화면이 같이 쓴다)과 머리 위 말풍선.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../room/palette.dart';
import '../../room/registry.dart' show MinimiFacing;

/// 머리 위 말풍선
enum MinimiBubble {
  heart,
  note,
  star,
  smile,
  wow,
  dots;

  /// 꼬리까지 포함한 크기 (px, 1배)
  static const size = Size(22, 25);
}

/// 기뻐하는 모습 (톡 치거나 루틴을 끝내면 이 중 하나가 랜덤으로, 같은 게 연달아 나오지 않게)
enum Cheer {
  /// 하트 + 두 번 폴짝
  hearts(MinimiBubble.heart),

  /// 음표 + 좌우로 흔들흔들
  dance(MinimiBubble.note),

  /// 반짝 + 높이 한 번 점프
  bigJump(MinimiBubble.star),

  /// 웃음 + 제자리에서 한 바퀴 빙글
  spin(MinimiBubble.smile),

  /// 느낌표 + 깜짝 놀라 톡 튀기
  surprise(MinimiBubble.wow);

  const Cheer(this.bubble);
  final MinimiBubble bubble;

  /// 다음에 보여 줄 모습: 방금 것([this])만 빼고 랜덤
  Cheer next(math.Random rnd) {
    final others = Cheer.values.where((c) => c != this).toList();
    return others[rnd.nextInt(others.length)];
  }

  /// 진행도 [t](0~1)일 때 (좌우 흔들림 px, 뜨는 높이 px)
  (double, double) motion(double t) => switch (this) {
    hearts => (0, (math.sin(t * math.pi * 2)).abs() * 10),
    dance => (math.sin(t * math.pi * 4) * 3, (math.sin(t * math.pi * 4)).abs() * 2),
    bigJump => (0, math.sin(t * math.pi) * 18),
    spin => (0, math.sin(t * math.pi) * 4),
    surprise => (0, t < 0.3 ? math.sin(t / 0.3 * math.pi) * 7 : 0),
  };

  /// 빙글 돌 때 보는 방향 (정면 → 오른쪽 → 정면 → 왼쪽 → 정면)
  MinimiFacing? facing(double t) => this != spin
      ? null
      : switch ((t * 5).floor()) {
          1 => MinimiFacing.sideRight,
          3 => MinimiFacing.sideLeft,
          _ => MinimiFacing.front,
        };
}

Paint _pp(int rgb) => Paint()
  ..color = Color(0xFF000000 | rgb)
  ..isAntiAlias = false;

// 말풍선 아이콘 (7×6 픽셀)
const _icons = {
  MinimiBubble.heart: ['.##.##.', '#######', '#######', '.#####.', '..###..', '...#...'],
  MinimiBubble.note: ['...###.', '...#..#', '...#...', '.###...', '####...', '.##....'],
  MinimiBubble.star: ['...#...', '..###..', '#######', '.#####.', '.##.##.', '#.....#'],
  MinimiBubble.smile: ['.#...#.', '.#...#.', '.......', '#.....#', '.#...#.', '..###..'],
  MinimiBubble.wow: ['...#...', '...#...', '...#...', '...#...', '.......', '...#...'],
  MinimiBubble.dots: ['.......', '.......', '#.#.#..', '.......', '.......', '.......'],
};

/// 말풍선을 [at](왼쪽 위, 테두리 포함)에서부터 그린다. 꼬리는 왼쪽 아래로 나온다.
void drawMinimiBubble(Canvas c, Offset at, MinimiBubble b) {
  const s = 2.0; // 아이콘 한 칸
  const w = 7 * s + 6, h = 6 * s + 6;
  final left = at.dx + 1, top = at.dy + 1;
  final box = Rect.fromLTWH(left, top, w, h);
  c.drawRRect(RRect.fromRectAndRadius(box.inflate(1), const Radius.circular(4)), _pp(PixelPalette.ink[1]));
  c.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(3)), _pp(0xFFFFFF));
  // 꼬리
  c.drawPath(
    Path()..addPolygon([Offset(left + 3, top + h), Offset(left + 9, top + h), Offset(left + 2, top + h + 5)], true),
    _pp(PixelPalette.ink[1]),
  );
  c.drawPath(
    Path()
      ..addPolygon([Offset(left + 4, top + h - 1), Offset(left + 8, top + h - 1), Offset(left + 3, top + h + 3)], true),
    _pp(0xFFFFFF),
  );
  final color = switch (b) {
    MinimiBubble.heart => PixelPalette.terracotta[2],
    MinimiBubble.note => PixelPalette.sky[3],
    MinimiBubble.star => PixelPalette.butter[3],
    MinimiBubble.smile => PixelPalette.sage[3],
    MinimiBubble.wow => PixelPalette.terracotta[3],
    MinimiBubble.dots => PixelPalette.ink[0],
  };
  final rows = _icons[b]!;
  for (var y = 0; y < rows.length; y++) {
    for (var x = 0; x < rows[y].length; x++) {
      if (rows[y][x] == '#') c.drawRect(Rect.fromLTWH(left + 3 + x * s, top + 3 + y * s, s, s), _pp(color));
    }
  }
}

/// 위젯으로 쓰는 말풍선 ([scale]배)
class MinimiBubbleIcon extends StatelessWidget {
  const MinimiBubbleIcon(this.bubble, {super.key, this.scale = 1});
  final MinimiBubble bubble;
  final double scale;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: MinimiBubble.size * scale, painter: _BubblePainter(bubble, scale));
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.bubble, this.scale);
  final MinimiBubble bubble;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(scale);
    drawMinimiBubble(canvas, Offset.zero, bubble);
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.bubble != bubble || old.scale != scale;
}
