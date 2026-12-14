import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/catalog.dart';
import '../../data/models.dart';
import '../../room/generated_sprites.dart';
import '../../room/iso.dart';
import '../../room/manifest.dart';
import '../../room/palette.dart';
import '../../room/registry.dart';
import '../../theme/tokens.dart';
import 'iso_boxes.dart';
import 'surfaces.dart';

/// 방 안에서 각 자리가 차지하는 영역 (방 크기 대비 비율).
Rect slotRect(RoomSlot slot, Size s) {
  Rect f(double l, double t, double r, double b) => Rect.fromLTRB(l * s.width, t * s.height, r * s.width, b * s.height);
  switch (slot) {
    case RoomSlot.wallpaper:
      return f(0, 0, 1, wallBottom);
    case RoomSlot.window:
      return f(0.17, 0.10, 0.43, 0.40);
    case RoomSlot.wallDecor:
      return f(0.47, 0.13, 0.62, 0.31);
    case RoomSlot.shelf:
      return f(0.70, 0.16, 0.95, 0.34);
    case RoomSlot.bed:
      return f(0.12, 0.47, 0.50, 0.80);
    case RoomSlot.desk:
      return f(0.60, 0.46, 0.96, 0.74);
    case RoomSlot.chair:
      return f(0.66, 0.56, 0.80, 0.84);
    case RoomSlot.lamp:
      return f(0.0, 0.20, 0.13, 0.80);
    case RoomSlot.plant:
      return f(0.86, 0.66, 1.0, 0.92);
    case RoomSlot.rug:
      return f(0.22, 0.76, 0.80, 0.96);
    // 새 자리는 정면 2D 방에 없다. 썸네일 비율로만 쓴다.
    case RoomSlot.sofa || RoomSlot.table || RoomSlot.storage || RoomSlot.decor || RoomSlot.floor:
      return f(0, 0, 0.3, 0.3);
  }
}

const wallBottom = 0.60;

/// 그리는 순서 (뒤 → 앞).
const _drawOrder = [
  RoomSlot.window,
  RoomSlot.wallDecor,
  RoomSlot.shelf,
  RoomSlot.rug,
  RoomSlot.bed,
  RoomSlot.lamp,
  RoomSlot.desk,
  RoomSlot.chair,
  RoomSlot.plant,
];

class RoomPainter extends CustomPainter {
  RoomPainter(this.placed);

  /// 자리 → 가구
  final Map<RoomSlot, ShopItem> placed;

  @override
  void paint(Canvas canvas, Size size) {
    final wallRect = Offset.zero & Size(size.width, size.height * wallBottom);
    final floorRect = Rect.fromLTRB(0, wallRect.bottom, size.width, size.height);

    // 벽
    final wp = placed[RoomSlot.wallpaper];
    drawWallpaper(canvas, wallRect, wp?.variant ?? 0);

    // 바닥 (원목 마루)
    canvas.drawRect(floorRect, Paint()..color = AppColors.floor);
    final plank = Paint()
      ..color = AppColors.floorShade
      ..strokeWidth = 1.2;
    for (var i = 1; i < 5; i++) {
      final y = floorRect.top + floorRect.height * (i / 5) * (0.6 + i * 0.1);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), plank);
    }
    // 걸레받이
    canvas.drawRect(Rect.fromLTWH(0, wallRect.bottom - 6, size.width, 6), Paint()..color = AppColors.wood);

    // 창이 없으면 은은한 햇빛만
    if (placed[RoomSlot.window] == null) {
      final light = slotRect(RoomSlot.window, size);
      canvas.drawRRect(
        RRect.fromRectAndRadius(light.deflate(light.width * 0.1), const Radius.circular(6)),
        Paint()..color = Colors.white.withValues(alpha: 0.35),
      );
    }

    for (final slot in _drawOrder) {
      final item = placed[slot];
      if (item == null) continue;
      final rect = slot == RoomSlot.lamp && item.variant == 1
          ? Rect.fromLTRB(size.width * 0.50, 0, size.width * 0.64, size.height * 0.5)
          : slotRect(slot, size);
      drawFurniture(canvas, item, rect);
    }
  }

  @override
  bool shouldRepaint(RoomPainter old) => old.placed != placed;
}

void drawWallpaper(Canvas c, Rect r, int variant) {
  final base = switch (variant) {
    1 => const Color(0xFFDCE6D5),
    2 => const Color(0xFFDCE7F0),
    _ => AppColors.wall,
  };
  c.drawRect(r, Paint()..color = base);
  final stripe = Paint()
    ..color = Color.lerp(base, Colors.black, 0.04)!
    ..strokeWidth = r.width * 0.012;
  if (variant == 1) {
    for (var x = r.left; x < r.right; x += r.width / 14) {
      c.drawLine(Offset(x, r.top), Offset(x, r.bottom), stripe);
    }
  } else if (variant == 2) {
    final dot = Paint()..color = Colors.white.withValues(alpha: 0.7);
    for (var y = r.top + r.height * 0.08; y < r.bottom; y += r.height / 7) {
      for (var x = r.left + r.width * 0.05; x < r.right; x += r.width / 9) {
        c.drawCircle(Offset(x, y), r.width * 0.008, dot);
      }
    }
  } else {
    c.drawRect(
      Rect.fromLTRB(r.left, r.bottom - r.height * 0.3, r.right, r.bottom),
      Paint()..color = AppColors.wallShade,
    );
  }
}

Paint _p(Color c) => Paint()..color = c;

RRect _rr(Rect r, double rad) => RRect.fromRectAndRadius(r, Radius.circular(rad));

Paint _px(int rgb) => Paint()
  ..color = Color(0xFF000000 | rgb)
  ..isAntiAlias = false;

/// 유리 반사: 비스듬한 빛줄기 두 개. 유리를 칠한 뒤, 창살 전에 부른다.
void _windowShine(Canvas c, Path glass, {int shine = 0xE3EEF7}) {
  final b = glass.getBounds();
  Offset at(double x, double y) => Offset(b.left + b.width * x, b.top + b.height * y);
  c.save();
  c.clipPath(glass);
  for (final (x, w) in [(0.6, 0.1), (0.76, 0.04)]) {
    c.drawPath(Path()..addPolygon([at(x, 0.04), at(x + w, 0.04), at(x + w - 0.16, 0.44), at(x - 0.16, 0.44)], true), _px(shine));
  }
  c.restore();
}

/// 창문 입체감: 유리가 벽 안쪽으로 들어가 보이게 한다. 창살까지 그린 뒤, 커튼 전에 부른다.
/// (벽 기울이기 전 좌표라 위·왼쪽, 아래·오른쪽은 그림 기준. 오른쪽 벽에서는 그림째 뒤집힌다.)
/// - 위·왼쪽: 창틀이 유리에 드리운 그림자 [shade]
/// - 아래·오른쪽: 벽 두께만큼 보이는 안쪽 벽면, 빛 받는 밝은 면 [ledge]
void _windowDepth(Canvas c, Path glass, double unit, {required int shade, int ledge = 0xEADBC7}) {
  Paint p(int rgb) => _px(rgb);
  final d = math.max(2.0, (unit * 0.05).roundToDouble());
  c.drawPath(Path.combine(PathOperation.difference, glass, glass.shift(Offset(d * 0.75, d * 0.75))), p(shade));
  c.drawPath(Path.combine(PathOperation.difference, glass, glass.shift(Offset(-d, -d))), p(ledge));
}

// ───────── 벽 장식 입체 도우미 ─────────
// 모두 벽 기울이기 전 좌표. 벽에서 튀어나온 쪽은 (+d, +d), 벽 쪽은 (-d, -d) 방향이다.

typedef _Unit = Rect Function(double l, double t, double r, double b);

/// [shape]를 [mid]로 칠하고 위·왼쪽 가장자리는 [light], 아래·오른쪽은 [dark]로 [d]픽셀씩 (빛은 왼쪽 위에서).
void _bevel(Canvas c, Path shape, double d, int light, int mid, int dark) {
  c.drawPath(shape, _px(mid));
  c.drawPath(Path.combine(PathOperation.difference, shape, shape.shift(Offset(d, d))), _px(light));
  c.drawPath(Path.combine(PathOperation.difference, shape, shape.shift(Offset(-d, -d))), _px(dark));
}

/// 움푹 들어간 면: 위·왼쪽에 [d]픽셀 그늘
void _inset(Canvas c, Path shape, double d, int shade) =>
    c.drawPath(Path.combine(PathOperation.difference, shape, shape.shift(Offset(d, d))), _px(shade));

/// 액자 유리 반짝임: 그림 오른쪽 위에 짧은 사선 두 줄
void _glint(Canvas c, Rect art, {int color = 0xFFF8EE}) {
  Offset at(double x, double y) => Offset(art.left + art.width * x, art.top + art.height * y);
  final u = math.max(1.0, art.width * 0.05);
  for (final (x, len) in [(0.72, 0.22), (0.86, 0.12)]) {
    c.drawPath(
        Path()..addPolygon([at(x, 0.08), at(x, 0.08) + Offset(u, 0), at(x - len * 0.6, 0.08 + len) + Offset(u, 0), at(x - len * 0.6, 0.08 + len)], true),
        _px(color));
  }
}

