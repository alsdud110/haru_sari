import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app.dart';
import '../../data/store.dart' show AppState;
import '../../room/iso.dart';
import '../../room/layout.dart';
import '../../room/registry.dart';
import '../../room/scene.dart';
import '../ambience.dart' show DayPhase;
import 'iso_room_painter.dart';
import 'minimi_cheer.dart';
import 'minimi_sprite.dart';
import '../motion.dart' show AppMotion;

/// 방 표시 크기 (docs/asset-system/01 §1.4): 물리 픽셀 기준 정수배.
class RoomFit {
  const RoomFit({required this.scale, required this.size, required this.scrolls});
  final int scale;
  final Size size;
  final bool scrolls;

  static RoomFit of(double availableWidth, double dpr) {
    final s = IsoGrid.pixelScale(availableWidth * dpr);
    final size = Size(IsoGrid.canvasW * s / dpr, IsoGrid.canvasH * s / dpr);
    return RoomFit(scale: s, size: size, scrolls: size.width > availableWidth + 0.5);
  }

  /// 위젯 안 좌표 → 캔버스(512×432) 좌표
  Offset toCanvas(Offset local) => local * (IsoGrid.canvasW / size.width);
}

/// 방을 정수배로 키워 보여주고, 화면보다 넓으면 가로로 스크롤한다.
class RoomViewport extends StatefulWidget {
  const RoomViewport({super.key, required this.builder, this.lockScroll = false});

  /// (fit) → 방 위젯. 방 위젯은 fit.size 크기로 그린다.
  final Widget Function(BuildContext context, RoomFit fit) builder;

  /// 편집 중 끄는 동안 가로 스크롤을 막는다
  final bool lockScroll;

  @override
  State<RoomViewport> createState() => _RoomViewportState();
}

class _RoomViewportState extends State<RoomViewport> {
  final _scroll = ScrollController();
  bool _centered = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final fit = RoomFit.of(c.maxWidth, MediaQuery.of(context).devicePixelRatio);
        final room = SizedBox.fromSize(size: fit.size, child: widget.builder(context, fit));
        if (!fit.scrolls) return Center(child: room);
        if (!_centered) {
          // 처음엔 방 가운데를 보여준다
          _centered = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scroll.hasClients) _scroll.jumpTo((fit.size.width - c.maxWidth) / 2);
          });
        }
        return SingleChildScrollView(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          physics: widget.lockScroll ? const NeverScrollableScrollPhysics() : const ClampingScrollPhysics(),
          child: room,
        );
      },
    );
  }
}

/// 좌우 여백이 있는 목록 안에서도 방은 화면 폭 전체를 쓴다.
class FullBleed extends StatelessWidget {
  const FullBleed({super.key, required this.child, required this.height});
  final Widget child;
  final double height;

  static double heightFor(BuildContext context) {
    final mq = MediaQuery.of(context);
    return RoomFit.of(mq.size.width, mq.devicePixelRatio).size.height;
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    return SizedBox(
      height: height,
      child: OverflowBox(minWidth: w, maxWidth: w, child: child),
    );
  }
}

/// 보기 전용 아이소메트릭 방 (내 방 탭). 편집은 '방 꾸미기' 화면에서.
class IsoRoomView extends StatefulWidget {
  const IsoRoomView({super.key, required this.fit});
  final RoomFit fit;
  @override
  State<IsoRoomView> createState() => _IsoRoomViewState();
}

class _IsoRoomViewState extends State<IsoRoomView> with TickerProviderStateMixin {
  late final _idle = IdleClock(this);

  // 산책: 가구가 없는 칸을 한 칸씩 아무렇게나 돌아다니고, 가끔 멈춰 쉰다. 저장된 자리는 바꾸지 않는다.
  late final _walk = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  // 기뻐하기: 루틴을 끝냈거나 미니미를 톡 쳤을 때 두 번 뛴다
  late final _cheer = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  static final _rnd = math.Random();
  Timer? _next;
  (int, int)? _at, _prev, _from, _to;

  MinimiBubble? _bubble;
  DateTime _bubbleUntil = DateTime(0);
  int _seenCheers = 0;
  Cheer _how = Cheer.hearts;

  @override
  void initState() {
    super.initState();
    _schedule(const Duration(seconds: 2));
  }

  void _schedule(Duration after) {
    _next?.cancel();
    _next = Timer(after, _step);
  }

  bool _free(AppState s, (int, int) p) => IsoGrid.inRoom(p.$1, p.$2) && !s.occupancy.tileBlocked(s.room, p.$1, p.$2);

  /// 지금 서 있는 칸. 가구를 옮겨 막혔거나 처음이면 저장된 자리.
  (int, int) _here(AppState s) {
    final at = _at;
    return at != null && _free(s, at) ? at : s.room.minimi;
  }

  void _say(MinimiBubble b, Duration d) => setState(() {
    _bubble = b;
    _bubbleUntil = DateTime.now().add(d);
  });

  /// 미니미를 톡 쳤을 때
  void cheer() {
    _how = _how.next(_rnd);
    if (AppMotion.reduced(context)) return _say(_how.bubble, const Duration(seconds: 2));
    _say(_how.bubble, const Duration(milliseconds: 2200));
    _cheer.forward(from: 0);
  }

