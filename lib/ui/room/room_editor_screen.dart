import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../data/catalog.dart';
import '../../data/store.dart';
import '../../room/iso.dart';
import '../../room/layout.dart';
import '../../room/manifest.dart';
import '../../room/registry.dart';
import '../../room/scene.dart';
import '../../theme/tokens.dart';
import '../motion.dart';
import 'iso_room_painter.dart';
import '../widgets.dart';
import 'iso_room_view.dart';
import 'minimi_sprite.dart';
import 'room_painter.dart';

/// 방 꾸미기 (전체 화면 편집). docs/asset-system/02 §7
/// 가구를 눌러 고르고, 끌어서 칸에 맞춰 옮기고, 회전하거나 보관함에 넣는다.
class RoomEditorScreen extends StatefulWidget {
  const RoomEditorScreen({super.key});
  @override
  State<RoomEditorScreen> createState() => _RoomEditorScreenState();
}

class _RoomEditorScreenState extends State<RoomEditorScreen> with TickerProviderStateMixin {
  String? _selected;

  // 끄는 중
  String? _dragId;
  Offset _grab = Offset.zero; // 손가락과 가구 기준 꼭짓점 사이 (캔버스 좌표)
  FloorPos? _ghostFloor;
  WallPos? _ghostWall;
  (int, int)? _ghostMinimi;
  bool _ghostOk = true;

  static const _minimi = RoomScene.minimiId;

  late final _idle = IdleClock(this);

  // 가구를 내려놓으면 바닥 마름모 둘레에 먼지가 퐁 퍼진다
  late final _dust = AnimationController(vsync: this, duration: const Duration(milliseconds: 750));
  List<Offset>? _dustAt;

  void _puff(String id) {
    if (AppMotion.reduced(context)) return;
    final s = _s;
    final f = RoomScene.build(s.room, s.manifest).entries.where((e) => e.id == id).firstOrNull?.footprint;
    if (f == null) return; // 벽 장식은 바닥에 닿지 않는다
    _dustAt = RoomScene.footprintDiamond(f);
    _dust.forward(from: 0);
  }

  @override
  void dispose() {
    _dust.dispose();
    _idle.dispose();
    super.dispose();
  }

  AppState get _s => AppScope.read(context);

  bool Function(SceneEntry, int, int) _opaque(AssetRegistry? reg) => (e, lx, ly) {
    // 미니미는 프레임(64×96)의 빈 둘레를 빼고 몸이 있는 가운데만 인정한다 (뒤 가구를 가리지 않게)
    if (e.kind == EntryKind.minimi) return lx >= 14 && lx < 50 && ly >= 20 && ly < 92;
    final sp = reg?.sprite(e.id, e.rot);
    return sp == null || sp.opaqueAt(lx, ly); // PNG가 없으면 상자 전체를 인정
  };

  void _tap(Offset canvasPt, RoomScene scene, AssetRegistry? reg) {
    final id = scene.hitTest(canvasPt, opaque: _opaque(reg), minimi: true);
    setState(() => _selected = id);
    if (id != null) HapticFeedback.selectionClick();
  }

  void _panStart(Offset canvasPt, RoomScene scene, AssetRegistry? reg) {
    final l = _s.room;
    final hit = scene.hitTest(canvasPt, opaque: _opaque(reg), minimi: true);
    final id = hit ?? _selected;
    if (id == null) return;
    if (id == _minimi) {
      // 미니미는 발이 놓인 칸의 가운데가 기준이다
      _grab = canvasPt - IsoGrid.tileCenter(l.minimi.$1, l.minimi.$2);
      setState(() {
        _selected = id;
        _dragId = id;
        _ghostMinimi = l.minimi;
        _ghostOk = true;
      });
    } else if (l.floor[id] case final p?) {
      _grab = canvasPt - IsoGrid.toCanvas(p.x, p.y);
      setState(() {
        _selected = id;
        _dragId = id;
        _ghostFloor = p;
        _ghostOk = true;
      });
    } else if (l.wall[id] case final p?) {
      setState(() {
        _selected = id;
        _dragId = id;
        _ghostWall = p;
        _ghostOk = true;
      });
    }
  }