/// 나무 테 액자: 베벨 테 + 크림색 매트. 그림 자리(Rect)를 돌려준다.
Rect _woodFrame(Canvas c, _Unit f, {double border = 0.1, double mat = 0.05}) {
  final all = f(0, 0, 1, 1);
  final d = math.max(1.0, (all.width * border / 2).floorToDouble());
  const wd = PixelPalette.wood;
  _bevel(c, Path()..addRect(all), d, wd[1], wd[2], wd[3]);
  final inner = f(border, border, 1 - border, 1 - border);
  c.drawRect(inner, _px(PixelPalette.cream[0]));
  _inset(c, Path()..addRect(inner), 1, PixelPalette.cream[3]);
  return inner.deflate(all.width * mat);
}

/// 벽 선반 판자: 윗면(밝게)·앞면·왼쪽 옆면·아래 그늘·받침 둘. [y]는 앞면 위 변, [t]는 앞면 두께.
/// 물건을 세울 바닥 y를 돌려준다 (윗면 가운데쯤).
double _shelfBoard(Canvas c, _Unit f, {double y = 0.84, double t = 0.07, List<int> ramp = PixelPalette.wood}) {
  final all = f(0, 0, 1, 1);
  final dx = 4 / all.width, dy = 4 / all.height;
  Offset at(double x, double yy) => f(x, yy, x, yy).topLeft;
  for (final x in [0.16, 0.78]) {
    // 받침 (ㄱ자 쇠)
    c.drawPath(Path()..addPolygon([at(x, y + t), at(x + 0.06, y + t), at(x + 0.06, y + t + 0.02), at(x + 0.02, 1), at(x, 1)], true), _px(ramp[3]));
  }
  c.drawPath(Path()..addPolygon([at(dx, y), at(1, y), at(1 - dx, y - dy), at(0, y - dy)], true), _px(ramp[0])); // 윗면
  c.drawPath(Path()..addPolygon([at(0, y - dy), at(dx, y), at(dx, y + t), at(0, y + t - dy)], true), _px(ramp[2])); // 옆면
  c.drawRect(f(dx, y, 1, y + t), _px(ramp[1])); // 앞면
  c.drawRect(f(dx, y + t - 1 / all.height, 1, y + t), _px(ramp[2]));
  return y - dy * 0.4;
}

/// 선반 위에 세운 상자 (책·바구니·화분): 앞면 + 윗면(벽 쪽으로 [depth]픽셀). 왼쪽 가장자리는 한 단 어둡게.
void _standing(Canvas c, _Unit f, double l, double top, double r, double base, int front, int topColor, int edge, {double depth = 3}) {
  final all = f(0, 0, 1, 1);
  final dx = depth / all.width, dy = depth / all.height;
  Offset at(double x, double y) => f(x, y, x, y).topLeft;
  c.drawPath(Path()..addPolygon([at(l, top), at(r, top), at(r - dx, top - dy), at(l - dx, top - dy)], true), _px(topColor));
  c.drawRect(f(l, top, r, base), _px(front));
  c.drawRect(f(l, top, l + 1 / all.width, base), _px(edge));
}

/// 창밖 먼 언덕 두 겹 (유리 안쪽만)
void _windowHills(Canvas c, Path glass) {
  final b = glass.getBounds();
  c.save();
  c.clipPath(glass);
  c.drawOval(Rect.fromLTRB(b.left - b.width * 0.3, b.top + b.height * 0.7, b.left + b.width * 0.7, b.bottom + b.height * 0.5),
      Paint()..color = Color(0xFF000000 | PixelPalette.sage[1]));
  c.drawOval(Rect.fromLTRB(b.left + b.width * 0.35, b.top + b.height * 0.78, b.right + b.width * 0.4, b.bottom + b.height * 0.5),
      Paint()..color = Color(0xFF000000 | PixelPalette.sage[2]));
  c.restore();
}

