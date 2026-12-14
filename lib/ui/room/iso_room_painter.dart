import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../data/catalog.dart';
import '../../room/iso.dart';
import '../../room/layout.dart';
import '../../room/manifest.dart';
import '../../room/palette.dart';
import '../../room/registry.dart';
import '../../room/scene.dart';
import '../ambience.dart' show DayPhase;
import 'iso_boxes.dart';
import 'room_painter.dart';
import 'surfaces.dart';

Color px(int rgb) => Color(0xFF000000 | rgb);

/// 미니미를 프레임 상자(64×96, 캔버스 좌표)에 그리는 함수
typedef MinimiDraw = void Function(Canvas canvas, Rect frame);

/// 편집 중 끌고 있는 가구
class DragGhost {
  const DragGhost({required this.id, required this.ok});
  final String id;
  final bool ok;
}

/// 아이소메트릭 방 그리기 (docs/asset-system/03 §3).
/// 캔버스 좌표는 네이티브 512×432이며, 위젯 크기에 맞춰 한 번에 확대한다.
/// PNG가 없거나 쓸 수 없으면 기존 벡터 그림(drawFurniture)으로 대체한다.
class IsoRoomPainter extends CustomPainter {
  IsoRoomPainter({
    required this.layout,
    required this.scene,
    required this.manifest,
    required this.registry,
    required this.drawMinimi,
    this.editing = false,
    this.selected,
    this.ghost,
    this.repaintKey = 0,
    this.phase,
  });

  final RoomLayout layout;
  final RoomScene scene;
  final PixelManifest manifest;
  final AssetRegistry? registry;
  final MinimiDraw drawMinimi;
  final bool editing;
  final String? selected;
  final DragGhost? ghost;

  /// 애니메이션 프레임 등 바뀔 때 다시 그리기 위한 값
  final int repaintKey;

  /// 하루의 때. 주면 창으로 들어온 햇빛을 바닥에 깐다 (밤에는 없음).
  final DayPhase? phase;