  void _panUpdate(Offset canvasPt) {
    final id = _dragId;
    if (id == null) return;
    final s = _s;
    if (_ghostMinimi case final cur?) {
      final next = IsoGrid.tileAt(canvasPt - _grab);
      if (next == cur) return;
      HapticFeedback.selectionClick();
      setState(() {
        _ghostMinimi = next;
        _ghostOk = s.canStandAt(next);
      });
    } else if (_ghostFloor case final cur?) {
      final (gx, gy) = IsoGrid.toGrid(canvasPt - _grab);
      final next = FloorPos(gx.round(), gy.round(), cur.r);
      if (next == cur) return;
      HapticFeedback.selectionClick();
      setState(() {
        _ghostFloor = next;
        _ghostOk = s.occupancy.canPlaceFloor(s.room, id, next).ok;
      });
    } else if (_ghostWall case final cur?) {
      final art = s.manifest[id]!;
      final left = canvasPt.dx < IsoGrid.originX;
      final along = left ? (IsoGrid.originX - canvasPt.dx) / 32 : (canvasPt.dx - IsoGrid.originX) / 32;
      final u = (along - art.span / 2).round().clamp(0, IsoGrid.size - art.span);
      final next = WallPos(left: left, u: u, z: cur.z);
      if (next == cur) return;
      HapticFeedback.selectionClick();
      setState(() {
        _ghostWall = next;
        _ghostOk = s.occupancy.canPlaceWall(s.room, id, next).ok;
      });
    }
  }

  void _panEnd() {
    final id = _dragId;
    if (id == null) return;
    final s = _s;
    var moved = false;
    if (_ghostMinimi case final p?) {
      final from = s.room.minimi;
      moved = _ghostOk && s.moveMinimi(p);
      if (!moved && p != from) showAppToast(context, '여기엔 설 수 없어요');
    } else {
      if (_ghostFloor case final p? when _ghostOk) moved = s.moveFloor(id, p).ok;
      if (_ghostWall case final p? when _ghostOk) moved = s.moveWall(id, p).ok;
      if (!moved && (_ghostFloor != s.room.floor[id] || _ghostWall != s.room.wall[id])) {
        showAppToast(context, '여기엔 놓을 수 없어요');
      }
    }
    if (moved) {
      HapticFeedback.lightImpact();
      _puff(id);
    }
    setState(() {
      _dragId = null;
      _ghostFloor = null;
      _ghostWall = null;
      _ghostMinimi = null;
    });
  }

  void _rotate(String id) {
    final r = _s.rotateFloor(id);
    if (!r.ok) showAppToast(context, '회전하면 다른 가구와 겹치거나 방 밖으로 나가요');
    setState(() {});
  }

  void _putAway(String id) {
    final item = itemById(id);
    if (item == null) return;
    _s.putAway(item);
    setState(() => _selected = null);
    showAppToast(context, '${item.name}${josa(item.name, '을', '를')} 보관함에 넣었어요');
  }