/// 가구 하나를 [r] 영역 안에 그린다. 상점 썸네일도 이 함수를 쓴다.
void drawFurniture(Canvas c, ShopItem item, Rect r) {
  final w = r.width, h = r.height;
  Rect f(double l, double t, double rr, double b) =>
      Rect.fromLTRB(r.left + l * w, r.top + t * h, r.left + rr * w, r.top + b * h);

  if (_drawWallExtra(c, item, f)) return;
  switch (item.slot!) {
    // 상자·무늬로만 그리는 자리 (iso_boxes.dart, surfaces.dart)
    case RoomSlot.sofa || RoomSlot.table || RoomSlot.storage || RoomSlot.decor || RoomSlot.floor:
      break;

    case RoomSlot.wallpaper:
      drawWallpaper(c, r, item.variant);

    case RoomSlot.window:
      final frame = f(0, 0, 1, 1);
      c.drawRRect(_rr(frame, 6), _p(Colors.white));
      final glass = frame.deflate(w * 0.06);
      c.drawRect(
        glass,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFBFD7EA), Color(0xFFF6D9C4)],
          ).createShader(glass),
      );
      c.drawCircle(
        Offset(glass.left + glass.width * 0.7, glass.top + glass.height * 0.35),
        glass.width * 0.1,
        _p(const Color(0xFFFFF2D6)),
      );
      final pane = Path()..addRect(glass);
      _windowHills(c, pane);
      _windowShine(c, pane);
      final bar = _p(Colors.white);
      c.drawRect(Rect.fromCenter(center: glass.center, width: w * 0.04, height: glass.height), bar);
      c.drawRect(Rect.fromCenter(center: glass.center, width: glass.width, height: w * 0.04), bar);
      _windowDepth(c, pane, w, shade: PixelPalette.sky[2]);
      // 커튼
      final cur = _p(AppColors.primarySoft);
      c.drawPath(
        Path()
          ..moveTo(frame.left - w * 0.04, frame.top - h * 0.04)
          ..lineTo(frame.left + w * 0.2, frame.top - h * 0.04)
          ..quadraticBezierTo(frame.left + w * 0.08, frame.center.dy, frame.left + w * 0.14, frame.bottom + h * 0.06)
          ..lineTo(frame.left - w * 0.04, frame.bottom + h * 0.06)
          ..close(),
        cur,
      );
      c.drawPath(
        Path()
          ..moveTo(frame.right + w * 0.04, frame.top - h * 0.04)
          ..lineTo(frame.right - w * 0.2, frame.top - h * 0.04)
          ..quadraticBezierTo(frame.right - w * 0.08, frame.center.dy, frame.right - w * 0.14, frame.bottom + h * 0.06)
          ..lineTo(frame.right + w * 0.04, frame.bottom + h * 0.06)
          ..close(),
        cur,
      );
      // 커튼 주름: 커튼 곡선을 따라 짙은 줄 두 개씩
      final fold = Paint()
        ..color = Color.lerp(AppColors.primarySoft, AppColors.primary, 0.35)!
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, w * 0.025)
        ..isAntiAlias = false;
      for (final k in [0.03, 0.09]) {
        c.drawPath(
            Path()
              ..moveTo(frame.left + w * k, frame.top - h * 0.04)
              ..quadraticBezierTo(frame.left + w * (k - 0.02), frame.center.dy, frame.left + w * (k + 0.02), frame.bottom + h * 0.06),
            fold);
        c.drawPath(
            Path()
              ..moveTo(frame.right - w * k, frame.top - h * 0.04)
              ..quadraticBezierTo(frame.right - w * (k - 0.02), frame.center.dy, frame.right - w * (k + 0.02), frame.bottom + h * 0.06),
            fold);
      }
      c.drawRect(f(-0.06, -0.08, 1.06, -0.03), _p(AppColors.woodDark));

    case RoomSlot.wallDecor:
      final art = _woodFrame(c, f);
      c.save();
      c.clipRect(art);
      c.drawRect(art, _p(const Color(0xFFFBE3CF)));
      c.drawCircle(Offset(art.center.dx, art.top + art.height * 0.62), art.width * 0.26, _p(AppColors.primary));
      c.drawRect(
        Rect.fromLTRB(art.left, art.top + art.height * 0.66, art.right, art.bottom),
        _p(const Color(0xFFE9B99A)),
      );
      c.restore();
      _glint(c, art);

    case RoomSlot.shelf:
      final base = _shelfBoard(c, f);
      // 높이가 다른 책 다섯 권 (책등에 띠 하나) + 눕혀 쌓은 두 권 + 작은 화분
      const books = [PixelPalette.sage, PixelPalette.terracotta, PixelPalette.sky, PixelPalette.butter, PixelPalette.lavender];
      var x = 0.08;
      for (var i = 0; i < books.length; i++) {
        final ramp = books[i];
        final bw = 0.07 + (i % 2) * 0.02;
        final top = 0.3 + (i * 7 % 3) * 0.09;
        _standing(c, f, x, top, x + bw, base, ramp[1], ramp[0], ramp[2]);
        c.drawRect(f(x, top + (base - top) * 0.22, x + bw, top + (base - top) * 0.22 + 0.04), _px(PixelPalette.cream[0]));
        x += bw + 0.01;
      }
      // 눕혀 쌓은 책 두 권
      x += 0.02;
      _standing(c, f, x, base - 0.09, x + 0.2, base, PixelPalette.terracotta[2], PixelPalette.terracotta[1], PixelPalette.terracotta[3]);
      _standing(c, f, x + 0.02, base - 0.17, x + 0.18, base - 0.09, PixelPalette.sage[2], PixelPalette.sage[1], PixelPalette.sage[3]);
      // 작은 화분
      _standing(c, f, 0.82, 0.62, 0.92, base, PixelPalette.terracotta[1], PixelPalette.terracotta[0], PixelPalette.terracotta[2]);
      c.drawOval(f(0.78, 0.42, 0.96, 0.62), _px(PixelPalette.sage[2]));
      c.drawOval(f(0.8, 0.44, 0.88, 0.54), _px(PixelPalette.sage[1]));

    case RoomSlot.bed:
      final frameColor = item.variant == 1 ? const Color(0xFFEDE3D6) : AppColors.wood;
      c.drawRRect(_rr(f(0, 0, 0.16, 0.9), 6), _p(frameColor)); // 헤드보드
      c.drawRRect(_rr(f(0.04, 0.42, 1, 0.86), 8), _p(frameColor));
      c.drawRRect(_rr(f(0.06, 0.32, 0.98, 0.62), 10), _p(Colors.white)); // 매트리스
      if (item.variant == 2) {
        // 더블 침대: 베개 두 개를 위아래로
        c.drawRRect(_rr(f(0.10, 0.12, 0.34, 0.30), 8), _p(const Color(0xFFFFFBF5)));
        c.drawRRect(_rr(f(0.10, 0.34, 0.34, 0.52), 8), _p(const Color(0xFFFFFBF5)));
      } else {
        c.drawRRect(_rr(f(0.10, 0.22, 0.34, 0.44), 10), _p(const Color(0xFFFFFBF5))); // 베개
      }
      final blanket = f(0.36, 0.30, 0.98, 0.70);
      c.drawRRect(_rr(blanket, 10), _p(item.variant >= 1 ? AppColors.sageSoft : AppColors.primarySoft));
      if (item.variant == 2) {
        // 체크무늬 이불
        final sq = _p(AppColors.sage.withValues(alpha: 0.55));
        for (var i = 0; i < 4; i++) {
          for (var j = 0; j < 2; j++) {
            if ((i + j).isEven) {
              c.drawRect(
                Rect.fromLTWH(
                  blanket.left + blanket.width * i / 4,
                  blanket.top + blanket.height * j / 2,
                  blanket.width / 4,
                  blanket.height / 2,
                ),
                sq,
              );
            }
          }
        }
      } else if (item.variant == 1) {
        final q = Paint()
          ..color = AppColors.sage.withValues(alpha: 0.5)
          ..strokeWidth = 1.5;
        for (var i = 1; i < 4; i++) {
          final x = blanket.left + blanket.width * i / 4;
          c.drawLine(Offset(x, blanket.top + 4), Offset(x, blanket.bottom - 4), q);
        }
      }
      c.drawRect(f(0.06, 0.86, 0.12, 1), _p(AppColors.woodDark));
      c.drawRect(f(0.92, 0.86, 0.98, 1), _p(AppColors.woodDark));

    case RoomSlot.desk:
      final top = item.variant == 1 ? const Color(0xFFF7F3EE) : AppColors.wood;
      final leg = item.variant == 1 ? const Color(0xFFD9D2C8) : AppColors.woodDark;
      c.drawRect(f(0.04, 0.42, 0.10, 1), _p(leg));
      c.drawRect(f(0.90, 0.42, 0.96, 1), _p(leg));
      c.drawRRect(_rr(f(0.56, 0.42, 0.94, 0.70), 3), _p(leg.withValues(alpha: 0.85))); // 서랍
      c.drawRRect(_rr(f(0, 0.34, 1, 0.44), 3), _p(top));
      // 책상 위 소품: 노트북과 머그
      c.drawRRect(_rr(f(0.14, 0.12, 0.46, 0.34), 3), _p(const Color(0xFF6E6A66)));
      c.drawRRect(_rr(f(0.17, 0.15, 0.43, 0.31), 2), _p(const Color(0xFFCFE1EC)));
      c.drawRRect(_rr(f(0.62, 0.20, 0.72, 0.34), 3), _p(AppColors.primary));

    case RoomSlot.chair:
      c.drawRRect(_rr(f(0.15, 0, 0.85, 0.5), 8), _p(AppColors.woodDark));
      c.drawRRect(_rr(f(0.05, 0.46, 0.95, 0.60), 5), _p(AppColors.wood));
      c.drawRect(f(0.12, 0.60, 0.22, 1), _p(AppColors.woodDark));
      c.drawRect(f(0.78, 0.60, 0.88, 1), _p(AppColors.woodDark));

    case RoomSlot.lamp:
      if (item.variant == 1) {
        // 천장에 매달린 펜던트
        c.drawLine(
          Offset(r.center.dx, r.top),
          Offset(r.center.dx, r.top + h * 0.22),
          Paint()
            ..color = AppColors.text
            ..strokeWidth = 1.5,
        );
        c.drawCircle(
          Offset(r.center.dx, r.top + h * 0.30),
          w * 0.55,
          _p(const Color(0xFFFFE9B8).withValues(alpha: 0.35)),
        );
        c.drawPath(
          Path()
            ..moveTo(r.center.dx - w * 0.3, r.top + h * 0.30)
            ..lineTo(r.center.dx + w * 0.3, r.top + h * 0.30)
            ..lineTo(r.center.dx + w * 0.12, r.top + h * 0.22)
            ..lineTo(r.center.dx - w * 0.12, r.top + h * 0.22)
            ..close(),
          _p(AppColors.sage),
        );
      } else {
        // 스탠드
        final cx = r.center.dx;
        c.drawCircle(Offset(cx, r.top + h * 0.42), w * 0.6, _p(const Color(0xFFFFE9B8).withValues(alpha: 0.30)));
        c.drawLine(
          Offset(cx, r.top + h * 0.42),
          Offset(cx, r.bottom - h * 0.02),
          Paint()
            ..color = AppColors.text
            ..strokeWidth = 2,
        );
        c.drawOval(
          Rect.fromCenter(center: Offset(cx, r.bottom - h * 0.02), width: w * 0.5, height: h * 0.03),
          _p(AppColors.text),
        );
        c.drawPath(
          Path()
            ..moveTo(cx - w * 0.36, r.top + h * 0.44)
            ..lineTo(cx + w * 0.36, r.top + h * 0.44)
            ..lineTo(cx + w * 0.2, r.top + h * 0.33)
            ..lineTo(cx - w * 0.2, r.top + h * 0.33)
            ..close(),
          _p(const Color(0xFFFBE8C8)),
        );
      }

    case RoomSlot.plant:
      final pot = f(0.2, 0.62, 0.8, 1);
      final leaf = _p(AppColors.sage);
      final leafDark = _p(const Color(0xFF6F946C));
      if (item.variant == 1) {
        for (var i = 0; i < 5; i++) {
          final a = -math.pi / 2 + (i - 2) * 0.5;
          final center = Offset(r.center.dx + math.cos(a) * w * 0.3, r.top + h * 0.38 + math.sin(a) * h * 0.25);
          c.drawOval(Rect.fromCenter(center: center, width: w * 0.42, height: h * 0.22), i.isEven ? leaf : leafDark);
        }
      } else {
        c.drawOval(f(0.15, 0.30, 0.55, 0.62), leaf);
        c.drawOval(f(0.45, 0.24, 0.85, 0.60), leafDark);
        c.drawOval(f(0.30, 0.10, 0.70, 0.50), leaf);
      }
      c.drawPath(
        Path()
          ..moveTo(pot.left, pot.top)
          ..lineTo(pot.right, pot.top)
          ..lineTo(pot.right - pot.width * 0.12, pot.bottom)
          ..lineTo(pot.left + pot.width * 0.12, pot.bottom)
          ..close(),
        _p(const Color(0xFFD4876A)),
      );

    case RoomSlot.rug:
      if (item.variant == 1) {
        final rug = f(0.04, 0.1, 0.96, 0.9);
        c.drawRRect(_rr(rug, 6), _p(const Color(0xFFF5EEE4)));
        final s = _p(AppColors.sky.withValues(alpha: 0.7));
        for (var i = 0; i < 4; i++) {
          final y = rug.top + rug.height * (0.15 + i * 0.22);
          c.drawRect(Rect.fromLTWH(rug.left, y, rug.width, rug.height * 0.09), s);
        }
      } else {
        c.drawOval(f(0, 0, 1, 1), _p(AppColors.primarySoft));
        c.drawOval(f(0.12, 0.18, 0.88, 0.82), _p(const Color(0xFFF3C9B0)));
      }
  }
}

