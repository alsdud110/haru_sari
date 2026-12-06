import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../app.dart';
import '../data/rewards.dart';
import '../theme/tokens.dart';
import 'motion.dart';
import 'room/room_painter.dart';
import 'routine_icon.dart';
import 'text_motion.dart';

/// 흰 바탕의 기본 면. 테두리 없이 종이 위에 놓인 쪽지처럼 보이게 한다.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(Space.lg), this.color});
  final Widget child;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
    color: color ?? AppColors.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg)),
    child: Padding(padding: padding, child: child),
  );
}

/// 둥근 달성률 링.
class ProgressRing extends StatelessWidget {
  const ProgressRing({super.key, required this.value, this.size = 112, this.child});
  final double value;
  final double size;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.clamp(0, 1)),
      duration: Motion.slow,
      curve: Motion.curve,
      builder: (context, v, _) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _RingPainter(v),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v);
  final double v;
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.09;
    final r = Offset.zero & size;
    final rect = r.deflate(stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = AppColors.surfaceMuted
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (v <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * v,
      false,
      Paint()
        ..color = v >= RewardRules.threshold ? AppColors.sage : AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v;
}

/// 레벨 / 코인 작은 칩.
class StatChip extends StatelessWidget {
  const StatChip({super.key, required this.icon, required this.label, required this.color, required this.bg})
    : count = null,
      from = null,
      format = null;

  /// 숫자가 [from]에서 [count]까지 올라가는 칩 ([from]이 없으면 값이 바뀔 때만 센다).
  const StatChip.count({
    super.key,
    required this.icon,
    required int this.count,
    this.from,
    required String Function(int) this.format,
    required this.color,
    required this.bg,
  }) : label = '';
  final IconData icon;
  final String label;
  final Color color;
  final Color bg;
  final int? count;
  final int? from;
  final String Function(int)? format;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: color),
      const SizedBox(width: 4),
      if (count case final n?)
        CountUp(value: n, from: from, format: format!, style: _style)
      else
        Text(label, style: _style),
    ],
  );
}

TextStyle get _style => TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.text);

class LevelChip extends StatelessWidget {
  const LevelChip({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).profile;
    return StatChip(icon: Icons.eco_rounded, label: 'Lv.${p.level}', color: AppColors.sage, bg: AppColors.sageSoft);
  }
}

class CoinChip extends StatelessWidget {
  const CoinChip({super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return StatChip.count(
      icon: Icons.circle,
      count: s.profile.coins,
      format: (n) => '$n',
      color: AppColors.coin,
      bg: AppColors.coinSoft,
    );
  }
}

/// 경험치 막대.
class XpBar extends StatelessWidget {
  const XpBar({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).profile;
    final need = RewardRules.xpToNext(p.level);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('다음 레벨까지', style: Theme.of(context).textTheme.bodySmall),
            const Spacer(),
            Text('${p.xp} / $need XP', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        const SizedBox(height: Space.sm),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: p.xp / need),
            duration: Motion.slow,
            curve: Motion.curve,
            builder: (_, v, _) => LinearProgressIndicator(
              value: v,
              minHeight: 8,
              backgroundColor: AppColors.surfaceMuted,
              color: AppColors.sage,
            ),
          ),
        ),
      ],
    );
  }
}

/// 빈 상태 안내.
class EmptyHint extends StatelessWidget {
  const EmptyHint({super.key, required this.emoji, required this.title, required this.body, this.action});
  final String emoji;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Space.xxl, horizontal: Space.xl),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _LookingMinimi(emoji),
        const SizedBox(height: Space.md),
        Text(title, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
        const SizedBox(height: Space.xs),
        Text(
          body,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
          textAlign: TextAlign.center,
        ),
        if (action != null) ...[const SizedBox(height: Space.lg), action!],
      ],
    ),
  );
}

/// 빈 화면의 그림: 내 미니미가 두리번거리고 머리 위 말풍선에 [emoji]가 떠 있다.
/// 몇 번만 두리번거린 뒤 멈춘다. 앱 상태가 없는 곳(테스트 등)에선 이모지만 보인다.
class _LookingMinimi extends StatefulWidget {
  const _LookingMinimi(this.emoji);
  final String emoji;

  @override
  State<_LookingMinimi> createState() => _LookingMinimiState();
}

class _LookingMinimiState extends State<_LookingMinimi> with SingleTickerProviderStateMixin {
  late final _look = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!AppMotion.reduced(context) && !_look.isAnimating) _look.repeat(count: 2);
  }

  @override
  void dispose() {
    _look.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.dependOnInheritedWidgetOfExactType<AppScope>()?.notifier;
    if (state == null) return RoutineIcon(widget.emoji, size: 64);
    return ExcludeSemantics(
      child: SizedBox(
        width: 120,
        height: 104,
        child: AnimatedBuilder(
          animation: _look,
          builder: (context, _) {
            final v = _look.isAnimating ? _look.value : 0.0;
            // 왼쪽 보고 → 오른쪽 보고 → 가운데. 고개 돌릴 때 살짝 들썩인다
            final turn = math.sin(v * 2 * math.pi);
            final step = (math.sin(v * 4 * math.pi)).abs();
            return Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                // 바닥 그림자
                Positioned(
                  bottom: 0,
                  child: Container(
                    width: 44,
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppColors.text.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 3 + step * 2,
                  child: Transform.translate(
                    offset: Offset(turn * 4, 0),
                    child: Transform.rotate(
                      angle: turn * 0.09,
                      alignment: Alignment.bottomCenter,
                      child: MinimiView(profile: state.profile, width: 64),
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  right: 6 - turn * 3,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(Radii.md),
                      boxShadow: [BoxShadow(color: AppColors.text.withValues(alpha: 0.08), blurRadius: 6)],
                    ),
                    child: RoutineIcon(widget.emoji, size: 24),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

const weekdayLabels = ['월', '화', '수', '목', '금', '토', '일'];

String formatMinute(int? m) {
  if (m == null) return '언제든';
  final h = m ~/ 60, mm = m % 60;
  final ampm = h < 12 ? '오전' : '오후';
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$ampm $h12:${mm.toString().padLeft(2, '0')}';
}

/// [word] 뒤에 붙일 조사. 끝 글자에 받침이 있으면 [withFinal] ('은'·'을'·'이'), 없으면 [without] ('는'·'를'·'가').
/// 끝 글자가 한글이 아니면 (영문·숫자) 둘 다 보여 준다: 은(는).
String josa(String word, String withFinal, String without) {
  final c = word.isEmpty ? 0 : word.runes.last;
  if (c < 0xAC00 || c > 0xD7A3) return '$withFinal($without)';
  return (c - 0xAC00) % 28 != 0 ? withFinal : without;
}

String weekdaySummary(Set<int> d) {
  if (d.length == 7) return '매일';
  if (d.length == 5 && d.containsAll({1, 2, 3, 4, 5})) return '평일';
  if (d.length == 2 && d.containsAll({6, 7})) return '주말';
  final l = d.toList()..sort();
  return l.map((e) => weekdayLabels[e - 1]).join(' ');
}
