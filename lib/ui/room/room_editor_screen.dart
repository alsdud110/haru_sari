import 'dart:async';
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

  // 방향 패드로 미니미 걷기: 한 번 누르면 한 칸, 꾹 누르면 계속
  late final _walk = AnimationController(vsync: this, duration: const Duration(milliseconds: 280));
  late final _bump = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
  (int, int)? _walkFrom;
  (int, int) _bumpDir = (0, 0);
  Timer? _hold;

  void _step((int, int) d) {
    if (_walk.isAnimating) return;
    final s = _s, from = s.room.minimi;
    final to = (from.$1 + d.$1, from.$2 + d.$2);
    if (!s.moveMinimi(to)) {
      // 가구나 벽에 막히면 그쪽으로 살짝 움찔
      HapticFeedback.lightImpact();
      _bumpDir = d;
      if (!AppMotion.reduced(context)) _bump.forward(from: 0);
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _walkFrom = from);
    if (AppMotion.reduced(context)) {
      _walkFrom = null;
    } else {
      _walk.forward(from: 0).whenComplete(() {
        if (mounted && _hold == null) setState(() => _walkFrom = null); // 다 걸으면 정면으로
      });
    }
  }

  void _press((int, int) d) {
    _hold?.cancel();
    _step(d);
    _hold = Timer.periodic(const Duration(milliseconds: 300), (_) => _step(d));
  }

  void _release() {
    _hold?.cancel();
    _hold = null;
    if (!_walk.isAnimating && _walkFrom != null) setState(() => _walkFrom = null);
  }

  @override
  void dispose() {
    _hold?.cancel();
    _walk.dispose();
    _bump.dispose();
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
    // 같은 가구가 여러 개면 고른 것 하나만 뺀다 (보관함에는 마지막 하나를 뺄 때 들어간다)
    final more = _s.removeOne(id);
    setState(() => _selected = null);
    showAppToast(
      context,
      more ? '${item.name}${josa(item.name, '을', '를')} 하나 뺐어요' : '${item.name}${josa(item.name, '을', '를')} 보관함에 넣었어요',
    );
  }

  void _addCopy(String id) {
    final r = _s.addCopy(id);
    switch (r.status) {
      case CopyStatus.ok:
        HapticFeedback.lightImpact();
        _puff(r.key!);
        setState(() => _selected = r.key);
      case CopyStatus.tooMany:
        showAppToast(context, '같은 가구는 ${RoomLayout.maxCopies}개까지 놓을 수 있어요');
      case CopyStatus.noRoom:
        showAppToast(context, '방에 빈 자리가 없어요. 다른 가구를 보관함에 넣어 주세요');
      case CopyStatus.notCopyable:
        break;
    }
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
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Center(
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
                        onPanUpdate: fit.scrolls && _selected == null
                            ? null
                            : (d) => _panUpdate(fit.toCanvas(d.localPosition)),
                        onPanEnd: fit.scrolls && _selected == null ? null : (_) => _panEnd(),
                        onPanCancel: fit.scrolls && _selected == null ? null : _panEnd,
                        child: AnimatedBuilder(
                          animation: Listenable.merge([_idle.frame, _dust, _walk, _bump]),
                          builder: (context, _) {
                            final frame = MediaQuery.of(context).disableAnimations ? 0 : _idle.frame.value;
                            final dust = _dust.isAnimating ? _dustAt : null;
                            var layout = shownLayout, sc = scene;
                            var facing = dust == null ? MinimiFacing.front : _lookAt(dust, shownLayout.minimi);
                            var shift = Offset.zero;
                            if (_walkFrom case final from? when _ghostMinimi == null) {
                              // 걷는 중: 앞뒤 순서는 가까운 칸으로 정하고, 그림은 두 칸 사이에 놓는다
                              final to = l.minimi, t = Curves.easeInOut.transform(_walk.value);
                              final a = IsoGrid.tileCenter(from.$1, from.$2), b = IsoGrid.tileCenter(to.$1, to.$2);
                              final at = t < 0.5 ? from : to;
                              if (at != to) {
                                layout = RoomLayout.fromJson(l.toJson())..minimi = at;
                                sc = RoomScene.build(layout, s.manifest, override: override);
                              }
                              shift = Offset.lerp(a, b, t)! - (t < 0.5 ? a : b);
                              shift += Offset(0, -(math.sin(_walk.value * math.pi * 2)).abs() * 2);
                              facing = b.dx >= a.dx ? MinimiFacing.sideRight : MinimiFacing.sideLeft;
                            }
                            if (_bump.isAnimating) {
                              final m = l.minimi;
                              final dir =
                                  IsoGrid.tileCenter(m.$1 + _bumpDir.$1, m.$2 + _bumpDir.$2) -
                                  IsoGrid.tileCenter(m.$1, m.$2);
                              shift += dir / dir.distance * 4 * math.sin(_bump.value * math.pi);
                            }
                            final base = minimiDrawer(s.profile, frame: frame, registry: reg, facing: facing);
                            final MinimiDraw draw = shift == Offset.zero
                                ? base
                                : (canvas, rect) {
                                    canvas.save();
                                    canvas.translate(shift.dx, shift.dy);
                                    base(canvas, rect);
                                    canvas.restore();
                                  };
                            return CustomPaint(
                              size: fit.size,
                              foregroundPainter: dust == null ? null : _DustPainter(dust, _dust.value),
                              painter: IsoRoomPainter(
                                layout: layout,
                                scene: sc,
                                manifest: s.manifest,
                                registry: reg,
                                drawMinimi: draw,
                                editing: true,
                                selected: _selected,
                                ghost: _dragId == null ? null : DragGhost(id: _dragId!, ok: _ghostOk),
                                repaintKey: Object.hash(frame, _dust.value, _walk.value, _bump.value),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  // 미니미 걷기 방향 패드: 엄지가 닿는 오른쪽 아래, 아래 패널과는 한 뼘 띄운다
                  Positioned(
                    right: Space.md,
                    bottom: Space.md,
                    child: _MinimiPad(onPress: _press, onRelease: _release),
                  ),
                ],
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
                      count: minimiPicked ? 0 : s.placedCount(_selected!),
                      onAddCopy: minimiPicked ? null : () => _addCopy(_selected!),
                      // 미니미는 보관함에 넣을 수 없다
                      onPutAway: minimiPicked ? null : () => _putAway(_selected!),
                      onDone: () => setState(() => _selected = null),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.gutter, 0, Space.gutter, Space.sm),
              child: Text(_selected == null ? '가구나 미니미를 눌러 고르고, 끌어서 옮겨요' : '끌어서 옮기면 칸에 맞춰 놓여요', style: t.bodySmall),
            ),
          ],
        ),
      ),
    );
  }
}