/// 벽에 거는 무늬 가구 3차 (선반·액자·창문). 그렸으면 true.
/// 색은 그 가구의 램프(고른 색이 있으면 그 색)로 칠하고, 번지지 않게 그린다 (픽셀 그림에서 색을 바꿔 칠할 수 있도록).
bool _drawPatternWall(Canvas c, ShopItem item, Rect Function(double, double, double, double) f) {
  final tint = item.color ?? item.accent;
  if (tint == null) return false;
  final ramp = PixelPalette.ramps[tint.index];
  Paint p(int rgb) => Paint()
    ..color = Color(0xFF000000 | rgb)
    ..isAntiAlias = false;
  const cream = PixelPalette.cream, wood = PixelPalette.wood, sky = PixelPalette.sky;
  void box(double l, double t, double r, double b, int rgb) => c.drawRect(f(l, t, r, b), p(rgb));

  /// (l, t)~(r, b)를 천으로 칠하고 크림색 무늬를 [nx]×[ny] 칸으로 찍는다.
  void cloth(double l, double t, double r, double b, BoxPattern pattern, int nx, int ny) {
    box(l, t, r, b, ramp[1]);
    // 하트·꽃은 알아볼 수 있게 두 배 큰 칸에 3×3 그림으로 찍는다
    final motif = pattern == BoxPattern.heart || pattern == BoxPattern.flower;
    if (motif) {
      nx = math.max(1, (nx / 2).round());
      ny = math.max(1, (ny / 2).round());
    }
    final cw = (r - l) / nx, ch = (b - t) / ny;
    for (var j = 0; j < ny; j++) {
      for (var i = 0; i < nx; i++) {
        final x = l + i * cw, y = t + j * ch;
        switch (pattern) {
          case BoxPattern.dots:
            if ((i + j).isEven) box(x + cw * 0.3, y + ch * 0.3, x + cw * 0.7, y + ch * 0.7, cream[0]);
          case BoxPattern.check:
            if ((i + j).isOdd) box(x, y, x + cw, y + ch, cream[0]);
          case BoxPattern.stripe:
            if (i.isOdd) box(x, y, x + cw, y + ch, cream[0]);
          case BoxPattern.hstripe || BoxPattern.brick:
            if (j.isOdd) box(x, y, x + cw, y + ch, cream[0]);
          case BoxPattern.heart || BoxPattern.flower:
            if ((i + j).isOdd && nx > 1) continue;
            final rows = pattern == BoxPattern.heart
                ? const [[0, 2], [0, 1, 2], [1]]
                : const [[1], [0, 2], [1]];
            final qw = cw / 4, qh = ch / 4;
            for (final (row, cols) in rows.indexed) {
              for (final k in cols) {
                final sx = x + qw * (0.5 + k), sy = y + qh * (0.5 + row);
                box(sx, sy, sx + qw, sy + qh, cream[0]);
              }
            }
        }
      }
    }
  }

  final id = baseIdOf(item.id);
  final pattern = patternOfId(id);
  switch (id.split('_').first) {
    case 'shelf':
      final base = _shelfBoard(c, f);
      // 바구니 둘: 안쪽이 보이는 윗면(어둡게) + 무늬 앞면 + 테두리
      for (final (l, t, r, nx, ny) in [(0.08, 0.36, 0.44, 6, 4), (0.5, 0.5, 0.76, 4, 3)]) {
        _standing(c, f, l, t, r, base, ramp[1], ramp[2], ramp[2], depth: 4);
        cloth(l, t, r, base, pattern, nx, ny);
        box(l, t, r, t + 0.05, ramp[2]); // 테
      }
      _standing(c, f, 0.82, 0.58, 0.93, base, cream[1], cream[0], cream[2]); // 작은 병
      _standing(c, f, 0.84, 0.52, 0.91, 0.58, wood[1], wood[0], wood[2], depth: 2); // 마개
    case 'frame':
      final all = f(0, 0, 1, 1);
      _bevel(c, Path()..addRect(all), math.max(1.0, (all.width * 0.05).floorToDouble()), wood[1], wood[2], wood[3]);
      cloth(0.1, 0.1, 0.9, 0.9, pattern, 4, 4);
      _inset(c, Path()..addRect(f(0.1, 0.1, 0.9, 0.9)), 1, ramp[2]);
      box(0.3, 0.32, 0.7, 0.68, cream[0]); // 가운데 그림
      box(0.4, 0.42, 0.6, 0.58, ramp[2]);
      _glint(c, f(0.1, 0.1, 0.9, 0.9));
    case 'tapestry':
      box(0, 0, 1, 0.08, wood[2]); // 봉
      box(0.08, 0.08, 0.92, 0.9, cream[0]);
      for (var i = 0; i < 4; i++) {
        box(0.08, 0.14 + i * 0.2, 0.92, 0.24 + i * 0.2, ramp[i.isEven ? 1 : 2]);
      }
      for (var i = 0; i < 5; i++) {
        box(0.1 + i * 0.17, 0.9, 0.2 + i * 0.17, 1, ramp[1]); // 술
      }
    case 'window':
      box(0.1, 0.06, 0.9, 1, cream[0]); // 창틀
      box(0.16, 0.12, 0.84, 0.94, sky[0]);
      final pane = Path()..addRect(f(0.16, 0.12, 0.84, 0.94));
      _windowHills(c, pane);
      _windowShine(c, pane);
      box(0.48, 0.12, 0.52, 0.94, cream[0]);
      box(0.16, 0.5, 0.84, 0.54, cream[0]);
      _windowDepth(c, pane, f(0, 0, 1, 1).width, shade: sky[2]);
      cloth(0, 0.06, 0.26, 1, pattern, 4, 8); // 커튼 둘
      cloth(0.74, 0.06, 1, 1, pattern, 4, 8);
      for (final x in [0.07, 0.16, 0.8, 0.89]) {
        box(x, 0.06, x + 0.025, 1, ramp[2]); // 커튼 주름
      }
      box(0, 0, 1, 0.06, wood[2]); // 봉
    default:
      return false;
  }
  return true;
}

// ───────── 미니미 ─────────

final skinTones = [for (final r in PixelPalette.skin) Color(0xFF000000 | r[1])];
final hairColors = [for (final r in PixelPalette.hair) Color(0xFF000000 | r[1])];
final outfitColors = [for (final r in PixelPalette.outfit) Color(0xFF000000 | r[1])];
final bottomColors = [for (final r in PixelPalette.bottom) Color(0xFF000000 | r[1])];