  void _placeFromStorage(ShopItem item) {
    if (_s.use(item)) {
      HapticFeedback.lightImpact();
      _puff(item.id);
      setState(() => _selected = item.id);
    } else {
      showAppToast(context, '방에 빈 자리가 없어요. 다른 가구를 보관함에 넣어 주세요');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final reg = RegistryScope.of(context);
    final t = Theme.of(context).textTheme;
    final l = s.room;
    if (_selected != null && _selected != _minimi && !l.contains(_selected!)) _selected = null;
    final minimiPicked = _selected == _minimi;

    final override = <String, FloorPos>{if (_dragId != null && _ghostFloor != null) _dragId!: _ghostFloor!};
    // 벽 장식이나 미니미를 끄는 동안은 그 자리만 바꾼 사본을 그린다
    final shownLayout = _ghostWall == null && _ghostMinimi == null ? l : RoomLayout.fromJson(l.toJson());
    if (_ghostWall case final p?) shownLayout.wall[_dragId!] = p;
    if (_ghostMinimi case final p?) shownLayout.minimi = p;
    final scene = RoomScene.build(shownLayout, s.manifest, override: override);
    reg?.preload([...l.floor.keys, ...l.wall.keys]);
    reg?.preloadSurfaces(floor: l.floorSurface, wall: l.wallSurface);
    preloadMinimi(reg, s.profile);

    return Scaffold(
      appBar: AppBar(
        title: const Text('방 꾸미기'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('완료')),
          const SizedBox(width: Space.sm),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: Center(
              child: RoomViewport(
                lockScroll: _selected != null || _dragId != null,
                builder: (context, fit) => GestureDetector(
                  key: const Key('room-editor-canvas'),
                  behavior: HitTestBehavior.opaque,
                  // 손가락이 처음 닿은 곳에서 집는다 (기본값은 드래그로 인정된 지점)
                  dragStartBehavior: DragStartBehavior.down,
                  onTapUp: (d) => _tap(fit.toCanvas(d.localPosition), scene, reg),
                  // 작은 화면(가로 스크롤)에서 아무것도 고르지 않았으면 드래그는 스크롤에 양보한다.
                  // 가구를 탭해 고르면 스크롤이 잠기고 드래그로 옮길 수 있다.
                  onPanStart: fit.scrolls && _selected == null
                      ? null
                      : (d) => _panStart(fit.toCanvas(d.localPosition), scene, reg),
                  onPanUpdate: fit.scrolls && _selected == null ? null : (d) => _panUpdate(fit.toCanvas(d.localPosition)),
                  onPanEnd: fit.scrolls && _selected == null ? null : (_) => _panEnd(),
                  onPanCancel: fit.scrolls && _selected == null ? null : _panEnd,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_idle.frame, _dust]),
                    builder: (context, _) {
                      final frame = MediaQuery.of(context).disableAnimations ? 0 : _idle.frame.value;
                      final dust = _dust.isAnimating ? _dustAt : null;
                      return CustomPaint(
                        size: fit.size,
                        foregroundPainter: dust == null ? null : _DustPainter(dust, _dust.value),
                        painter: IsoRoomPainter(
                          layout: shownLayout,
                          scene: scene,
                          manifest: s.manifest,
                          registry: reg,
                          drawMinimi: minimiDrawer(
                            s.profile,
                            frame: frame,
                            registry: reg,
                            facing: dust == null ? MinimiFacing.front : _lookAt(dust, shownLayout.minimi),
                          ),
                          editing: true,
                          selected: _selected,
                          ghost: _dragId == null ? null : DragGhost(id: _dragId!, ok: _ghostOk),
                          repaintKey: frame * 1000 + (_dust.value * 999).round(),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: Motion.fast,
            child: _selected == null
                ? _StoragePanel(key: const ValueKey('storage'), onPick: _placeFromStorage)
                : _SelectedPanel(
                    key: ValueKey(_selected),
                    id: _selected!,
                    canRotate: (s.manifest[_selected!]?.rotatable ?? false) && l.floor.containsKey(_selected),
                    onRotate: () => _rotate(_selected!),
                    // 미니미는 보관함에 넣을 수 없다
                    onPutAway: minimiPicked ? null : () => _putAway(_selected!),
                    onDone: () => setState(() => _selected = null),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.gutter, 0, Space.gutter, Space.sm),
            child: Text(
              _selected == null ? '가구나 미니미를 눌러 고르고, 끌어서 옮겨요' : '끌어서 옮기면 칸에 맞춰 놓여요',
              style: t.bodySmall,
            ),
          ),
        ]),
      ),
    );
  }
}

/// 먼지가 미니미 가까이에서 일면 그쪽을 돌아본다.
MinimiFacing _lookAt(List<Offset> dust, (int, int) minimi) {
  final at = (dust[0] + dust[2]) / 2, me = IsoGrid.tileCenter(minimi.$1, minimi.$2);
  if ((at - me).distance > IsoGrid.tileW * 1.5 || (at - me).distance < 1) return MinimiFacing.front;
  return at.dx >= me.dx ? MinimiFacing.sideRight : MinimiFacing.sideLeft;
}

/// 바닥 마름모의 앞쪽 세 꼭짓점과 앞 두 변 가운데에서 픽셀 구름이 바깥·위로 퍼지며 작아진다.
class _DustPainter extends CustomPainter {
  _DustPainter(this.diamond, this.t);
  final List<Offset> diamond; // 뒤, 오른쪽, 앞, 왼쪽
  final double t;

  static final _fill = Paint()..color = const Color(0xFFFFFBF2);
  static final _edge = Paint()..color = const Color(0xFFB59A78);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / IsoGrid.canvasW, size.height / IsoGrid.canvasH);
    final [_, r, f, l] = diamond;
    final c = (diamond[0] + f) / 2;
    final e = Curves.easeOutCubic.transform(t);
    // 처음엔 크게 부풀었다가 흩어지며 작아진다 (나무 바닥에서도 보이게 흰 속 + 갈색 테두리)
    final cell = (t < 0.25 ? 3 + t * 8 : 5 - (t - 0.25) / 0.75 * 4).roundToDouble();
    for (final (i, p) in [l, (l + f) / 2, f, (f + r) / 2, r].indexed) {
      final out = p - c;
      final dir = out / math.max(out.distance, 1);
      for (var k = 0; k < 2; k++) {
        final q = p + dir * (6.0 + 10 * k) * e + Offset((k - 0.5) * 6, -(6.0 + 4 * ((i + k) % 2)) * e);
        _puff(canvas, Offset(q.dx.roundToDouble(), q.dy.roundToDouble()), k == 0 ? cell : math.max(cell - 1, 1.0));
      }
    }
    canvas.restore();
  }

