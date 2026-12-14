import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';

import '../app.dart';
import '../data/catalog.dart';
import '../data/models.dart' show parseDateKey;
import '../data/parcel.dart';
import '../data/store.dart' show AppState;
import '../data/sync.dart';
import '../theme/tokens.dart';
import 'motion.dart';
import '../room/iso.dart' show IsoGrid;
import 'room/iso_room_view.dart' show RoomFit;
import 'room/room_painter.dart' show ItemThumb;
import 'text_motion.dart';
import 'widgets.dart' show Panel, josa;

/// 아침 택배 화면 조각들 (data/parcel.dart).
/// - [ParcelEntry]: 오늘 탭 위쪽 한 줄 (상자가 왔을 때 / 가입한 날 "내일 아침, 첫 택배가 와요")
/// - [RoomParcel]: 내 방 그림 문 앞에 놓인 상자
/// - [openParcel]: 상자 여는 팝업

// ───────── 상자 그림 ─────────

/// 골판지 택배 상자. 방 가구와 같은 아이소메트릭 픽셀 그림(32×32 칸, 진한 테두리, 면마다 음영)이다.
/// [open] 0이면 닫힘, 1이면 뚜껑이 위로 들리고 안에서 반짝인다.
class ParcelBoxArt extends StatelessWidget {
  const ParcelBoxArt({super.key, this.size = 40, this.open = 0});
  final double size;
  final double open;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _BoxPainter(open.clamp(0, 1).toDouble()));
}

/// 상자 색 (방 픽셀 그림처럼 따뜻한 갈색 계열. 다크 모드에서도 그림 색은 그대로 둔다)
class _Kraft {
  static const outline = Color(0xFF5B3A24);
  static const top = Color(0xFFE2B47E);
  static const topLight = Color(0xFFF0CB98);
  static const left = Color(0xFFC98F57);
  static const right = Color(0xFFA8713F);
  static const rimLeft = Color(0xFFD69E66);
  static const rimRight = Color(0xFFB47B48);
  static const tape = Color(0xFFF3E1BD);
  static const tapeShade = Color(0xFFD8BF95);
  static const label = Color(0xFFFFF8EC);
  static const labelInk = Color(0xFFB9A58C);
  static const inside = Color(0xFF6E4528);
  static const insideDeep = Color(0xFF4E301C);
  static const shadow = Color(0x26000000);
  static const spark = Color(0xFFFFE08A);
}

class _BoxPainter extends CustomPainter {
  _BoxPainter(this.open);
  final double open;

  static const n = 32; // 칸 수
  static const cx = 16.0, cy = 13.0; // 윗면 가운데
  static const hw = 12.0, hh = 6.0; // 윗면 마름모 반폭·반높이
  static const h = 9.0; // 옆면 높이
  static const rim = 2.0; // 뚜껑 테두리 두께
  static const tapeX = cx + hw / 2 + 0.5; // 윗면 테이프가 오른쪽 옆면으로 내려오는 자리 (칸 가운데)

  /// 윗면 마름모 안인지 (가운데를 [oy]만큼 올린 것)
  static bool _onTop(double x, double y, double oy) => (x - cx).abs() / hw + (y - cy + oy).abs() / hh <= 1;

  /// 왼쪽 옆면 윗선 / 오른쪽 옆면 윗선의 y
  static double _leftEdge(double x) => cy + (x - (cx - hw)) * 0.5;
  static double _rightEdge(double x) => cy + hh - (x - cx) * 0.5;