/// 벽에 거는 2차 아이템 (id로 구분). 그렸으면 true.
bool _drawWallExtra(Canvas c, ShopItem item, Rect Function(double, double, double, double) f) {
  Color px(int rgb) => Color(0xFF000000 | rgb);
  final all = f(0, 0, 1, 1), w = all.width;
  Offset at(double x, double y) => f(x, y, x, y).topLeft;
  void dot(double x, double y, double r, int rgb) => c.drawCircle(at(x, y), w * r, _p(px(rgb)));
  void fill(double l, double t, double r, double b, int rgb) => c.drawRect(f(l, t, r, b), _p(px(rgb)));
  const sg = PixelPalette.sage, gd = PixelPalette.butter;
  final rd = PixelPalette.hair[6];
  void frame(Color inner) => c.drawRect(_woodFrame(c, f, mat: 0.04), _p(inner));

  if (_drawPatternWall(c, item, f)) return true;
  switch (item.id) {
    case 'frame_sea':
      frame(px(PixelPalette.sky[0]));
      c.drawRect(f(0.14, 0.55, 0.86, 0.86), _p(px(PixelPalette.sky[2])));
      c.drawCircle(f(0.6, 0.2, 0.8, 0.4).center, w * 0.09, _p(px(PixelPalette.butter[1])));
      _glint(c, f(0.14, 0.14, 0.86, 0.86));
    case 'frame_flower':
      frame(px(PixelPalette.cream[0]));
      c.drawRect(f(0.48, 0.5, 0.52, 0.85), _p(px(PixelPalette.sage[2])));
      for (final (x, y) in [(0.5, 0.28), (0.36, 0.42), (0.64, 0.42), (0.5, 0.52)]) {
        c.drawCircle(f(x, y, x, y).topLeft, w * 0.1, _p(px(PixelPalette.hair[4][1])));
      }
      c.drawCircle(f(0.5, 0.41, 0.5, 0.41).topLeft, w * 0.07, _p(px(PixelPalette.butter[1])));
      _glint(c, f(0.14, 0.14, 0.86, 0.86));
    case 'clock_round':
      const wd = PixelPalette.wood;
      _bevel(c, Path()..addOval(all), math.max(1.0, (w * 0.05).floorToDouble()), wd[1], wd[2], wd[3]);
      final face = Path()..addOval(f(0.1, 0.1, 0.9, 0.9));
      c.drawPath(face, _px(PixelPalette.cream[0]));
      _inset(c, face, math.max(1.0, (w * 0.04).floorToDouble()), PixelPalette.cream[2]);
      for (final (x, y) in [(0.5, 0.18), (0.82, 0.5), (0.5, 0.82), (0.18, 0.5)]) {
        c.drawRect(Rect.fromCenter(center: at(x, y), width: math.max(1, w * 0.05), height: math.max(1, w * 0.05)), _px(PixelPalette.ink[0]));
      }
      final sw = math.max(1.5, w * 0.05);
      Paint hand(int rgb) => Paint()
        ..color = px(rgb)
        ..strokeWidth = sw
        ..strokeCap = StrokeCap.square
        ..isAntiAlias = false;
      const sh = Offset(1, 1); // 바늘 그림자
      for (final (o, rgb) in [(sh, PixelPalette.cream[3]), (Offset.zero, PixelPalette.ink[1])]) {
        c.drawLine(all.center + o, at(0.5, 0.26) + o, hand(rgb));
        c.drawLine(all.center + o, at(0.68, 0.58) + o, hand(rgb));
      }
      dot(0.5, 0.5, 0.04, PixelPalette.terracotta[2]);
    case 'mirror_round':
      _bevel(c, Path()..addOval(all), math.max(1.0, (w * 0.04).floorToDouble()), PixelPalette.butter[1], PixelPalette.butter[2], PixelPalette.butter[3]);
      c.drawOval(f(0.08, 0.06, 0.92, 0.94), _p(px(PixelPalette.sky[0])));
      _inset(c, Path()..addOval(f(0.08, 0.06, 0.92, 0.94)), 1, PixelPalette.sky[2]);
      c.drawOval(f(0.5, 0.2, 0.72, 0.5), _p(px(PixelPalette.cream[0])));
    case 'poster_night':
      c.drawRect(all, _p(px(PixelPalette.hair[5][2])));
      c.drawCircle(f(0.66, 0.28, 0.66, 0.28).topLeft, w * 0.14, _p(px(PixelPalette.butter[1])));
      for (final (x, y) in [(0.2, 0.2), (0.35, 0.5), (0.8, 0.6), (0.25, 0.78), (0.6, 0.82)]) {
        c.drawCircle(f(x, y, x, y).topLeft, w * 0.035, _p(px(PixelPalette.cream[0])));
      }
    case 'window_round':
      c.drawOval(all, _p(Colors.white));
      final glass = f(0.07, 0.07, 0.93, 0.93);
      c.drawOval(glass, _p(px(PixelPalette.sky[1])));
      _windowShine(c, Path()..addOval(glass));
      c.drawRect(Rect.fromCenter(center: all.center, width: w * 0.04, height: glass.height), _p(Colors.white));
      c.drawRect(Rect.fromCenter(center: all.center, width: glass.width, height: w * 0.04), _p(Colors.white));
      _windowDepth(c, Path()..addOval(glass), w, shade: PixelPalette.sky[2]);
    case 'window_blind' || 'window_night':
      final night = item.id == 'window_night';
      c.drawRRect(_rr(all, 6), _p(Colors.white));
      final glass = f(0.06, 0.06, 0.94, 0.94);
      c.drawRect(glass, _p(px(night ? PixelPalette.hair[5][2] : PixelPalette.sky[1])));
      _windowShine(c, Path()..addRect(glass), shine: night ? PixelPalette.hair[5][1] : PixelPalette.sky[0]);
      if (night) {
        c.drawCircle(f(0.7, 0.3, 0.7, 0.3).topLeft, w * 0.09, _p(px(PixelPalette.butter[1])));
        for (final (x, y) in [(0.2, 0.25), (0.4, 0.6), (0.82, 0.7), (0.25, 0.8)]) {
          c.drawCircle(f(x, y, x, y).topLeft, w * 0.02, _p(px(PixelPalette.cream[0])));
        }
        c.drawRect(Rect.fromCenter(center: all.center, width: w * 0.04, height: glass.height), _p(Colors.white));
      } else {
        for (var y = 0.06; y < 0.6; y += 0.09) {
          c.drawRect(f(0.06, y, 0.94, y + 0.06), _p(px(PixelPalette.cream[1])));
        }
      }
      _windowDepth(c, Path()..addRect(glass), w, shade: night ? PixelPalette.ink[1] : PixelPalette.sky[2]);
      c.drawRect(f(-0.04, 0.94, 1.04, 1.02), _p(Colors.white));
    case 'shelf_plant':
      final base = _shelfBoard(c, f);
      const tc = PixelPalette.terracotta;
      for (final (x, leaf, hi) in [
        (0.12, PixelPalette.sage[2], PixelPalette.sage[1]),
        (0.44, PixelPalette.sage[1], PixelPalette.sage[0]),
        (0.74, PixelPalette.sage[3], PixelPalette.sage[2]),
      ]) {
        _standing(c, f, x, 0.58, x + 0.14, base, tc[1], tc[0], tc[2]); // 화분
        fill(x - 0.01, 0.58, x + 0.15, 0.63, tc[2]); // 화분 테
        c.drawOval(f(x - 0.05, 0.2, x + 0.19, 0.6), _p(px(leaf)));
        c.drawOval(f(x - 0.01, 0.24, x + 0.08, 0.4), _p(px(hi))); // 잎 빛
      }
    // ───────── 크리스마스 ─────────
    case 'wreath_xmas':
      Offset ring(double a, double r) => at(0.5 + math.cos(a) * r, 0.44 + math.sin(a) * r * 0.92);
      c.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addOval(f(0.08, 0.06, 0.92, 0.84))
          ..addOval(f(0.3, 0.24, 0.7, 0.64)),
        _p(px(sg[3])),
      );
      // 솔잎 덩어리 두 겹
      for (var i = 0; i < 16; i++) {
        final a = i * math.pi / 8;
        c.drawCircle(ring(a, 0.36), w * 0.09, _p(px(i.isEven ? sg[2] : sg[1])));
        c.drawCircle(ring(a + math.pi / 16, 0.25), w * 0.06, _p(px(i.isEven ? sg[1] : sg[0])));
      }
      for (final a in [0.9, 3.5]) {
        c.drawOval(Rect.fromCenter(center: ring(a, 0.31), width: w * 0.1, height: w * 0.15), _p(px(PixelPalette.wood[2]))); // 솔방울
      }
      for (final a in [2.3, 5.3]) {
        c.drawCircle(ring(a, 0.31), w * 0.065, _p(px(gd[2]))); // 금방울
        c.drawCircle(ring(a, 0.31).translate(-w * 0.02, -w * 0.02), w * 0.025, _p(px(gd[0])));
      }
      for (final a in [0.2, 0.5, 1.6, 2.8, 3.1, 4.1, 4.5, 5.9]) {
        c.drawCircle(ring(a, 0.3), w * 0.04, _p(px(rd[1]))); // 열매
      }
      // 리본: 고리 둘, 꼬리 둘, 매듭
      for (final s in [-1.0, 1.0]) {
        c.drawPath(Path()..addPolygon([at(0.5, 0.78), at(0.5 + 0.26 * s, 0.66), at(0.5 + 0.26 * s, 0.9)], true), _p(px(rd[1])));
        c.drawPath(Path()..addPolygon([at(0.5, 0.78), at(0.5 + 0.2 * s, 0.74), at(0.5 + 0.2 * s, 0.86)], true), _p(px(rd[2])));
        c.drawPath(Path()..addPolygon([at(0.5 + 0.03 * s, 0.8), at(0.5 + 0.16 * s, 1), at(0.5 + 0.06 * s, 1)], true), _p(px(rd[1])));
      }
      dot(0.5, 0.78, 0.07, rd[0]);
    case 'garland_xmas':
      double h(double t) => all.height * t;
      // 두 번 늘어진 솔잎 줄 (2차 곡선 위의 점)
      Offset curve(double t) {
        final half = t < 0.5 ? 0.0 : 0.5, s = (t - half) * 2;
        final a = at(half, 0.16), m = at(half + 0.25, 0.62), b = at(half + 0.5, 0.16);
        return a * ((1 - s) * (1 - s)) + m * (2 * s * (1 - s)) + b * (s * s);
      }

      for (var i = 0; i <= 48; i++) {
        c.drawCircle(curve(i / 48), h(0.12), _p(px(sg[3])));
      }
      for (var i = 0; i <= 48; i++) {
        final p = curve(i / 48);
        c.drawCircle(p.translate(0, -h(0.04)), h(0.06), _p(px(i % 3 == 0 ? sg[1] : sg[2]))); // 잎결
      }
      for (final t in [0.2, 0.62, 0.88]) {
        c.drawOval(Rect.fromCenter(center: curve(t).translate(0, h(0.08)), width: w * 0.03, height: h(0.14)), _p(px(PixelPalette.wood[2])));
      }
      const bulbs = [0, 1, 2, 3, 4, 0, 1, 2, 3, 4];
      for (var i = 0; i < bulbs.length; i++) {
        final p = curve((i + 0.5) / bulbs.length);
        final color = [rd[0], gd[1], PixelPalette.sky[1], PixelPalette.hair[4][0], PixelPalette.cream[0]][bulbs[i]];
        c.drawRect(Rect.fromCenter(center: p.translate(0, h(0.1)), width: w * 0.025, height: h(0.08)), _p(px(PixelPalette.ink[0])));
        c.drawOval(Rect.fromCenter(center: p.translate(0, h(0.24)), width: w * 0.045, height: h(0.22)), _p(px(color)));
      }
      for (final x in [0.0, 0.5, 1.0]) {
        // 매단 곳 리본 (고리 둘 + 꼬리)
        final o = at(x, 0.16);
        c.drawOval(Rect.fromCenter(center: o.translate(-w * 0.03, 0), width: w * 0.05, height: h(0.2)), _p(px(rd[1])));
        c.drawOval(Rect.fromCenter(center: o.translate(w * 0.03, 0), width: w * 0.05, height: h(0.2)), _p(px(rd[1])));
        c.drawRect(Rect.fromLTWH(o.dx - w * 0.015, o.dy, w * 0.03, h(0.32)), _p(px(rd[2])));
        c.drawCircle(o, h(0.07), _p(px(rd[0])));
      }
    case 'stocking_xmas':
      fill(0.26, 0, 0.32, 0.08, PixelPalette.wood[2]); // 고리
      // 위로 삐져나온 지팡이 사탕
      fill(0.56, 0, 0.64, 0.1, rd[1]);
      fill(0.56, 0.03, 0.64, 0.05, PixelPalette.cream[0]);
      fill(0.48, 0, 0.56, 0.03, rd[1]);
      fill(0.26, 0.24, 0.68, 0.66, rd[1]); // 다리
      fill(0.62, 0.24, 0.68, 0.66, rd[2]);
      fill(0.26, 0.33, 0.68, 0.45, PixelPalette.cream[0]); // 눈꽃 띠
      for (var k = 0; k < 5; k++) {
        fill(0.28 + k * 0.08, k.isEven ? 0.36 : 0.4, 0.33 + k * 0.08, k.isEven ? 0.39 : 0.43, rd[1]);
      }
      c.drawRRect(_rr(f(0.26, 0.56, 0.92, 0.86), w * 0.14), _p(px(rd[1]))); // 발
      c.drawRRect(_rr(f(0.26, 0.64, 0.4, 0.86), w * 0.06), _p(px(sg[1]))); // 뒤꿈치·발끝
      c.drawRRect(_rr(f(0.78, 0.56, 0.94, 0.86), w * 0.08), _p(px(sg[1])));
      fill(0.45, 0.5, 0.49, 0.62, gd[1]); // 별
      fill(0.41, 0.54, 0.53, 0.58, gd[1]);
      fill(0.2, 0.06, 0.74, 0.25, PixelPalette.cream[0]); // 털 단
      for (final (x, y) in [(0.26, 0.1), (0.42, 0.18), (0.58, 0.09), (0.68, 0.19), (0.34, 0.21)]) {
        fill(x, y, x + 0.05, y + 0.03, PixelPalette.cream[2]);
      }
    case 'frame_rudolph':
      fill(0, 0, 1, 1, PixelPalette.wood[2]); // 액자 테와 금빛 안쪽 테
      fill(0.06, 0.05, 0.94, 0.95, gd[2]);
      fill(0.12, 0.1, 0.88, 0.9, PixelPalette.sage[0]); // 연초록 바탕에 눈
      for (final (x, y) in [(0.2, 0.18), (0.78, 0.22), (0.24, 0.74), (0.8, 0.7), (0.5, 0.14)]) {
        fill(x, y, x + 0.04, y + 0.03, PixelPalette.cream[0]);
      }
      // 뿔
      for (final sx in [-1.0, 1.0]) {
        Offset p(double dx, double y) => at(0.5 + sx * dx, y);
        c.drawLine(p(0.14, 0.42), p(0.26, 0.16), Paint()..color = px(PixelPalette.wood[0])..strokeWidth = w * 0.07);
        c.drawLine(p(0.2, 0.28), p(0.34, 0.24), Paint()..color = px(PixelPalette.wood[0])..strokeWidth = w * 0.06);
        dot(0.5 + sx * 0.22, 0.42, 0.09, PixelPalette.hair[1][2]); // 귀
      }
      c.drawOval(f(0.27, 0.32, 0.73, 0.8), _p(px(PixelPalette.hair[1][1]))); // 얼굴
      c.drawOval(f(0.34, 0.58, 0.66, 0.84), _p(px(PixelPalette.floor[0]))); // 주둥이
      dot(0.41, 0.5, 0.045, PixelPalette.ink[1]); // 눈
      dot(0.59, 0.5, 0.045, PixelPalette.ink[1]);
      dot(0.5, 0.64, 0.1, rd[1]); // 빛나는 코
      dot(0.47, 0.61, 0.035, PixelPalette.terracotta[0]);
      fill(0.36, 0.86, 0.64, 0.9, rd[1]); // 목에 리본
      dot(0.5, 0.88, 0.05, gd[1]);
    case 'window_snow':
      final glass = f(0.16, 0.12, 0.84, 0.94);
      fill(0.1, 0.06, 0.9, 1, PixelPalette.cream[0]); // 창틀
      c.save();
      c.clipRect(glass);
      fill(0, 0, 1, 1, PixelPalette.hair[5][2]);
      fill(0, 0, 1, 0.34, PixelPalette.hair[5][1]); // 위쪽 하늘
      dot(0.68, 0.26, 0.08, gd[0]); // 초승달
      dot(0.72, 0.23, 0.07, PixelPalette.hair[5][1]);
      for (final (x, y) in [(0.24, 0.18), (0.38, 0.4), (0.3, 0.6), (0.6, 0.44), (0.76, 0.56), (0.44, 0.22), (0.56, 0.66), (0.22, 0.42)]) {
        fill(x, y, x + 0.025, y + 0.03, PixelPalette.cream[0]); // 눈송이
      }
      for (final (x, s) in [(0.28, 1.0), (0.42, 0.7), (0.72, 0.9)]) {
        // 창밖 전나무와 쌓인 눈
        for (final (k, y0) in [0.0, 0.1].indexed) {
          final b = 0.9 - y0 * s, t = b - 0.18 * s, hw = (0.1 - k * 0.025) * s;
          c.drawPath(Path()..addPolygon([at(x - hw, b), at(x + hw, b), at(x, t)], true), _p(px(sg[3])));
          c.drawPath(Path()..addPolygon([at(x - hw * 0.5, t + 0.09 * s), at(x, t), at(x + hw * 0.3, t + 0.06 * s)], true), _p(px(PixelPalette.cream[0])));
        }
      }
      c.drawOval(f(0.1, 0.84, 0.56, 1.04), _p(px(PixelPalette.cream[1])));
      c.drawOval(f(0.44, 0.86, 0.9, 1.04), _p(px(PixelPalette.cream[0])));
      for (final (x, y, sx) in [(0.16, 0.12, 1.0), (0.84, 0.12, -1.0)]) {
        c.drawPath(Path()..addPolygon([at(x, y), at(x + 0.1 * sx, y), at(x, y + 0.08)], true), _p(px(PixelPalette.cream[0]))); // 성에
      }
      c.restore();
      _windowShine(c, Path()..addRect(glass), shine: PixelPalette.hair[5][1]);
      fill(0.48, 0.12, 0.52, 0.94, PixelPalette.cream[0]);
      fill(0.16, 0.5, 0.84, 0.53, PixelPalette.cream[0]);
      _windowDepth(c, Path()..addRect(glass), w, shade: PixelPalette.ink[1]);
      fill(0.08, 0.94, 0.92, 1, PixelPalette.cream[2]); // 창턱
      // 빨간 커튼 (주름)과 금빛 끈
      for (final (l, r) in [(0.0, 0.24), (0.76, 1.0)]) {
        fill(l, 0.06, r, 1, rd[1]);
        for (var x = l + 0.05; x < r - 0.02; x += 0.08) {
          fill(x, 0.06, x + 0.025, 1, rd[2]);
        }
        fill(l, 0.56, r, 0.61, gd[1]);
        fill(l + 0.08, 0.61, l + 0.12, 0.68, gd[2]); // 술
      }
      fill(0, 0, 1, 0.06, PixelPalette.wood[2]); // 봉
      // 봉 위로 늘어진 솔잎 장식과 리본
      for (var i = 0; i <= 30; i++) {
        final t = i / 30, y = 0.04 + 0.08 * math.sin(t * math.pi * 2).abs();
        dot(t, y, 0.045, i.isEven ? sg[2] : sg[3]);
        if (i % 5 == 2) dot(t, y + 0.03, 0.022, [rd[0], gd[1], PixelPalette.sky[1]][i ~/ 5 % 3]);
      }
      c.drawPath(Path()..addPolygon([at(0.5, 0.05), at(0.42, 0.0), at(0.42, 0.1)], true), _p(px(rd[1])));
      c.drawPath(Path()..addPolygon([at(0.5, 0.05), at(0.58, 0.0), at(0.58, 0.1)], true), _p(px(rd[1])));
      dot(0.5, 0.05, 0.025, rd[0]);
    default:
      return false;
  }
  return true;
}