  /// 십자 모양 픽셀 구름 한 덩이
  void _puff(Canvas canvas, Offset o, double s) {
    final cells = [Offset.zero, Offset(-s, 0), Offset(s, 0), Offset(0, -s), Offset(0, s)];
    for (final d in cells) {
      canvas.drawRect(Rect.fromCenter(center: o + d, width: s + 2, height: s + 2), _edge);
    }
    for (final d in cells) {
      canvas.drawRect(Rect.fromCenter(center: o + d, width: s, height: s), _fill);
    }
  }

  @override
  bool shouldRepaint(_DustPainter old) => old.t != t || old.diamond != diamond;
}

class _SelectedPanel extends StatelessWidget {
  const _SelectedPanel({
    super.key,
    required this.id,
    required this.canRotate,
    required this.onRotate,
    required this.onPutAway,
    required this.onDone,
  });
  final String id;
  final bool canRotate;
  final VoidCallback onRotate;
  final VoidCallback? onPutAway;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final item = itemById(id);
    final name = id == RoomScene.minimiId ? '내 미니미' : (item?.name ?? id);
    final t = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(Space.gutter, Space.sm, Space.gutter, Space.sm),
      padding: const EdgeInsets.all(Space.md),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(Radii.lg)),
      child: Row(children: [
        Expanded(child: Text(name, style: t.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
        if (canRotate)
          IconButton(tooltip: '회전', onPressed: onRotate, icon: const Icon(Icons.rotate_90_degrees_ccw_rounded)),
        if (onPutAway != null)
          IconButton(tooltip: '보관함으로', onPressed: onPutAway, icon: const Icon(Icons.inventory_2_outlined)),
        IconButton(tooltip: '선택 해제', onPressed: onDone, icon: const Icon(Icons.check_rounded)),
      ]),
    );
  }
}

class _StoragePanel extends StatelessWidget {
  const _StoragePanel({super.key, required this.onPick});
  final ValueChanged<ShopItem> onPick;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    final items = s.storedItems.where((i) => i.isFurniture && s.manifest[i.id]?.layer != ArtLayer.surface).toList();
    return Container(
      height: 112,
      margin: const EdgeInsets.symmetric(vertical: Space.sm),
      child: items.isEmpty
          ? Center(child: Text('보관함이 비어 있어요', style: t.bodySmall))
          : ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: Space.gutter),
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: Space.sm),
              itemBuilder: (context, i) {
                final item = items[i];
                return Semantics(
                  button: true,
                  label: '${item.name} 방에 놓기',
                  excludeSemantics: true,
                  child: Material(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(Radii.md),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(Radii.md),
                      onTap: () => onPick(item),
                      child: SizedBox(
                        width: 88,
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          ItemThumb(item, size: 56, minimi: s.profile.minimi),
                          const SizedBox(height: Space.xs),
                          Text(item.name, style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ]),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