  @override
  void paint(Canvas canvas, Size size) {
    final lift = (open * 6).round(); // 뚜껑이 들리는 칸 수 (정수 칸만 움직여 픽셀 결을 지킨다)
    final body = List<Color?>.filled(n * n, null);
    final lid = List<Color?>.filled(n * n, null);
    final under = List<Color?>.filled(n * n, null);

    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final px = x + 0.5, py = y + 0.5;
        final i = y * n + x;

        // 바닥 그림자
        if ((px - cx).abs() / (hw - 1) + (py - (cy + hh + h)).abs() / 2.5 <= 1) under[i] = _Kraft.shadow;

        // 몸통: 옆면 두 개
        if (px >= cx - hw && px <= cx) {
          final top = _leftEdge(px);
          if (py >= top && py <= top + h) {
            final dy = py - top;
            final label = px >= cx - hw + 3 && px <= cx - 3 && dy >= 3.5 && dy <= 7;
            final ink = label && (dy - 5).abs() < 0.6 && px <= cx - 5;
            body[i] = ink ? _Kraft.labelInk : (label ? _Kraft.label : _Kraft.left);
          }
        }
        if (px >= cx && px <= cx + hw) {
          final top = _rightEdge(px);
          if (py >= top && py <= top + h) {
            final tape = (px - tapeX).abs() <= 1; // 3칸
            body[i] = tape ? _Kraft.tapeShade : _Kraft.right;
          }
        }
        // 열리면 몸통 윗면 자리에 상자 속이 보인다
        if (_onTop(px, py, 0)) {
          if (lift > 0) {
            body[i] = py < cy ? _Kraft.insideDeep : _Kraft.inside;
          } else {
            body[i] = _Kraft.top;
          }
        }

        // 뚜껑: 윗면 + 두께 [rim] 테두리, [lift]칸 위로
        final ly = py + lift;
        if (_onTop(px, ly, 0)) {
          final seam = ((ly - (cy - hh / 2)) - (px - (cx - hw / 2)) * 0.5).abs() <= 1.5; // 가운데 테이프
          final light = (px - cx).abs() / hw + (ly - cy).abs() / hh > 0.82 && ly < cy + hh * 0.2;
          lid[i] = seam ? _Kraft.tape : (light ? _Kraft.topLight : _Kraft.top);
        } else if (px >= cx - hw && px <= cx && ly >= _leftEdge(px) && ly <= _leftEdge(px) + rim) {
          lid[i] = _Kraft.rimLeft;
        } else if (px >= cx && px <= cx + hw && ly >= _rightEdge(px) && ly <= _rightEdge(px) + rim) {
          lid[i] = (px - tapeX).abs() <= 1 ? _Kraft.tape : _Kraft.rimRight;
        }
      }
    }

    final cell = size.width / n;
    final paint = Paint()..isAntiAlias = false;
    void dot(int x, int y, Color c) {
      paint.color = c;
      // 칸 사이 틈이 보이지 않게 아주 조금 겹쳐 그린다
      canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell + 0.01, cell + 0.01), paint);
    }

    /// 한 겹을 그린다. 빈칸과 맞닿은 칸은 테두리 색으로.
    void layer(List<Color?> g, {bool outline = true}) {
      for (var y = 0; y < n; y++) {
        for (var x = 0; x < n; x++) {
          final c = g[y * n + x];
          if (c == null) continue;
          bool empty(int xx, int yy) => xx < 0 || yy < 0 || xx >= n || yy >= n || g[yy * n + xx] == null;
          final edge = outline && (empty(x - 1, y) || empty(x + 1, y) || empty(x, y - 1) || empty(x, y + 1));
          dot(x, y, edge ? _Kraft.outline : c);
        }
      }
    }

    layer(under, outline: false);
    layer(body);
    // 앞쪽 세로 모서리
    for (var y = (cy + hh).round(); y < (cy + hh + h).round(); y++) {
      if (body[y * n + cx.toInt()] != null) dot(cx.toInt(), y, _Kraft.outline);
    }
    layer(lid);

    // 열리면 안에서 반짝인다
    if (open >= 0.7) {
      for (final (x, y) in const [(6, 6), (26, 5), (4, 13), (28, 12)]) {
        dot(x, y, _Kraft.spark);
        dot(x - 1, y, _Kraft.spark);
        dot(x + 1, y, _Kraft.spark);
        dot(x, y - 1, _Kraft.spark);
        dot(x, y + 1, _Kraft.spark);
      }
    }
  }

  @override
  bool shouldRepaint(_BoxPainter old) => old.open != open;
}

/// 몇 초에 한 번 상자가 콩콩 두 번 뛴다 ('동작 줄이기'면 가만히). 픽셀 그림이라 기울이지 않고 위아래로만.
class _Wiggle extends StatefulWidget {
  const _Wiggle({required this.child});
  final Widget child;

  @override
  State<_Wiggle> createState() => _WiggleState();
}

class _WiggleState extends State<_Wiggle> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        // 한 바퀴의 앞 25% 동안 두 번 뛴다 (두 번째는 낮게)
        final t = (_c.value / 0.25).clamp(0.0, 1.0);
        final hop = t >= 1 ? 0.0 : math.sin(t * math.pi * 2).abs() * (t < 0.5 ? 5.0 : 2.5);
        return Transform.translate(offset: Offset(0, -hop.roundToDouble()), child: child);
      },
      child: widget.child,
    );
  }
}

// ───────── 오늘 탭 ─────────