/// 미니미. [outfit]·[accessory]는 아이템 variant (0이면 기본 옷 / 없음).
class MinimiPainter extends CustomPainter {
  MinimiPainter(this.m, {this.happy = false, this.outfit = 0, this.accessory = 0});
  final Minimi m;
  final bool happy;
  final int outfit;
  final int accessory;

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final skin = _p(skinTones[m.skin % skinTones.length]);
    final hair = _p(hairColors[m.hair % hairColors.length]);
    final base = outfitColors[m.outfit % outfitColors.length];
    final cx = w / 2;
    final body = Rect.fromLTWH(cx - w * 0.26, h * 0.52, w * 0.52, h * 0.32);
    final head = Rect.fromCenter(center: Offset(cx, h * 0.32), width: w * 0.78, height: h * 0.5);

    // 그림자
    c.drawOval(
      Rect.fromCenter(center: Offset(cx, h * 0.97), width: w * 0.62, height: h * 0.06),
      _p(Colors.black.withValues(alpha: 0.08)),
    );
    // 다리
    final legColor = outfit == 3
        ? const Color(0xFF6F8FB8)
        : (outfit == 5 ? Color.lerp(base, Colors.white, 0.45)! : AppColors.text);
    c.drawRRect(_rr(Rect.fromLTWH(cx - w * 0.16, h * 0.78, w * 0.12, h * 0.18), 6), _p(legColor));
    c.drawRRect(_rr(Rect.fromLTWH(cx + w * 0.04, h * 0.78, w * 0.12, h * 0.18), 6), _p(legColor));

    // 후드는 머리 뒤에
    if (outfit == 4) {
      c.drawOval(
        Rect.fromCenter(center: Offset(cx, h * 0.47), width: w * 0.62, height: h * 0.2),
        _p(Color.lerp(base, Colors.black, 0.12)!),
      );
    }
    _drawBody(c, body, base, w, h);
    // 팔
    final sleeve = _sleeveColor(base);
    c.drawOval(Rect.fromLTWH(cx - w * 0.36, h * 0.56, w * 0.14, h * 0.2), sleeve == null ? skin : _p(sleeve));
    c.drawOval(Rect.fromLTWH(cx + w * 0.22, h * 0.56, w * 0.14, h * 0.2), sleeve == null ? skin : _p(sleeve));