  Future<void> _step() async {
    if (!mounted) return;
    final s = AppScope.read(context);
    // '동작 줄이기'거나 다른 탭에 가려져 있으면 쉬었다가 다시 본다
    final still = AppMotion.reduced(context) || !TickerMode.valuesOf(context).enabled;
    if (still) return _schedule(const Duration(seconds: 2));

    // 루틴을 끝냈으면 먼저 한 번 기뻐한다
    if (s.cheers > _seenCheers) {
      _seenCheers = s.cheers;
      cheer();
      return _schedule(const Duration(milliseconds: 1600));
    }

    final here = _here(s);
    final (x, y) = here;
    var next = [
      for (final p in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)])
        if (_free(s, p)) p,
    ];
    // 막다른 곳이 아니면 방금 온 칸으로 바로 되돌아가지 않는다
    if (next.length > 1) next = next.where((p) => p != _prev).toList();
    if (next.isEmpty) return _schedule(const Duration(seconds: 3));
    final to = next[_rnd.nextInt(next.length)];
    setState(() {
      _from = here;
      _to = to;
    });
    await _walk.forward(from: 0).orCancel.catchError((_) {});
    if (!mounted) return;
    setState(() {
      _prev = here;
      _at = to;
      _from = _to = null;
    });
    // 대개 이어서 걷고, 가끔 멈춰 쉰다 (쉴 때 가끔 말풍선)
    if (_rnd.nextDouble() < 0.7) return _schedule(Duration(milliseconds: 150 + _rnd.nextInt(500)));
    if (_rnd.nextDouble() < 0.25) _say(MinimiBubble.dots, const Duration(milliseconds: 1800));
    _schedule(Duration(milliseconds: 2000 + _rnd.nextInt(3000)));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = AppScope.of(context);
    final reg = RegistryScope.of(context);
    reg?.preload([...s.room.floor.keys, ...s.room.wall.keys]);
    reg?.preloadSurfaces(floor: s.room.floorSurface, wall: s.room.wallSurface);
    preloadMinimi(reg, s.profile);
  }

  @override
  void dispose() {
    _next?.cancel();
    _walk.dispose();
    _cheer.dispose();
    _idle.dispose();
    super.dispose();
  }

  /// 톡 친 곳이 미니미 근처인지 (방 캔버스 좌표)
  bool _hitsMinimi(AppState s, Offset local) {
    final p = local / (widget.fit.size.width / IsoGrid.canvasW);
    final c = IsoGrid.tileCenter(_here(s).$1, _here(s).$2);
    return Rect.fromLTRB(c.dx - 22, c.dy - 70, c.dx + 22, c.dy + 6).contains(p);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final reg = RegistryScope.of(context);
    final l = s.room;
    return Semantics(
      label: '내 방. 가구 ${l.floor.length + l.wall.length}개',
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTapUp: (d) {
          if (_hitsMinimi(s, d.localPosition)) cheer();
        },
        child: AnimatedBuilder(
          animation: Listenable.merge([_idle.frame, _walk, _cheer]),
          builder: (context, _) {
            final frame = MediaQuery.of(context).disableAnimations ? 0 : _idle.frame.value;
            final (from, to) = (_from, _to);
            RoomScene sceneAt((int, int) tile) => tile == l.minimi
                ? RoomScene.build(l, s.manifest)
                : RoomScene.build(
                    RoomLayout(
                      floor: l.floor,
                      wall: l.wall,
                      wallSurface: l.wallSurface,
                      floorSurface: l.floorSurface,
                      minimi: tile,
                    ),
                    s.manifest,
                  );
            var scene = sceneAt(_here(s));
            var shift = Offset.zero;
            var facing = MinimiFacing.front;
            var lift = 0.0;
            if (from != null && to != null) {
              // 걷는 중: 앞뒤 순서는 가까운 칸으로 정하고, 그림은 두 칸 사이에 놓는다
              final t = Curves.easeInOut.transform(_walk.value);
              final at = t < 0.5 ? from : to;
              final pos = Offset.lerp(IsoGrid.tileCenter(from.$1, from.$2), IsoGrid.tileCenter(to.$1, to.$2), t)!;
              shift = pos - IsoGrid.tileCenter(at.$1, at.$2);
              final moving = _walk.isAnimating;
              final dx = IsoGrid.tileCenter(to.$1, to.$2).dx - IsoGrid.tileCenter(from.$1, from.$2).dx;
              facing = !moving ? MinimiFacing.front : (dx >= 0 ? MinimiFacing.sideRight : MinimiFacing.sideLeft);
              scene = sceneAt(at);
              // 걸음마다 살짝 통통 튄다
              if (moving) lift = (math.sin(_walk.value * math.pi * 3)).abs() * 2;
            }
            if (_cheer.isAnimating) {
              final (sway, up) = _how.motion(_cheer.value);
              shift += Offset(sway, 0);
              lift += up;
              facing = _how.facing(_cheer.value) ?? facing;
            }
            final base = minimiDrawer(s.profile, frame: frame, registry: reg, facing: facing);
            final bubble = DateTime.now().isBefore(_bubbleUntil) ? _bubble : null;
            void draw(Canvas canvas, Rect rect) {
              canvas.save();
              canvas.translate(shift.dx, shift.dy - lift);
              base(canvas, rect);
              if (bubble != null) {
                // 머리(프레임 y 12) 위 오른쪽, 홀수 프레임에 1px 둥실
                final float = frame.isOdd ? 1.0 : 0.0;
                drawMinimiBubble(
                  canvas,
                  Offset(
                    (rect.center.dx + 6).roundToDouble(),
                    (rect.top + 12 - MinimiBubble.size.height - float).roundToDouble(),
                  ),
                  bubble,
                );
              }
              canvas.restore();
            }

            return CustomPaint(
              size: widget.fit.size,
              painter: IsoRoomPainter(
                layout: l,
                scene: scene,
                manifest: s.manifest,
                registry: reg,
                drawMinimi: draw,
                repaintKey: Object.hash(frame, _walk.value, _cheer.value, bubble),
                phase: DayPhase.of(s.now),
              ),
            );
          },
        ),
      ),
    );
  }
}