/// 미니미를 한 칸씩 걷게 하는 대각선 방향 패드.
/// 그리드 방향: ↖ x-1, ↗ y-1, ↘ x+1, ↙ y+1 (방이 비스듬해서 화면의 대각선이 바닥 줄과 맞는다)
class _MinimiPad extends StatelessWidget {
  const _MinimiPad({required this.onPress, required this.onRelease});
  final ValueChanged<(int, int)> onPress;
  final VoidCallback onRelease;

  static const size = 104.0, button = 42.0;

  @override
  Widget build(BuildContext context) {
    Widget arrow(Alignment at, IconData icon, (int, int) d, String label) => Align(
      alignment: at,
      child: Semantics(
        button: true,
        label: '미니미 $label',
        child: GestureDetector(
          onTapDown: (_) => onPress(d),
          onTapUp: (_) => onRelease(),
          onTapCancel: onRelease,
          child: Container(
            width: button,
            height: button,
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.92),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: AppColors.text.withValues(alpha: 0.10), blurRadius: 6, offset: const Offset(0, 2)),
              ],
            ),
            child: Icon(icon, size: 22, color: AppColors.primaryInk),
          ),
        ),
      ),
    );
    return SizedBox.square(
      dimension: size,
      child: Stack(
        children: [
          Center(
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(color: AppColors.surface.withValues(alpha: 0.6), shape: BoxShape.circle),
            ),
          ),
          arrow(Alignment.topLeft, Icons.north_west_rounded, (-1, 0), '왼쪽 위로'),
          arrow(Alignment.topRight, Icons.north_east_rounded, (0, -1), '오른쪽 위로'),
          arrow(Alignment.bottomRight, Icons.south_east_rounded, (1, 0), '오른쪽 아래로'),
          arrow(Alignment.bottomLeft, Icons.south_west_rounded, (0, 1), '왼쪽 아래로'),
        ],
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
    required this.count,
    required this.onAddCopy,
    required this.onPutAway,
    required this.onDone,
  });
  final String id;
  final bool canRotate;
  final VoidCallback onRotate;

  /// 방에 놓인 같은 가구 수 (미니미는 0)
  final int count;
  final VoidCallback? onAddCopy;
  final VoidCallback? onPutAway;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final item = itemById(id);
    final base = id == RoomScene.minimiId ? '내 미니미' : (item?.name ?? id);
    final name = count > 1 ? '$base · $count개' : base;
    final t = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(Space.gutter, Space.sm, Space.gutter, Space.sm),
      padding: const EdgeInsets.all(Space.md),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(Radii.lg)),
      // 이름은 위 줄(두 줄까지, 띄어쓰기에서 바뀜), 버튼은 아래 줄. 작은 화면에서도 이름이 잘리지 않는다.
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(name, style: t.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
        const SizedBox(height: Space.xs),
        Row(children: [
          if (onAddCopy != null)
            TextButton.icon(
              key: const Key('room-editor-add-copy'),
              onPressed: onAddCopy,
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('하나 더', maxLines: 1, softWrap: false),
            ),
          const Spacer(),
          // 작은 화면(320)에서도 한 줄에 들어가게 조금 촘촘하게
          if (canRotate)
            IconButton(
              tooltip: '회전',
              visualDensity: VisualDensity.compact,
              onPressed: onRotate,
              icon: const Icon(Icons.rotate_90_degrees_ccw_rounded),
            ),
          if (onPutAway != null)
            IconButton(
              tooltip: '보관함으로',
              visualDensity: VisualDensity.compact,
              onPressed: onPutAway,
              icon: const Icon(Icons.inventory_2_outlined),
            ),
          IconButton(
            tooltip: '선택 해제',
            visualDensity: VisualDensity.compact,
            onPressed: onDone,
            icon: const Icon(Icons.check_rounded),
          ),
        ]),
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