    // 머리
    c.drawOval(head, skin);
    if (accessory != 3) {
      c.drawPath(
        Path()
          ..addArc(head.inflate(w * 0.02), math.pi * 1.02, math.pi * 0.96)
          ..quadraticBezierTo(head.right - w * 0.1, head.top + head.height * 0.3, cx, head.top + head.height * 0.26)
          ..quadraticBezierTo(head.left + w * 0.1, head.top + head.height * 0.3, head.left - w * 0.01, head.center.dy)
          ..close(),
        hair,
      );
    }
    _drawFace(c, head, w, h);
    _drawAccessory(c, head, w, h, hair.color);
  }

  Color? _sleeveColor(Color base) => switch (outfit) {
    1 => const Color(0xFFF3E6D3),
    2 => Colors.white,
    3 => base,
    4 => base,
    5 => Color.lerp(base, Colors.white, 0.45),
    _ => null,
  };

  void _drawBody(Canvas c, Rect body, Color base, double w, double h) {
    final r = _rr(body, w * 0.18);
    switch (outfit) {
      case 1: // 크림 니트
        c.drawRRect(r, _p(const Color(0xFFF3E6D3)));
        c.save();
        c.clipRRect(r);
        final rib = Paint()
          ..color = const Color(0xFFE2CFB6)
          ..strokeWidth = w * 0.012;
        for (var x = body.left + w * 0.05; x < body.right; x += w * 0.06) {
          c.drawLine(Offset(x, body.top + h * 0.04), Offset(x, body.bottom), rib);
        }
        c.restore();
        c.drawRRect(
          _rr(
            Rect.fromCenter(center: Offset(body.center.dx, body.top + h * 0.015), width: w * 0.24, height: h * 0.04),
            6,
          ),
          _p(const Color(0xFFE2CFB6)),
        );
      case 2: // 줄무늬 셔츠
        c.drawRRect(r, _p(Colors.white));
        c.save();
        c.clipRRect(r);
        final st = _p(base);
        for (var y = body.top + h * 0.05; y < body.bottom; y += h * 0.06) {
          c.drawRect(Rect.fromLTWH(body.left, y, body.width, h * 0.025), st);
        }
        c.restore();
        c.drawPath(
          Path()
            ..moveTo(body.center.dx - w * 0.1, body.top)
            ..lineTo(body.center.dx, body.top + h * 0.06)
            ..lineTo(body.center.dx + w * 0.1, body.top)
            ..close(),
          _p(Colors.white),
        );
      case 3: // 멜빵 바지
        c.drawRRect(r, _p(base));
        final denim = _p(const Color(0xFF6F8FB8));
        c.drawRRect(
          _rr(Rect.fromLTRB(body.left, body.top + body.height * 0.45, body.right, body.bottom), w * 0.12),
          denim,
        );
        c.drawRect(Rect.fromLTWH(body.left + w * 0.1, body.top, w * 0.06, body.height * 0.5), denim);
        c.drawRect(Rect.fromLTWH(body.right - w * 0.16, body.top, w * 0.06, body.height * 0.5), denim);
        c.drawCircle(Offset(body.left + w * 0.13, body.top + body.height * 0.45), w * 0.025, _p(AppColors.coin));
        c.drawCircle(Offset(body.right - w * 0.13, body.top + body.height * 0.45), w * 0.025, _p(AppColors.coin));
      case 4: // 후드티
        c.drawRRect(r, _p(base));
        c.drawRRect(
          _rr(
            Rect.fromCenter(
              center: Offset(body.center.dx, body.top + body.height * 0.68),
              width: w * 0.3,
              height: h * 0.08,
            ),
            8,
          ),
          _p(Color.lerp(base, Colors.black, 0.1)!),
        );
        final str = Paint()
          ..color = Colors.white
          ..strokeWidth = w * 0.015
          ..strokeCap = StrokeCap.round;
        c.drawLine(
          Offset(body.center.dx - w * 0.06, body.top + h * 0.02),
          Offset(body.center.dx - w * 0.06, body.top + h * 0.1),
          str,
        );
        c.drawLine(
          Offset(body.center.dx + w * 0.06, body.top + h * 0.02),
          Offset(body.center.dx + w * 0.06, body.top + h * 0.1),
          str,
        );
      case 5: // 별무늬 잠옷
        final soft = Color.lerp(base, Colors.white, 0.45)!;
        c.drawRRect(r, _p(soft));
        final star = _p(Colors.white);
        for (final o in [
          const Offset(-0.12, 0.08),
          const Offset(0.1, 0.13),
          const Offset(-0.04, 0.22),
          const Offset(0.14, 0.26),
        ]) {
          _star(c, Offset(body.center.dx + o.dx * w, body.top + o.dy * h), w * 0.03, star);
        }
      default: // 기본 티셔츠
        c.drawRRect(r, _p(base));
    }
  }

  void _drawFace(Canvas c, Rect head, double w, double h) {
    final cx = head.center.dx;
    final eye = _p(AppColors.text);
    final ey = head.top + head.height * 0.58;
    if (happy) {
      final st = Paint()
        ..color = AppColors.text
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.03
        ..strokeCap = StrokeCap.round;
      c.drawArc(
        Rect.fromCenter(center: Offset(cx - w * 0.14, ey), width: w * 0.1, height: h * 0.06),
        math.pi,
        math.pi,
        false,
        st,
      );
      c.drawArc(
        Rect.fromCenter(center: Offset(cx + w * 0.14, ey), width: w * 0.1, height: h * 0.06),
        math.pi,
        math.pi,
        false,
        st,
      );
    } else {
      c.drawCircle(Offset(cx - w * 0.14, ey), w * 0.035, eye);
      c.drawCircle(Offset(cx + w * 0.14, ey), w * 0.035, eye);
    }
    final blush = _p(const Color(0xFFF2A99A).withValues(alpha: 0.6));
    c.drawOval(Rect.fromCenter(center: Offset(cx - w * 0.23, ey + h * 0.05), width: w * 0.1, height: h * 0.035), blush);
    c.drawOval(Rect.fromCenter(center: Offset(cx + w * 0.23, ey + h * 0.05), width: w * 0.1, height: h * 0.035), blush);
    c.drawArc(
      Rect.fromCenter(center: Offset(cx, ey + h * 0.05), width: w * 0.08, height: h * 0.04),
      0,
      math.pi,
      false,
      Paint()
        ..color = AppColors.text
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.022
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawAccessory(Canvas c, Rect head, double w, double h, Color hairColor) {
    final cx = head.center.dx;
    switch (accessory) {
      case 1: // 별 머리핀
        _star(c, Offset(head.right - w * 0.16, head.top + h * 0.1), w * 0.07, _p(AppColors.coin));
      case 2: // 리본
        final rib = _p(const Color(0xFFE88B8B));
        final o = Offset(head.left + w * 0.2, head.top + h * 0.06);
        c.drawPath(
          Path()
            ..moveTo(o.dx, o.dy)
            ..lineTo(o.dx - w * 0.11, o.dy - h * 0.05)
            ..lineTo(o.dx - w * 0.11, o.dy + h * 0.05)
            ..close(),
          rib,
        );
        c.drawPath(
          Path()
            ..moveTo(o.dx, o.dy)
            ..lineTo(o.dx + w * 0.11, o.dy - h * 0.05)
            ..lineTo(o.dx + w * 0.11, o.dy + h * 0.05)
            ..close(),
          rib,
        );
        c.drawCircle(o, w * 0.03, _p(const Color(0xFFD06F6F)));
      case 3: // 니트 비니
        final hat = Rect.fromLTRB(
          head.left - w * 0.02,
          head.top - h * 0.03,
          head.right + w * 0.02,
          head.top + head.height * 0.42,
        );
        c.drawPath(
          Path()
            ..addArc(Rect.fromLTRB(hat.left, hat.top, hat.right, hat.bottom + head.height * 0.3), math.pi, math.pi)
            ..close(),
          _p(AppColors.primary),
        );
        c.drawRRect(
          _rr(Rect.fromLTRB(hat.left, hat.bottom - h * 0.06, hat.right, hat.bottom + h * 0.02), 8),
          _p(const Color(0xFFC9714A)),
        );
        c.drawCircle(Offset(cx, hat.top), w * 0.07, _p(const Color(0xFFF7E3D6)));
        // 비니 아래 머리카락
        c.drawRect(Rect.fromLTWH(head.left + w * 0.02, hat.bottom + h * 0.02, w * 0.1, h * 0.06), _p(hairColor));
        c.drawRect(Rect.fromLTWH(head.right - w * 0.12, hat.bottom + h * 0.02, w * 0.1, h * 0.06), _p(hairColor));
      case 4: // 동그란 안경
        final ey = head.top + head.height * 0.58;
        final st = Paint()
          ..color = AppColors.woodDark
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.02;
        c.drawCircle(Offset(cx - w * 0.14, ey), w * 0.09, st);
        c.drawCircle(Offset(cx + w * 0.14, ey), w * 0.09, st);
        c.drawLine(Offset(cx - w * 0.05, ey), Offset(cx + w * 0.05, ey), st);
      case 5: // 헤드폰
        final band = Paint()
          ..color = AppColors.text
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.04;
        c.drawArc(head.inflate(w * 0.03), math.pi * 1.05, math.pi * 0.9, false, band);
        final cup = _p(AppColors.primary);
        c.drawRRect(
          _rr(
            Rect.fromCenter(center: Offset(head.left, head.center.dy + h * 0.02), width: w * 0.12, height: h * 0.14),
            8,
          ),
          cup,
        );
        c.drawRRect(
          _rr(
            Rect.fromCenter(center: Offset(head.right, head.center.dy + h * 0.02), width: w * 0.12, height: h * 0.14),
            8,
          ),
          cup,
        );
    }
  }

  static void _star(Canvas c, Offset o, double r, Paint p) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final rr = i.isEven ? r : r * 0.45;
      final a = -math.pi / 2 + i * math.pi / 5;
      final pt = Offset(o.dx + math.cos(a) * rr, o.dy + math.sin(a) * rr);
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    c.drawPath(path..close(), p);
  }

  @override
  bool shouldRepaint(MinimiPainter old) =>
      old.m != m || old.happy != happy || old.outfit != outfit || old.accessory != accessory;
}