class ParcelEntry extends StatelessWidget {
  const ParcelEntry({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    switch (s.parcelView) {
      case ParcelView.ready:
        final last = s.profile.parcelDay;
        // 며칠 만에 왔으면 맡아 뒀다고만 한다 (며칠을 놓쳤는지는 말하지 않는다)
        final away = last != null && s.today.difference(parseDateKey(last)).inDays > 1;
        return Padding(
          padding: const EdgeInsets.only(bottom: Space.lg),
          child: Panel(
            key: const Key('parcel-entry'),
            color: AppColors.coinSoft,
            padding: EdgeInsets.zero,
            child: InkWell(
              onTap: () => openParcel(context),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Space.md, Space.md, Space.lg, Space.md),
                child: Row(
                  children: [
                    const _Wiggle(child: ParcelBoxArt(size: 44)),
                    const SizedBox(width: Space.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('문 앞에 택배가 와 있어요', style: t.titleSmall),
                          const SizedBox(height: 2),
                          Text(
                            away ? '그동안 맡아 뒀어요' : '오늘은 뭐가 들었을까요?',
                            style: t.bodySmall?.copyWith(color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                    Text('열어 보기', style: t.labelLarge?.copyWith(color: AppColors.primaryInk)),
                  ],
                ),
              ),
            ),
          ),
        );
      case ParcelView.firstDay:
        return Padding(
          padding: const EdgeInsets.only(bottom: Space.lg),
          child: Row(
            key: const Key('parcel-first-day'),
            children: [
              const Opacity(opacity: 0.7, child: ParcelBoxArt(size: 28)),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Text('내일 아침, 문 앞에 첫 택배가 와요', style: t.bodySmall?.copyWith(color: AppColors.textMuted)),
              ),
            ],
          ),
        );
      case ParcelView.none || ParcelView.opened:
        return const SizedBox.shrink();
    }
  }
}

// ───────── 내 방 ─────────

/// 방 바닥 앞쪽, 가구가 없는 칸에 놓인 상자. 상자가 왔을 때만 보인다.
/// 방 그림([IsoRoomView]) 위에 같은 크기로 겹쳐 쓴다 ([fit] 은 그 방 그림의 크기).
class RoomParcel extends StatelessWidget {
  const RoomParcel({super.key, required this.fit});
  final RoomFit fit;

  /// 상자 그림 크기 (캔버스 픽셀). 상자 몸통이 타일 폭(64)의 2/3쯤 된다.
  static const artSize = 56.0;

  /// 앞 모서리(7,7)에서 가까운 칸부터, 가구도 미니미 자리도 아닌 첫 칸. 다 막혔으면 앞 모서리.
  static (int, int) spotFor(AppState s) {
    final cells = [
      for (var x = 0; x < IsoGrid.size; x++)
        for (var y = 0; y < IsoGrid.size; y++) (x, y),
    ]..sort((a, b) {
        int far((int, int) p) => (IsoGrid.size - 1 - p.$1) + (IsoGrid.size - 1 - p.$2);
        final d = far(a).compareTo(far(b));
        return d != 0 ? d : (a.$1 - a.$2).abs().compareTo((b.$1 - b.$2).abs()); // 같은 줄이면 가운데 쪽
      });
    for (final c in cells) {
      if (c != s.room.minimi && !s.occupancy.tileBlocked(s.room, c.$1, c.$2)) return c;
    }
    return (IsoGrid.size - 1, IsoGrid.size - 1);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    if (s.parcelView != ParcelView.ready) return const SizedBox.shrink();
    final k = fit.size.width / IsoGrid.canvasW; // 캔버스 → 화면
    final (gx, gy) = spotFor(s);
    final c = IsoGrid.tileCenter(gx, gy) * k;
    final size = artSize * k;
    // 그림 아래쪽(그림자 자리, 32칸 중 28칸째)이 칸 가운데에 오게
    return Positioned(
      left: c.dx - size / 2,
      top: c.dy - size * 28 / 32,
      child: Semantics(
        button: true,
        label: '문 앞 택배 열기',
        child: GestureDetector(
          key: const Key('room-parcel'),
          behavior: HitTestBehavior.opaque,
          onTap: () => openParcel(context),
          child: _Wiggle(child: ParcelBoxArt(size: size)),
        ),
      ),
    );
  }
}

// ───────── 상자 열기 ─────────

/// 상자를 연다. 서버가 내용을 정하고, 팝업이 여는 모습과 결과를 보여 준다.
Future<void> openParcel(BuildContext context) async {
  final s = AppScope.read(context);
  final sync = s.sync;
  if (sync == null || s.parcelView != ParcelView.ready) return;
  HapticFeedback.mediumImpact();
  await showAppDialog<void>(
    context,
    dismissible: false,
    builder: (_) => _ParcelDialog(state: s, open: () => sync.openParcel(s.todayKey)),
  );
}

class _ParcelDialog extends StatefulWidget {
  const _ParcelDialog({required this.state, required this.open});
  final AppState state;
  final Future<ParcelReply> Function() open;