  static final _sprite = Paint()..filterQuality = FilterQuality.none;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / IsoGrid.canvasW, size.height / IsoGrid.canvasH);
    canvas.clipRect(Offset.zero & IsoGrid.canvas);
    _walls(canvas);
    _floor(canvas);
    _sunlight(canvas);
    for (final e in scene.entries) {
      final isGhost = ghost?.id == e.id;
      if (e.kind == EntryKind.object || e.kind == EntryKind.minimi) _shadow(canvas, e);
      if (editing && (e.id == selected || isGhost) && e.footprint != null) {
        _footprintFill(canvas, e.footprint!, isGhost ? ghost!.ok : true);
      }
      if (isGhost) canvas.saveLayer(null, Paint()..color = const Color(0xB3FFFFFF));
      switch (e.kind) {
        case EntryKind.minimi:
          drawMinimi(canvas, e.box.rect);
        case EntryKind.floorDecor || EntryKind.object:
          _item(canvas, e);
        case EntryKind.wall:
          _wallItem(canvas, e);
      }
      if (isGhost) canvas.restore();
    }
    canvas.restore();
  }

  // ───────── 벽 ─────────

  /// 픽셀 그림(방 전체 크기 한 장)이 있으면 그걸 깔고, 없으면 화면에서 바로 그린다.
  bool _surface(Canvas c, String kind, String? id) {
    final img = registry?.surface(kind, id);
    if (img == null) return false;
    c.drawImage(img, Offset.zero, _sprite);
    return true;
  }

  void _walls(Canvas c) {
    if (!_surface(c, 'walls', layout.wallSurface)) drawRoomWalls(c, wallStyleOf(layout.wallSurface));
  }

  /// 두 벽면 + 걸레받이 + 모서리선 (tool/draw_furniture_test.dart 도 이 그림을 픽셀로 뽑는다).
  static void drawRoomWalls(Canvas c, WallStyle style) {
    const h = IsoGrid.wallH;
    final o = IsoGrid.toCanvas(0, 0), l = IsoGrid.toCanvas(0, 8), r = IsoGrid.toCanvas(8, 0);
    drawWall(c, style, (u, z) => IsoGrid.toCanvas(0, u).translate(0, -z));
    drawWall(c, style, (u, z) => IsoGrid.toCanvas(u, 0).translate(0, -z), shaded: true);
    // 걸레받이 8px + 모서리선
    final base = Paint()..color = px(PixelPalette.wood[1]);
    final baseDark = Paint()..color = px(PixelPalette.wood[2]);
    Path band(Offset a, Offset b, double t) => Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy)
      ..lineTo(b.dx, b.dy - t)
      ..lineTo(a.dx, a.dy - t)
      ..close();
    c.drawPath(band(o, l, 8), base);
    c.drawPath(band(o, r, 8), baseDark);
    final edge = Paint()
      ..color = px(PixelPalette.cream[3])
      ..strokeWidth = 1;
    c.drawLine(Offset(o.dx, o.dy), Offset(o.dx, o.dy - h), edge);
    // 벽 윗변
    final top = Paint()
      ..color = px(PixelPalette.wood[2])
      ..strokeWidth = 2;
    c.drawLine(Offset(o.dx, o.dy - h), Offset(l.dx, l.dy - h), top);
    c.drawLine(Offset(o.dx, o.dy - h), Offset(r.dx, r.dy - h), top);
  }

  // ───────── 바닥 ─────────

  void _floor(Canvas c) {
    if (!_surface(c, 'floors', layout.floorSurface)) drawFloor(c, floorStyleOf(layout.floorSurface));
  }

  // ───────── 아이템 ─────────

  void _shadow(Canvas c, SceneEntry e) {
    final f = e.footprint;
    if (f == null) return;
    final art = manifest[e.id];
    if (e.kind == EntryKind.object && art != null && !art.blocking) return; // 매달린 조명은 그림자 없음
    final d = RoomScene.footprintDiamond(f);
    final center = d.reduce((a, b) => a + b) / 4;
    final inset = [for (final p in d) center + (p - center) * 0.86];
    c.drawPath(
      Path()..addPolygon(inset, true),
      Paint()..color = px(PixelPalette.shadow).withValues(alpha: PixelPalette.shadowAlpha),
    );
  }

  void _footprintFill(Canvas c, (int, int, int, int) f, bool ok) {
    final d = RoomScene.footprintDiamond(f);
    final color = ok ? px(PixelPalette.sage[2]) : px(PixelPalette.terracotta[2]);
    c.drawPath(Path()..addPolygon(d, true), Paint()..color = color.withValues(alpha: 0.35));
    c.drawPath(
      Path()..addPolygon(d, true),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _item(Canvas c, SceneEntry e) {
    final s = registry?.sprite(e.id, e.rot);
    final dst = e.box.rect;
    if (s != null) {
      final src = Rect.fromLTWH(0, 0, s.image.width.toDouble(), s.image.height.toDouble());
      if (s.mirror) {
        c.save();
        c.translate(dst.center.dx, 0);
        c.scale(-1, 1);
        c.translate(-dst.center.dx, 0);
        c.drawImageRect(s.image, src, dst, _sprite);
        c.restore();
      } else {
        c.drawImageRect(s.image, src, dst, _sprite);
      }
      return;
    }
    _fallback(c, e);
  }

  /// PNG가 없을 때: 기존 벡터 그림을 계산된 상자 안에 그린다 (02 §9.2).
  void _fallback(Canvas c, SceneEntry e) {
    final item = itemById(baseIdOf(e.id));
    if (item == null) return;
    if (e.kind == EntryKind.floorDecor) {
      drawRug(c, rugStyleOf(item.id), e.footprint!);
      return;
    }
    // 방향이 있는 가구(침대·책상·의자): 상자를 쌓아 네 방향 입체로 그린다
    final boxes = isoBoxesFor(item, manifest[e.id]?.footprint ?? (1, 1));
    if (boxes != null) {
      final (x, y, _, _) = e.footprint!;
      drawIsoBoxes(c, boxes, manifest[e.id]!.footprint, e.rot, x, y);
      return;
    }
    // 대칭 가구(조명·화분): 점유 칸 위쪽 상자에 기존 그림 (가로세로 비율 유지, 바닥에 붙임)
    final box = e.box.rect;
    final ref = slotRect(item.slot!, const Size(300, 300));
    final ratio = ref.width / ref.height;
    var w = box.width * 0.9, h = w / ratio;
    if (h > box.height * 0.95) {
      h = box.height * 0.95;
      w = h * ratio;
    }
    final bottom = box.bottom - (e.footprint == null ? 0 : (e.footprint!.$3 + e.footprint!.$4) * 16 * 0.35);
    drawFurniture(c, item, Rect.fromLTWH(box.center.dx - w / 2, bottom - h, w, h));
  }

  void _wallItem(Canvas c, SceneEntry e) {
    final item = itemById(e.id);
    if (item == null) return;
    final box = e.box.rect;
    final art = manifest[e.id];
    final onLeft = layout.wall[e.id]?.left ?? true;
    // 픽셀 그림이 있으면 그걸 쓴다. 왼쪽 벽 기울기로 그린 한 장이라 오른쪽 벽에서는 좌우로 뒤집는다.
    final s = registry?.wallSprite(e.id);
    if (s != null) {
      final src = Rect.fromLTWH(0, 0, s.image.width.toDouble(), s.image.height.toDouble());
      if (onLeft) {
        _wallSprite(c, s.image, src, box);
      } else {
        // 뒤집으면 두께·그림자 방향도 함께 뒤집혀 오른쪽 벽에 맞는다
        c.save();
        c.translate(box.center.dx, 0);
        c.scale(-1, 1);
        c.translate(-box.center.dx, 0);
        _wallSprite(c, s.image, src, box);
        c.restore();
      }
      return;
    }
    // 그림이 없으면 기존 그림을 벽 기울기만큼 비스듬히 그린다.
    final h = (art?.height ?? 40).toDouble();
    // 벽면 기울기: 왼쪽 벽은 x가 1 늘면 y가 0.5 줄고, 오른쪽 벽은 0.5 는다.
    final k = onLeft ? -0.5 : 0.5;
    // 장식 왼쪽 위 모서리의 y (왼쪽 벽은 왼쪽 끝이 가장 낮고, 오른쪽 벽은 오른쪽 끝이 가장 낮다)
    final topLeftY = onLeft ? box.bottom - h : box.bottom - box.width * 0.5 - h;
    c.save();
    c.translate(box.left, topLeftY);
    c.transform((Matrix4.identity()..setEntry(1, 0, k)).storage);
    drawFurniture(c, item, Rect.fromLTWH(0, 0, box.width, h));
    c.restore();
  }

  // ───────── 창으로 들어온 햇빛 ─────────
  // 창 너비만큼, 벽에서 방 안쪽으로 비스듬히 바닥에 떨어진 빛 조각. 창살 자리는 비워 네 칸으로 나눈다.
  static Color? sunColor(DayPhase? p) => switch (p) {
        DayPhase.morning => const Color(0x66FFF1C4),
        DayPhase.day => const Color(0x59FFFFFF),
        DayPhase.evening => const Color(0x59FFC9A0),
        DayPhase.night || null => null,
      };

  void _sunlight(Canvas c) {
    final color = sunColor(phase);
    if (color == null) return;
    final paint = Paint()
      ..color = color
      ..isAntiAlias = false;
    for (final e in scene.entries) {
      if (e.kind != EntryKind.wall || itemById(e.id)?.slot != RoomSlot.window) continue;
      final pos = layout.wall[e.id];
      final art = manifest[e.id];
      if (pos == null || art == null) continue;
      // 벽에서 떨어진 거리 a, 벽을 따라 b (왼쪽 벽: a=gx, b=gy / 오른쪽 벽: 반대)
      Offset at(double a, double b) {
        final p = pos.left ? IsoGrid.toCanvas(a.clamp(0, IsoGrid.size), b.clamp(0, IsoGrid.size)) : IsoGrid.toCanvas(b.clamp(0, IsoGrid.size), a.clamp(0, IsoGrid.size));
        return Offset(p.dx.roundToDouble(), p.dy.roundToDouble());
      }

      final b0 = pos.u + 0.15, b1 = pos.u + art.span - 0.15;
      // 높이 걸린 창일수록 빛이 벽에서 멀리 떨어진다
      final a0 = 0.15 + pos.z / 128, a1 = a0 + 1.0 + art.height / 64;
      const gap = 0.06, slant = 0.5; // 창살 틈, 먼 쪽이 벽을 따라 밀리는 정도
      final am = (a0 + a1) / 2, bm = (b0 + b1) / 2;
      for (final (p0, p1) in [(a0, am - gap), (am + gap, a1)]) {
        for (final (q0, q1) in [(b0, bm - gap), (bm + gap, b1)]) {
          final s0 = slant * (p0 - a0) / (a1 - a0), s1 = slant * (p1 - a0) / (a1 - a0);
          c.drawPath(Path()..addPolygon([at(p0, q0 + s0), at(p0, q1 + s0), at(p1, q1 + s1), at(p1, q0 + s1)], true), paint);
        }
      }
    }
  }

  // ───────── 벽 아이템 입체감 ─────────
  // 벽 아이템 그림은 벽에 붙인 평면 한 장이라 종이처럼 보인다. 그릴 때 두 가지를 덧그린다 (왼쪽 벽 기준. 오른쪽 벽은 뒤집어 그린다).
  // 1) 벽 그림자: 그림 모양 그대로, 오른쪽 아래로 조금 비켜 옅게 → 벽에서 떨어져 보인다
  // 2) 두께: 그림을 벽 쪽(왼쪽 위, 벽면에 수직인 방향의 반대)으로 한 칸씩 어둡게 겹쳐 → 위·왼쪽 옆면이 보인다
  //    왼쪽 벽의 바깥 방향은 화면에서 (+2, +1) 기울기라, 벽 쪽으로 1칸이면 (-1, 0), 2칸이면 (-2, -1).
  static const _wallDepth = [Offset(-2, -1), Offset(-1, 0)];
  static const _wallShadowAt = Offset(1, 3);
  static final _wallShadow = Paint()
    ..filterQuality = FilterQuality.none
    ..colorFilter = const ColorFilter.mode(Color(0x2E3B2416), BlendMode.srcIn);
  static final _wallSide = Paint()
    ..filterQuality = FilterQuality.none
    ..colorFilter = const ColorFilter.matrix(<double>[
      0.62, 0, 0, 0, 0, //
      0, 0.58, 0, 0, 0, //
      0, 0, 0.55, 0, 0, //
      0, 0, 0, 1, 0,
    ]);

  void _wallSprite(Canvas c, ui.Image img, Rect src, Rect box) {
    c.drawImageRect(img, src, box.shift(_wallShadowAt), _wallShadow);
    for (final d in _wallDepth) {
      c.drawImageRect(img, src, box.shift(d), _wallSide);
    }
    c.drawImageRect(img, src, box, _sprite);
  }

  @override
  bool shouldRepaint(IsoRoomPainter old) =>
      old.layout != layout ||
      old.scene != scene ||
      old.selected != selected ||
      old.ghost?.id != ghost?.id ||
      old.ghost?.ok != ghost?.ok ||
      old.editing != editing ||
      old.repaintKey != repaintKey ||
      old.phase != phase ||
      old.registry != registry;
}
