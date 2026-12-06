import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/scheduler.dart';

import '../theme/tokens.dart';
import 'motion.dart';

/// 하루의 때. 홈(오늘) 화면 맨 위 하늘색이 이걸 따른다.
enum DayPhase {
  morning, // 6~11시
  day, // 11~17시
  evening, // 17~20시
  night; // 20~6시

  static DayPhase of(DateTime t) => switch (t.hour) {
    >= 6 && < 11 => morning,
    >= 11 && < 17 => day,
    >= 17 && < 20 => evening,
    _ => night,
  };

  /// 맨 위에 옅게 까는 하늘색 (아래로 종이색에 녹아든다). 글자색은 그대로 둘 만큼 옅게.
  Color get sky {
    final c = switch (this) {
      morning => const Color(0xFFFBEFC8), // 아침 햇살
      day => AppColors.background,
      evening => const Color(0xFFF8D9C4), // 노을
      night => const Color(0xFFE3E0F0), // 밤하늘 라벤더
    };
    // 어두운 화면엔 같은 빛을 아주 옅게만 (밝은 색이 그대로면 글자가 묻힌다)
    return AppColors.dark ? Color.lerp(AppColors.background, c, 0.12)! : c;
  }
}

/// 맨 위에서 아래로 [phase] 하늘색이 종이색으로 번지는 배경.
class SkyBackdrop extends StatelessWidget {
  const SkyBackdrop({super.key, required this.phase, this.height = 360});
  final DayPhase phase;
  final double height;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 800),
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [phase.sky, AppColors.background.withValues(alpha: 0)],
        ),
      ),
    ),
  );
}

/// 픽셀 눈송이가 천천히 내린다. 누르기는 그대로 통과하고, '동작 줄이기'면 그리지 않는다.
class SnowFall extends StatefulWidget {
  const SnowFall({super.key, this.count = 26});
  final int count;

  @override
  State<SnowFall> createState() => _SnowFallState();
}

class _SnowFallState extends State<SnowFall> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _t = ValueNotifier<double>(0);
  late final _flakes = [
    for (var i = 0; i < widget.count; i++)
      (
        x: _rnd.nextDouble(),
        y: _rnd.nextDouble(),
        speed: 14 + _rnd.nextDouble() * 18,
        size: _rnd.nextBool() ? 4.0 : 3.0,
        sway: _rnd.nextDouble() * 6.28,
      ),
  ];
  static final _rnd = math.Random(7);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((e) => _t.value = e.inMicroseconds / 1e6)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(painter: _SnowPainter(_flakes, _t), size: Size.infinite),
      ),
    );
  }
}

class _SnowPainter extends CustomPainter {
  _SnowPainter(this.flakes, this.t) : super(repaint: t);
  final List<({double x, double y, double speed, double size, double sway})> flakes;
  final ValueNotifier<double> t;

  // 종이색 위에서도 보이게 옅은 하늘색 눈송이에 흰 속을 넣는다
  static const _flake = Color(0xFF9DB4D4);
  static final _paint = Paint();
  static final _core = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    for (final f in flakes) {
      final y = (f.y * size.height + t.value * f.speed) % size.height;
      final x = (f.x * size.width + math.sin(t.value * 0.8 + f.sway) * 8) % size.width;
      // 아래로 갈수록 옅어져 화면 중간에서 사라진다
      final fade = (1 - math.pow(y / size.height, 2)).clamp(0.0, 1.0).toDouble();
      final s = f.size;
      final r = Rect.fromLTWH(x.roundToDouble(), y.roundToDouble(), s, s);
      canvas.drawRect(r, _paint..color = _flake.withValues(alpha: 0.9 * fade));
      canvas.drawRect(
        Rect.fromCenter(center: r.center, width: s - 2, height: s - 2),
        _core..color = Colors.white.withValues(alpha: fade),
      );
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) => false;
}