  @override
  State<_ParcelDialog> createState() => _ParcelDialogState();
}

class _ParcelDialogState extends State<_ParcelDialog> with SingleTickerProviderStateMixin {
  /// 들썩이다(0~0.6) 뚜껑이 열린다(0.6~1)
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  ParcelReply? _reply;

  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // '동작 줄이기'(MediaQuery)를 읽어야 해서 initState 가 아니라 여기서 한 번만 시작한다
    if (_started) return;
    _started = true;
    _run();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final nav = Navigator.of(context);
    final reduced = AppMotion.reduced(context);
    try {
      final shake = reduced ? Future<void>.value() : _anim.animateTo(0.6, duration: const Duration(milliseconds: 600));
      final r = await widget.open();
      await shake;
      if (!mounted) return;
      if (!reduced) await _anim.animateTo(1, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      if (!mounted) return;
      HapticFeedback.lightImpact();
      setState(() => _reply = r);
    } catch (e) {
      // 사용자에게는 일반 문구만, 자세한 것은 로그로
      debugPrint('parcel open failed: ${e.runtimeType}');
      if (!mounted) return;
      showAppSnack(context, '택배를 못 열었어요. 잠시 뒤 다시 눌러 주세요');
      nav.pop();
    }
  }

  void _use(ShopItem item) {
    final ok = widget.state.use(item);
    final name = '${item.name}${josa(item.name, '을', '를')}';
    showAppSnack(
      context,
      !ok
          ? '방에 빈 자리가 없어 $name 보관함에 넣어 뒀어요'
          : item.isFurniture
          ? '$name 방에 들였어요'
          : '$name 입었어요',
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final r = _reply;
    final item = r?.itemId == null ? null : itemById(r!.itemId);

    final Widget body;
    final List<Widget> actions;
    if (r == null) {
      // 여는 중
      body = AnimatedBuilder(
        animation: _anim,
        builder: (_, _) {
          final v = _anim.value;
          // 들썩이는 동안 좌우로 한 칸(3.5px)씩 떨린다 (픽셀 그림이라 기울이지 않는다)
          final shake = v < 0.6 ? (math.sin(v / 0.6 * math.pi * 6) * 1.5).roundToDouble() * 3.5 : 0.0;
          final open = v < 0.6 ? 0.0 : (v - 0.6) / 0.4;
          return Transform.translate(offset: Offset(shake, 0), child: ParcelBoxArt(size: 112, open: open));
        },
      );
      actions = const [];
    } else if (r.status == ParcelStatus.tooEarly) {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ParcelBoxArt(size: 96),
          const SizedBox(height: Space.md),
          Text('첫 택배는 내일 아침에 와요', style: t.titleMedium),
        ],
      );
      actions = [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('좋아요'))];
    } else {
      final again = r.status == ParcelStatus.again;
      body = Column(
        key: const Key('parcel-result'),
        mainAxisSize: MainAxisSize.min,
        children: [
          if (again) ...[
            Text('오늘 택배는 이미 열었어요', style: t.bodySmall?.copyWith(color: AppColors.textMuted)),
            const SizedBox(height: Space.sm),
          ],
          if (item != null) ...[
            PopIn(child: ItemThumb(item, size: 104, minimi: widget.state.profile.minimi)),
            const SizedBox(height: Space.md),
            Text('${item.name}${josa(item.name, '이', '가')} 들어 있었어요!', style: t.titleMedium, textAlign: TextAlign.center),
          ] else ...[
            const ParcelBoxArt(size: 80, open: 1),
            const SizedBox(height: Space.sm),
            CountUp(
              value: r.coins,
              from: again ? null : 0,
              format: (n) => '+$n 코인',
              style: t.headlineMedium?.copyWith(color: AppColors.text),
            ),
          ],
          const SizedBox(height: Space.md),
          Text('내일 아침에 또 와요', style: t.bodySmall?.copyWith(color: AppColors.textMuted)),
        ],
      );
      final canUse = item != null && !again && !widget.state.isInUse(item);
      actions = [
        if (canUse) ...[
          TextButton(
            key: const Key('parcel-later'),
            onPressed: () => Navigator.pop(context),
            child: const Text('나중에'),
          ),
          FilledButton(
            key: const Key('parcel-use'),
            onPressed: () => _use(item),
            child: Text(item.isFurniture ? '지금 놓기' : '지금 입기'),
          ),
        ] else
          FilledButton(
            key: const Key('parcel-ok'),
            onPressed: () => Navigator.pop(context),
            child: const Text('좋아요'),
          ),
      ];
    }

    return AlertDialog(
      key: const Key('parcel-dialog'),
      backgroundColor: AppColors.surface,
      content: AnimatedSize(
        duration: Motion.normal,
        curve: Motion.curve,
        child: SizedBox(
          width: double.maxFinite,
          child: Padding(
            padding: const EdgeInsets.only(top: Space.md),
            child: Center(heightFactor: 1, child: body), // 높이는 내용만큼 (Center 는 기본으로 세로를 다 차지한다)
          ),
        ),
      ),
      actionsAlignment: MainAxisAlignment.end,
      actions: actions,
    );
  }
}