/// 프로필의 옷·액세서리를 입은 미니미.
class MinimiView extends StatefulWidget {
  const MinimiView({super.key, required this.profile, this.happy = false, this.width = 96});
  final Profile profile;
  final bool happy;
  final double width;

  @override
  State<MinimiView> createState() => _MinimiViewState();
}

class _MinimiViewState extends State<MinimiView> {
  /// 새 색·모양을 읽는 동안 기존 그림으로 잠깐 바뀌지 않게, 마지막으로 그린 레이어를 붙잡아 둔다.
  // shortcut: 옷·액세서리가 바뀌면 버린다(그쪽만 그림이 없을 수 있어서). 기본 레이어 일부만 그림이 없게 되면 그것도 비교할 것.
  List<MinimiLayer>? _last;

  @override
  void didUpdateWidget(MinimiView old) {
    super.didUpdateWidget(old);
    final a = old.profile, b = widget.profile;
    if (a.outfitId != b.outfitId || a.bottomId != b.bottomId || a.accessoryId != b.accessoryId || a.earringId != b.earringId) {
      _last = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile, happy = widget.happy, width = widget.width;
    // 픽셀 레이어가 모두 있으면 스프라이트(정면 0번 프레임), 하나라도 없으면 기존 그림 (01 §8)
    final reg = RegistryScope.of(context);
    final m = profile.minimi;
    reg?.preloadMinimi(
      outfitId: profile.outfitId,
      accessoryId: profile.accessoryId,
      earringId: profile.earringId,
      skin: m.skin,
      hair: m.hair,
      outfit: m.outfit,
      hairStyle: m.hairStyle,
      eyes: m.eyes,
      mouth: m.mouth,
      pattern: m.pattern,
      bottom: m.bottom,
      bottomColor: m.bottomColor,
      bottomId: profile.bottomId,
      itemColors: profile.itemColors,
    );
    final layers =
        reg?.minimiLayers(
          outfitId: profile.outfitId,
          accessoryId: profile.accessoryId,
          earringId: profile.earringId,
          skin: m.skin,
          hair: m.hair,
          outfit: m.outfit,
          hairStyle: m.hairStyle,
          eyes: m.eyes,
          mouth: m.mouth,
          pattern: m.pattern,
          bottom: m.bottom,
          bottomColor: m.bottomColor,
          bottomId: profile.bottomId,
          itemColors: profile.itemColors,
        ) ??
        _last;
    _last = layers;
    return SizedBox(
      width: width,
      height: width * 1.2,
      child: CustomPaint(
        painter: layers != null
            ? _MinimiSpritePainter(layers)
            : MinimiPainter(
                m,
                happy: happy,
                outfit: itemById(profile.outfitId)?.variant ?? 0,
                accessory: itemById(profile.accessoryId)?.variant ?? 0,
              ),
      ),
    );
  }
}

class _MinimiSpritePainter extends CustomPainter {
  _MinimiSpritePainter(this.layers);
  final List<MinimiLayer> layers;

  /// 프레임 64×96 중 그림이 있는 부분 (머리 장식 y 2 ~ 발 y 88). 양옆은 늘어뜨린 머리(포니테일·양갈래)까지.
  static const _src = Rect.fromLTWH(3, 2, 58, 87);

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width / _src.width, size.height / _src.height);
    final dst = Rect.fromLTWH(
      (size.width - _src.width * k) / 2,
      size.height - _src.height * k,
      _src.width * k,
      _src.height * k,
    );
    final paint = Paint()..filterQuality = FilterQuality.none;
    for (final l in layers) {
      canvas.drawImageRect(l.sheet, _src, dst, paint);
    }
  }

  @override
  bool shouldRepaint(_MinimiSpritePainter old) =>
      old.layers.length != layers.length ||
      [for (var i = 0; i < layers.length; i++) old.layers[i].sheet != layers[i].sheet].contains(true);
}

/// 아이템 썸네일 (가구는 가구만, 옷·액세서리는 입은 미니미).
class ItemThumb extends StatelessWidget {
  const ItemThumb(this.item, {super.key, this.size = 64, this.minimi = const Minimi()});
  final ShopItem item;
  final double size;
  final Minimi minimi;

  @override
  Widget build(BuildContext context) {
    // 사람이 그린 그림(assetPath)이나 코드로 뽑은 픽셀 그림(generatedSprites)이 있으면 그 PNG를 쓴다.
    // 색을 고른 가구는 바꿔 칠한 그림을 쓴다. 읽는 동안은 원래 색 그림이 보인다.
    if (item.color != null) {
      final reg = RegistryScope.of(context);
      final s = reg?.sprite(item.id, Rot.r0);
      if (s != null) {
        return RawImage(image: s.image, width: size, height: size, fit: BoxFit.contain, filterQuality: FilterQuality.none);
      }
      reg?.preload([item.id]);
    }
    final sprite = generatedSprites.contains(baseIdOf(item.id))
        ? RegistryScope.of(context)?.manifest[item.id]?.rotations[Rot.r0]
        : null;
    final asset = item.assetPath ?? (sprite == null ? null : '${PixelManifest.assetRoot}$sprite');
    if (asset != null) {
      return Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.none,
      );
    }
    if (!item.isFurniture) {
      return SizedBox.square(
        dimension: size,
        child: Center(
          child: MinimiView(
            width: size * 0.66,
            profile: Profile(
              minimi: minimi,
              outfitId: item.kind == ItemKind.outfit && !item.isBottom ? item.id : null,
              bottomId: item.isBottom ? item.id : null,
              accessoryId: item.kind == ItemKind.accessory && !item.isEarring ? item.id : null,
              earringId: item.isEarring ? item.id : null,
            ),
          ),
        ),
      );
    }
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _ThumbPainter(item, RegistryScope.of(context)?.manifest[item.id]?.footprint ?? (1, 1)),
      ),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.item, this.footprint);
  final ShopItem item;
  final (int, int) footprint;

  @override
  void paint(Canvas canvas, Size size) {
    // 방에서 상자·무늬로 그리는 것은 썸네일도 같은 그림을 줄여서 쓴다.
    final (fw, fd) = footprint;
    void iso(int w, int d, double h, VoidCallback draw) {
      final left = IsoGrid.toCanvas(0, d).dx, right = IsoGrid.toCanvas(w, 0).dx;
      final top = IsoGrid.toCanvas(0, 0).dy - h, bottom = IsoGrid.toCanvas(w, d).dy;
      final k = math.min(size.width / (right - left), size.height / (bottom - top)) * 0.86;
      canvas.save();
      canvas.translate(size.width / 2, size.height / 2);
      canvas.scale(k);
      canvas.translate(-(left + right) / 2, -(top + bottom) / 2);
      draw();
      canvas.restore();
    }

    if (item.slot == RoomSlot.rug) return iso(fw, fd, 0, () => drawRug(canvas, rugStyleOf(item.id), (0, 0, fw, fd)));
    if (item.slot == RoomSlot.floor) return iso(2, 2, -8, () => drawFloor(canvas, floorStyleOf(item.id), 2));
    final boxes = isoBoxesFor(item, footprint);
    if (boxes != null) {
      final h = boxes.map((b) => b.z1).reduce(math.max);
      return iso(fw, fd, h, () => drawIsoBoxes(canvas, boxes, footprint, Rot.r0, 0, 0));
    }
    // 자리의 가로세로 비율을 유지해서 가운데 그린다.
    final ref = slotRect(item.slot!, const Size(300, 300));
    final ratio = ref.width / math.max(ref.height, 1);
    var w = size.width * 0.82, h = w / ratio;
    if (h > size.height * 0.82) {
      h = size.height * 0.82;
      w = h * ratio;
    }
    final r = Rect.fromCenter(center: size.center(Offset.zero), width: w, height: h);
    if (item.slot == RoomSlot.wallpaper) {
      canvas.clipRRect(_rr(r, 8));
      // 벽 두 칸 너비를 펼쳐서
      final k = r.width / (2 * 64);
      return drawWall(canvas, wallStyleOf(item.id), (u, z) => Offset(r.left + u * 64 * k, r.bottom - z * k), span: 2);
    }
    drawFurniture(canvas, item, r);
  }

  @override
  bool shouldRepaint(_ThumbPainter old) => old.item != item || old.footprint != footprint;
}
